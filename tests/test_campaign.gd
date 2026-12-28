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
		var markers := _markers(mission.map)
		for step in mission.steps:
			assert_true(TutorialChecks.GOALS.has(step.goal), "%s: goal %s" % [mission.title, step.goal])
			assert_true(TutorialActions.ACTIONS.has(step.action), "%s: action %s" % [mission.title, step.action])
			assert_ne(step.text, "", mission.title)
			for marker in [step.marker, step.action_marker, step.action_target]:
				if marker != "" and not marker.begins_with(TutorialDirector.UNIT_MARKER):
					assert_true(markers.has(marker), "%s: marker %s on the map" % [mission.title, marker])
			if step.action == &"spawn_wave":
				for key in step.action_arg.split(",", false):
					assert_true(Brood.SCENES.has(key.strip_edges()), "%s: Brood unit %s" % [mission.title, key])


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
