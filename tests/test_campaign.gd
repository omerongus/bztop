@tool
extends McpTestSuite
## The campaign: its missions are valid (known goals and actions, a map with
## every marker they use and a mission director in campaign mode) and the
## catalog unlocks missions in order.

## Scratch file for saves (never the player's settings).
const TEST_PATH := "user://test_campaign_settings.cfg"


func suite_name() -> String:
	return "campaign"


## Names of the markers of the scene at `path` (children of "Markers").
func _markers(path: String) -> Array[String]:
	var state := (load(path) as PackedScene).get_state()
	var names: Array[String] = []
	for i in state.get_node_count():
		var node_path := str(state.get_node_path(i))
		if node_path.begins_with("./Markers/"):
			names.append(node_path.get_file())
	return names


## True when the scene at `path` has a TutorialDirector node with campaign = true.
func _has_campaign_director(path: String) -> bool:
	var state := (load(path) as PackedScene).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != "TutorialDirector":
			continue
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == "campaign" and state.get_node_property_value(i, p) == true:
				return true
	return false


func test_every_mission_is_valid() -> void:
	for i in CampaignCatalog.MISSIONS.size():
		var mission := CampaignCatalog.mission(i)
		assert_true(mission != null, CampaignCatalog.MISSIONS[i])
		assert_true(ResourceLoader.exists(mission.map), "%s: map %s" % [mission.title, mission.map])
		assert_true(_has_campaign_director(mission.map), "%s: campaign director on the map" % mission.title)
		assert_eq(CampaignCatalog.index_of_map(mission.map), i, "%s: one map per mission" % mission.title)
		assert_ne(mission.outro, "", mission.title)
		assert_eq(_problems(mission, _markers(mission.map)), [], mission.title)


## What the data of `mission` asks for that does not exist, on a map with `markers`.
func _problems(mission: TutorialMission, markers: Array[String]) -> Array[String]:
	var found: Array[String] = []
	for step in mission.steps + mission.side_goals:
		if not TutorialChecks.GOALS.has(step.goal):
			found.append("goal %s" % step.goal)
		if step.text == "":
			found.append("no text")
	var places := []
	for step in mission.steps + mission.side_goals + mission.side_goals.map(func(goal): return goal.reward):
		if step == null:
			continue  # a side goal without a reward
		if not TutorialActions.ACTIONS.has(step.action):
			found.append("action %s" % step.action)
		places.append_array([step.marker, step.action_marker, step.action_target])
		if step.action == &"spawn_wave":
			for key in step.action_arg.split(",", false):
				if not Brood.SCENES.has(key.strip_edges()):
					found.append("Brood unit %s" % key)
	for goal in mission.side_goals:
		if goal.from_step < 1 or goal.from_step > mission.steps.size():
			found.append("side goal from step %d" % goal.from_step)
		if goal.goal == &"targets_destroyed" and not goal.action in TutorialActions.SENDS \
				or goal.goal == &"steal" and goal.action != &"spawn_prize":
			found.append("side goal %s sends nothing itself" % goal.goal)
		if goal.keys != "" or goal.build != "" or goal.time_limit != 0.0:
			found.append("side goal with keys, build or time_limit")
	for line in mission.radio_lines:
		if line.text == "":
			found.append("radio line without text")
		if line.step < 1 or line.step > mission.steps.size():
			found.append("radio line at step %d" % line.step)
		places.append(line.marker)
	for marker: String in places:
		if marker != "" and not marker.begins_with(TutorialDirector.UNIT_MARKER) and not markers.has(marker):
			found.append("marker %s" % marker)
	return found


