@tool
extends McpTestSuite
## Tutorial missions: their data is valid (known goals and actions, markers
## that exist on the tutorial map) and the catalog's bookkeeping.

## Scratch file for saves (never the player's settings).
const TEST_PATH := "user://test_tutorial_settings.cfg"


func suite_name() -> String:
	return "tutorial"


## Names of the map's markers (children of "Markers"), read from the scene data.
func _map_markers() -> Array[String]:
	var state := (load(TutorialCatalog.MAP) as PackedScene).get_state()
	var names: Array[String] = []
	for i in state.get_node_count():
		var path := str(state.get_node_path(i))
		if path.begins_with("./Markers/"):
			names.append(path.get_file())
	return names


func test_every_step_uses_known_goals_actions_and_markers() -> void:
	var markers := _map_markers()
	for i in TutorialCatalog.MISSIONS.size():
		var mission := TutorialCatalog.mission(i)
		assert_true(mission != null, TutorialCatalog.MISSIONS[i])
		assert_gt(mission.steps.size(), 2, mission.title)
		for step in mission.steps:
			assert_true(TutorialChecks.GOALS.has(step.goal), "%s: goal %s" % [mission.title, step.goal])
			assert_true(TutorialActions.ACTIONS.has(step.action), "%s: action %s" % [mission.title, step.action])
			assert_ne(step.text, "", mission.title)
			for marker in [step.marker, step.action_marker]:
				if marker != "":
					assert_true(markers.has(marker), "%s: marker %s on the map" % [mission.title, marker])


func test_reached_needs_a_marker_in_reach() -> void:
	assert_true(TutorialChecks.reached(Vector2(10, 0), Vector2.ZERO, 50.0))
	assert_false(TutorialChecks.reached(Vector2(100, 0), Vector2.ZERO, 50.0))
	assert_false(TutorialChecks.reached(Vector2.ZERO, Vector2.INF, 50.0), "no marker")


func test_mark_done_only_moves_forward() -> void:
	var before := TutorialCatalog.completed()
	ProjectSettings.set_setting(TutorialCatalog.SETTING_DONE, 1)
	TutorialCatalog.mark_done(0, TEST_PATH)
	assert_eq(TutorialCatalog.completed(), 1)
	TutorialCatalog.mark_done(1, TEST_PATH)
	assert_eq(TutorialCatalog.completed(), 2)
	ProjectSettings.set_setting(TutorialCatalog.SETTING_DONE, before)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_every_goal_and_action_is_handled() -> void:
	var checks := (load("res://tutorial/tutorial_checks.gd") as GDScript).source_code
	for goal in TutorialChecks.GOALS:
		assert_contains(checks, "&\"%s\":" % goal, "goal %s has a check" % goal)
	var actions := (load("res://tutorial/tutorial_actions.gd") as GDScript).source_code
	for action in TutorialActions.ACTIONS:
		assert_contains(actions, "&\"%s\":" % action, "action %s is run" % action)
