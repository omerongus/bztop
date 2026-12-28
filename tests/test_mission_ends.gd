@tool
extends McpTestSuite
## How a mission ends: every way to lose it (TutorialMission.fatal, the time
## limits, the last Foundry), its reason on the screen, and missions where
## nobody has a Foundry. The missions are made here; the nodes are the real ones.

const TANK := preload("res://units/tank.tscn")
const HARVESTER := preload("res://units/harvester.tscn")
const FOUNDRY := preload("res://buildings/foundry.tscn")

var tree: SceneTree
## Stands for a map: the rules, the player's spawn, the director.
var world: Node2D
var director: TutorialDirector
var spawn: Respawner


func suite_name() -> String:
	return "mission_ends"


func setup() -> void:
	tree = Engine.get_main_loop() as SceneTree
	world = Node2D.new()
	tree.root.add_child(world)
	tree.current_scene = world
	var markers := Node2D.new()
	markers.name = "Markers"
	world.add_child(markers)
	var nest := Marker2D.new()
	nest.name = "Nest"
	nest.position = Vector2(900, 0)
	markers.add_child(nest)
	world.add_child(MatchController.new())
	spawn = Respawner.new()
	spawn.name = "PlayerSpawn"
	spawn.unit_scene = TANK
	spawn.controller_kind = UnitFactory.ControllerKind.PLAYER
	spawn.enabled = false  # _start spawns it, not the next frame
	world.add_child(spawn)
	director = TutorialDirector.new()
	world.add_child(director)
	director.index = -1  # winning saves no progress


func teardown() -> void:
	tree.paused = false
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP) + tree.get_nodes_in_group(ScrapPickup.GROUP):
		node.free()
	world.free()


## Starts a mission with these fields and these steps ([{field: value}]).
func _start(fields: Dictionary, steps: Array) -> void:
	var mission := TutorialMission.new()
	for field in fields:
		mission.set(field, fields[field])
	for step_fields: Dictionary in steps:
		var step := TutorialStep.new()
		for field in step_fields:
			step.set(field, step_fields[field])
		mission.steps.append(step)
	director.mission = mission
	spawn.spawn()
	director._begin()


## Lets `seconds` of the mission pass.
func _pass(seconds: float) -> void:
	director._physics_process(seconds)


func _add(scene: PackedScene, team := Team.Id.BLUE, node_name := "") -> Unit:
	var unit := UnitFactory.spawn(scene, team, Vector2(600, 0), world)
	if node_name != "":
		unit.name = node_name
	return unit


func _kill(unit: Unit) -> void:
	unit.health.take_damage(unit.health.max_health * 100.0)


## Every text on the failed screen.
func _failed_screen() -> Array:
	var screen := MissionCompleteScreen.new()
	world.add_child(screen)
	screen._show_failed(director.mission)
	return screen.find_children("*", "Label", true, false).map(func(label): return label.text)


func _hold(seconds := 100) -> Dictionary:
	return {"goal": &"survive", "goal_count": seconds}


func test_a_named_unit_of_the_player_must_live() -> void:
	_start({"fatal": {"Harvester": "Mirek is dead."}}, [_hold()])
	_kill(_add(HARVESTER, Team.Id.RED))
	assert_false(director.failed, "an enemy's does not count")
	_kill(_add(HARVESTER))
	assert_true(director.failed)
	assert_eq(director.fail_reason, "Mirek is dead.")
	assert_contains(_failed_screen(), "Mirek is dead.")


func test_one_unit_of_the_map_must_live() -> void:
	var place := Respawner.new()
	place.name = "Convoy"
	place.unit_scene = HARVESTER
	place.respawn = false
	place.enabled = false
	world.add_child(place)
	place.spawn()
	_start({"fatal": {"Convoy": "The convoy is lost."}}, [_hold()])
	_kill(_add(HARVESTER))
	assert_false(director.failed, "another Harvester may die")
	_kill(place.unit)
	assert_eq(director.fail_reason, "The convoy is lost.")


func test_a_building_put_on_the_map_must_live() -> void:
	_start({"fatal": {"Relay": "The relay is gone."}}, [_hold()])
	_kill(_add(load("res://units/gun_tower.tscn"), Team.Id.BLUE, "Relay"))
	assert_eq(director.fail_reason, "The relay is gone.")


func test_losing_the_only_tank() -> void:
	_start({"fatal": {"player": "You were alone out there."}}, [_hold()])
	assert_false(spawn.respawn, "no new tank comes")
	_kill(spawn.unit)
	assert_true(director.failed, "also when the pilot gets out")
	assert_contains(_failed_screen(), "You were alone out there.")


func test_the_pilot_may_change_tanks() -> void:
	_start({"fatal": {"player": "Dead."}}, [_hold()])
	var old := spawn.unit
	var other := _add(TANK)
	Crew.board(Crew.hop(old), other)
	_kill(old)
	assert_false(director.failed, "the tank they left for another")
	_kill(other)
	assert_true(director.failed)


func test_a_pilot_on_foot_is_the_player_too() -> void:
	_start({"fatal": {"player": "Dead."}}, [_hold()])
	_kill(Crew.hop(spawn.unit))
	assert_true(director.failed)


func test_without_it_the_tank_comes_back() -> void:
	_start({}, [_hold()])
	_kill(spawn.unit)
	assert_true(spawn.respawn)
	assert_false(director.failed)