## The check above looks at side goals, their rewards and radio lines too.
func test_side_goals_are_checked_as_steps() -> void:
	var mission := TutorialMission.new()
	var step := TutorialStep.new()
	step.text = "Hold."
	mission.steps = [step]
	var goal := SideGoal.new()
	goal.text = "Burn the nest"
	goal.goal = &"targets_destroyed"
	goal.marker = "Nest"
	goal.action = &"spawn_wave"
	goal.action_arg = "skitter"
	goal.action_marker = "Nest"
	goal.reward = TutorialStep.new()
	goal.reward.action = &"grant_scrap"
	mission.side_goals = [goal]
	var line := RadioLine.new()
	line.text = "MIREK: Look."
	line.marker = "Nest"
	mission.radio_lines = [line]
	assert_eq(_problems(mission, ["Nest"]), [])
	assert_eq(_problems(mission, []), ["marker Nest", "marker Nest", "marker Nest"])
	goal.action = &""
	goal.from_step = 2
	assert_eq(_problems(mission, ["Nest"]), ["side goal from step 2", "side goal targets_destroyed sends nothing itself"])
	goal.goal = &"dance"
	goal.action = &"sing"
	goal.reward.action = &"clap"
	goal.reward.action_marker = "Stage"
	goal.from_step = 1
	line.step = 0
	assert_eq(_problems(mission, ["Nest"]), ["goal dance", "action sing", "action clap", "radio line at step 0", "marker Stage"])


func test_missions_unlock_in_order() -> void:
	var before := CampaignCatalog.completed()
	ProjectSettings.set_setting(CampaignCatalog.SETTING_DONE, 0)
	assert_true(CampaignCatalog.unlocked(0))
	assert_false(CampaignCatalog.unlocked(1))
	CampaignCatalog.mark_done(0, TEST_PATH)
	assert_true(CampaignCatalog.unlocked(1))
	CampaignCatalog.mark_done(0, TEST_PATH)
	assert_eq(CampaignCatalog.completed(), 1, "replaying never goes back")
	ProjectSettings.set_setting(CampaignCatalog.SETTING_DONE, before)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_every_new_goal_and_action_is_handled() -> void:
	var checks := (load("res://tutorial/tutorial_checks.gd") as GDScript).source_code
	for goal in [&"survive", &"destroyed_named", &"scrap_delivered", &"health_below", &"own_any"]:
		assert_true(TutorialChecks.GOALS.has(goal), "goal %s listed" % goal)
		assert_contains(checks, "&\"%s\":" % goal, "goal %s has a check" % goal)
	var actions := (load("res://tutorial/tutorial_actions.gd") as GDScript).source_code
	for action in [&"spawn_wave", &"wake_spawners", &"spawn_pit", &"start_expansion"]:
		assert_true(TutorialActions.ACTIONS.has(action), "action %s listed" % action)
		assert_contains(actions, "&\"%s\":" % action, "action %s is handled" % action)


func test_progress_is_saved() -> void:
	assert_true(SettingsStore.keys().has(CampaignCatalog.SETTING_DONE), "campaign progress survives restarts")
	assert_true(SettingsStore.keys().has(CampaignCatalog.SETTING_MISSION))


func test_radio_lines_are_well_formed() -> void:
	var m := TutorialMission.new()
	m.losses = {"Harvester": "lost it"}
	m.kills = {"Spawning Pit": "one|two"}
	assert_eq(String(m.kills["Spawning Pit"]).split("|").size(), 2)
	for i in CampaignCatalog.MISSIONS.size():
		var mission := CampaignCatalog.mission(i)
		assert_eq(typeof(mission.losses), TYPE_DICTIONARY, mission.title)
		assert_eq(typeof(mission.kills), TYPE_DICTIONARY, mission.title)
		for value in mission.losses.values():
			assert_eq(typeof(value), TYPE_STRING, mission.title)
		for value in mission.kills.values():
			assert_eq(typeof(value), TYPE_STRING, mission.title)


## Issue #79: the first mission could not be won after spending the scrap.
func test_there_is_enough_scrap_to_deliver() -> void:
	var mission := CampaignCatalog.mission(0)
	var state := (load(mission.map) as PackedScene).get_state()
	var on_map := 0
	for i in state.get_node_count():
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == "max_pieces":
				on_map += state.get_node_property_value(i, p) * 5  # ScrapField.piece_value
	for step in mission.steps:
		assert_ne(step.goal, &"scrap_banked")
		if step.goal == &"scrap_delivered":
			assert_true(step.goal_count <= on_map, "%d of %d" % [step.goal_count, on_map])