func test_the_mission_runs_out_of_time() -> void:
	_start({"time_limit": 60.0, "time_up": "The storm is here."}, [_hold(40), _hold(40)])
	_pass(40.0)
	assert_eq(director.step_index, 1)
	assert_eq(director.time_left(), 20.0)
	_pass(19.0)
	assert_false(director.failed)
	_pass(1.0)
	assert_true(director.failed)
	assert_contains(_failed_screen(), "The storm is here.")


func test_a_step_runs_out_of_time() -> void:
	_start({"time_up": "Too late."}, [{"goal": &"survive", "goal_count": 5, "time_limit": 10.0},
		{"goal": &"mines", "goal_count": 1, "time_limit": 30.0, "time_up": "They got away."}])
	_pass(9.0)
	assert_false(director.failed, "done in time")
	_pass(30.0)
	assert_eq(director.fail_reason, "They got away.")


func test_a_step_without_a_reason_takes_the_mission_s() -> void:
	_start({"time_up": "Too late."}, [{"goal": &"mines", "goal_count": 1, "time_limit": 30.0}])
	_pass(30.0)
	assert_eq(director.fail_reason, "Too late.")


func test_a_goal_reached_at_the_last_moment_counts() -> void:
	_start({"time_limit": 30.0}, [_hold(30)])
	_pass(30.0)
	assert_true(director.finished)
	assert_false(director.failed)


func test_the_panel_shows_the_time_left() -> void:
	var panel := TutorialPanel.new()
	world.add_child(panel)
	_start({"time_limit": 90.0}, [_hold()])
	_pass(5.5)
	panel._process(0.0)
	assert_true(panel._time.visible)
	assert_eq(panel._time.text, "TIME LEFT  1:25")
	director.mission.time_limit = 0.0
	panel._process(0.0)
	assert_false(panel._time.visible, "no limit, no clock")


func test_the_last_foundry_still_loses() -> void:
	_start({}, [_hold()])
	var base := _add(FOUNDRY)
	var second := _add(FOUNDRY)
	_kill(second)
	assert_false(director.failed)
	second.free()  # the game does it at the end of the frame
	_kill(base)
	assert_contains(_failed_screen(), "Your Foundry was destroyed.")


func test_a_mission_can_say_what_the_foundry_was() -> void:
	_start({"fatal": {"Foundry": "Harrow's Point has fallen."}}, [_hold()])
	_kill(_add(FOUNDRY))
	assert_eq(director.fail_reason, "Harrow's Point has fallen.")


func test_won_without_any_foundry() -> void:
	_start({"fatal": {"player": "Dead."}}, [{"goal": &"targets_destroyed", "action": &"spawn_wave",
		"action_arg": "skitter,skitter", "action_marker": "Nest"}])
	_pass(1.0)
	assert_false(director.finished or director.failed)
	for enemy in tree.get_nodes_in_group(TutorialActions.TARGET_GROUP):
		assert_true(((enemy as Unit).controller as UnitAIController).move_active, "it comes for the player")
		_kill(enemy)
		enemy.free()
	_pass(1.0)
	assert_true(director.finished)
	assert_false(director.failed)


func test_lost_without_any_foundry() -> void:
	_start({"fatal": {"player": "Dead."}}, [_hold()])
	_pass(1.0)
	_kill(spawn.unit)
	_pass(200.0)
	assert_true(director.failed)
	assert_false(director.finished, "a lost mission is not won later")


## The end of the enemy's base may be one step of several.
func test_a_mission_goes_on_after_the_enemy_foundry() -> void:
	_start({}, [{"goal": &"enemy_foundry_destroyed"}, _hold()])
	var base := _add(FOUNDRY)
	var enemy := _add(FOUNDRY, Team.Id.RED)
	_kill(enemy)
	enemy.free()
	_pass(1.0)
	assert_eq(director.step_index, 1)
	assert_false(MatchController.of(tree).is_over)
	_kill(base)
	assert_true(director.failed, "the player can still lose theirs")


func test_the_pause_menu_leaves_the_end_screen_alone() -> void:
	var menu := PauseMenu.new()
	world.add_child(menu)
	_start({"time_limit": 5.0}, [_hold()])
	assert_false(menu._is_over())
	_pass(5.0)
	assert_true(menu._is_over())


func test_what_the_player_hears_about_a_new_tank() -> void:
	_start({}, [_hold()])
	assert_eq(spawn.place_name(), "where you started")
	_add(FOUNDRY)
	assert_eq(spawn.place_name(), "at your base")
	assert_eq(TankPanel.low_warning(true, false, false), "HULL LOW")


## A key of `fatal` that names nothing would never lose the mission.
func test_what_must_live_is_in_the_mission() -> void:
	var names := [TutorialDirector.PLAYER]
	for file in ResourceLoader.list_directory("res://data/units"):
		names.append((load("res://data/units/" + file) as UnitStats).display_name)
	for path in CampaignCatalog.MISSIONS + TutorialCatalog.MISSIONS:
		var mission := load(path) as TutorialMission
		var state := (load(mission.map if mission.map else TutorialCatalog.MAP) as PackedScene).get_state()
		var placed := range(state.get_node_count()).map(func(i): return String(state.get_node_name(i)))
		for key in mission.fatal:
			assert_true(key in names or key in placed, "%s: %s" % [mission.title, key])
		assert_true(mission.steps.size() > 0, mission.title)
