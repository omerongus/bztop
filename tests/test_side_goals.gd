@tool
extends McpTestSuite
## What runs beside the steps of a mission: side goals (done or not, reward,
## apart from the steps) and radio lines (both triggers, the queue), and how
## the panel and the end screen show them. The missions are made here; the
## nodes are the real ones.

const TANK := preload("res://units/tank.tscn")


## Counts the errors of the engine, which stop no test.
class Errors extends Logger:
	var found: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		found.append(rationale if rationale != "" else code)


var tree: SceneTree
## Stands for a map: the rules, a bank, the player's spawn, the director.
var world: Node2D
var director: TutorialDirector
var economy: Economy
var player: Unit
## Radio lines said so far.
var said: Array[String] = []


func suite_name() -> String:
	return "side_goals"


func setup() -> void:
	tree = Engine.get_main_loop() as SceneTree
	world = Node2D.new()
	tree.root.add_child(world)
	tree.current_scene = world
	var markers := Node2D.new()
	markers.name = "Markers"
	world.add_child(markers)
	for place: Array in [["Nest", Vector2(900, 0)], ["Wreck", Vector2(0, 2000)]]:
		var marker := Marker2D.new()
		marker.name = place[0]
		marker.position = place[1]
		markers.add_child(marker)
	world.add_child(MatchController.new())
	economy = Economy.new()
	world.add_child(economy)
	director = TutorialDirector.new()
	world.add_child(director)
	director.index = -1  # winning saves no progress
	said = []
	director.radio.connect(func(text: String) -> void: said.append(text))


func teardown() -> void:
	tree.paused = false
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP) + tree.get_nodes_in_group(ScrapPickup.GROUP):
		node.free()
	world.free()


func _fill(thing: Resource, fields: Dictionary) -> Resource:
	for field in fields:
		thing.set(field, fields[field])
	return thing


## Starts a mission with these steps, side goals and radio lines ([{field: value}]).
func _start(steps: Array, side_goals: Array, lines: Array = []) -> void:
	var mission := TutorialMission.new()
	for fields: Dictionary in steps:
		mission.steps.append(_fill(TutorialStep.new(), fields))
	for fields: Dictionary in side_goals:
		mission.side_goals.append(_fill(SideGoal.new(), fields))
	for fields: Dictionary in lines:
		mission.radio_lines.append(_fill(RadioLine.new(), fields))
	director.mission = mission
	player = UnitFactory.spawn(TANK, Team.Id.BLUE, Vector2.ZERO, world, UnitFactory.ControllerKind.PLAYER)
	director._begin()


## Lets `seconds` of the mission pass.
func _pass(seconds: float) -> void:
	director._physics_process(seconds)


func _hold(seconds := 100) -> Dictionary:
	return {"goal": &"survive", "goal_count": seconds}


func _wave(goal := &"targets_destroyed", units := "skitter", arg := "") -> Dictionary:
	return {"goal": goal, "goal_arg": arg, "action": &"spawn_wave", "action_arg": units, "action_marker": "Nest"}


func _reward(action: StringName, count := 0, more := {}) -> TutorialStep:
	return _fill(TutorialStep.new(), {"action": action, "action_count": count}.merged(more))


## The units that `sender` (a side goal or reward; null = the steps) sent.
func _sent(sender: TutorialStep) -> Array:
	return tree.get_nodes_in_group(TutorialActions.TARGET_GROUP).filter(func(unit: Node) -> bool:
		return TutorialActions.sender(unit) == sender)


func _destroy(units: Array) -> void:
	assert_gt(units.size(), 0, "there is something to destroy")
	for unit: Unit in units:
		unit.health.take_damage(unit.health.max_health * 100.0)
		unit.free()  # the game does it at the end of the frame


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func test_a_side_goal_done() -> void:
	_start([_hold()], [{"text": "Look at the wreck", "goal": &"reach", "marker": "Wreck",
		"done_line": "MIREK: Empty.", "reward": _reward(&"grant_scrap", 60)}])
	_pass(1.0)
	assert_eq(director.side_done.size(), 0)
	player.global_position = Vector2(0, 1950)
	_pass(1.0)
	_pass(1.0)
	assert_eq(director.side_done, director.mission.side_goals)
	assert_eq(said, ["MIREK: Empty."] as Array[String], "said once")
	assert_eq(economy.get_scrap(Team.Id.BLUE), 60, "given once")
	assert_eq(director.step_index, 0, "the step goes on")


func test_a_side_goal_is_never_needed() -> void:
	_start([_hold(5)], [{"text": "Look at the wreck", "goal": &"reach", "marker": "Wreck", "done_line": "MIREK: Empty."},
		{"text": "Hold a while", "goal": &"survive", "goal_count": 5}])
	_pass(5.0)
	assert_true(director.finished, "won without it")
	assert_eq(said.size(), 0)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 0)
	assert_eq(director.side_done, [director.mission.side_goals[1]] as Array[SideGoal], "also at the last moment")
	var screen := MissionCompleteScreen.new()
	world.add_child(screen)
	screen._add_side_goals(MenuPanel.build(screen, ""), director)
	assert_contains(_texts(screen), "[ ] Optional: Look at the wreck")
	assert_contains(_texts(screen), "[✓] Optional: Hold a while")


func test_a_side_goal_appears_with_its_step() -> void:
	_start([_hold(10), _hold(30)], [_wave().merged({"from_step": 2}), {"goal": &"survive", "goal_count": 10, "from_step": 2}])
	_pass(9.0)
	assert_eq(director.side_goals().size(), 0)
	assert_eq(tree.get_nodes_in_group(TutorialActions.TARGET_GROUP).size(), 0, "nothing is sent yet")
	_pass(1.0)
	assert_eq(director.side_goals().size(), 2)
	assert_eq(_sent(director.mission.side_goals[0]).size(), 1)
	_pass(9.0)
	assert_eq(director.side_done.size(), 0, "its time runs from step 2")
	_pass(1.0)
	assert_eq(director.side_done, [director.mission.side_goals[1]] as Array[SideGoal])


func test_targets_are_not_mixed() -> void:
	_start([_wave(), _wave()], [_wave().merged({"reward": _reward(&"spawn_wave", 0, {"action_arg": "brute", "action_marker": "Nest"})})])
	var goal := director.mission.side_goals[0]
	_destroy(_sent(null))
	_pass(1.0)
	assert_eq(director.step_index, 1, "the step does not wait for the side goal")
	assert_eq(director.side_done.size(), 0, "nor does it complete it")
	_destroy(_sent(goal))
	_pass(1.0)
	assert_eq(director.side_done, [goal] as Array[SideGoal])
	assert_eq(director.step_index, 1, "nor the other way round")
	assert_eq(_sent(goal.reward).size(), 1)
	_destroy(_sent(null))
	_pass(1.0)
	assert_true(director.finished, "what a reward sends holds nobody up")


func test_names_are_not_mixed() -> void:
	_start([_wave(&"destroyed_named", "gorger", "Gorger"), _hold()], [_wave(&"destroyed_named", "gorger", "Gorger")])
	_destroy(_sent(null))
	_pass(1.0)
	assert_eq(director.step_index, 1)
	assert_eq(director.side_done.size(), 0)
	_destroy(_sent(director.mission.side_goals[0]))
	_pass(1.0)
	assert_eq(director.side_done.size(), 1)


## They wrote an error on every tick for every enemy sent by a step.
func test_waiting_for_enemies_writes_no_errors() -> void:
	var prize := {"goal": &"steal", "action": &"spawn_prize", "action_count": 1, "action_marker": "Nest"}
	_start([_wave(), prize], [_wave()])
	var errors := Errors.new()
	OS.add_logger(errors)
	_pass(1.0)
	_destroy(_sent(null))
	_pass(1.0)
	Crew.board(Crew.hop(player), tree.get_first_node_in_group(TutorialActions.PRIZE_GROUP))
	_pass(1.0)
	OS.remove_logger(errors)
	assert_eq(errors.found, [] as Array[String])
	assert_true(director.finished)


## A side goal that sends nothing means what is on the map.
func test_a_side_goal_about_the_map() -> void:
	var pit := Brood.spawn(tree, "spawning_pit", Vector2(3000, 0))
	_start([_hold()], [{"goal": &"destroyed_named", "goal_arg": Brood.PIT_NAME},
		{"goal": &"health_below", "goal_arg": Brood.PIT_NAME, "goal_count": 50}])
	_pass(1.0)
	assert_eq(director.side_done.size(), 0)
	pit.health.current = pit.health.max_health * 0.4
	_pass(1.0)
	assert_eq(director.side_done, [director.mission.side_goals[1]] as Array[SideGoal])
	_destroy([pit])
	_pass(1.0)
	assert_eq(director.side_done.size(), 2)


func test_prizes_are_not_mixed() -> void:
	var prize := {"goal": &"steal", "action": &"spawn_prize", "action_count": 1, "action_marker": "Nest"}
	_start([prize, _hold()], [prize])
	var goal := director.mission.side_goals[0]
	var prizes := tree.get_nodes_in_group(TutorialActions.PRIZE_GROUP)
	var for_the_side_goal: Unit = prizes.filter(func(unit: Unit) -> bool: return TutorialActions.sender(unit) == goal)[0]
	Crew.board(Crew.hop(player), for_the_side_goal)
	_pass(1.0)
	assert_eq(director.side_done, [goal] as Array[SideGoal])
	assert_eq(director.step_index, 0, "the step wants the other one")


func test_scrap_counts_from_when_it_is_asked() -> void:
	economy.deposit(Team.Id.BLUE, 50)
	_start([{"goal": &"scrap_delivered", "goal_count": 100}], [{"goal": &"scrap_delivered", "goal_count": 40},
		{"goal": &"survive", "goal_count": 1, "reward": _reward(&"grant_scrap", 500)}])
	var piece := ScrapPickup.new()  # with none left the step would give up
	piece.value = 10
	world.add_child(piece)
	_pass(1.0)
	_pass(1.0)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 550)
	assert_false(director.finished, "a reward is not scrap brought home")
	assert_eq(director.side_done.size(), 1, "nor is what came before")
	economy.deposit(Team.Id.BLUE, 40)
	_pass(1.0)
	assert_eq(director.side_done.size(), 2)
	assert_false(director.finished)


func test_no_scrap_left_does_not_tick_a_side_goal() -> void:
	_start([_hold()], [{"goal": &"scrap_delivered", "goal_count": 40}])
	_pass(5.0)
	assert_eq(director.side_done.size(), 0)


func test_a_line_when_the_tank_comes_near() -> void:
	_start([_hold(10), _hold()], [], [{"text": "MIREK: A wreck.", "marker": "Wreck", "radius": 300.0},
		{"text": "MIREK: It moved.", "marker": "Wreck", "step": 2}])
	_pass(1.0)
	assert_eq(said.size(), 0)
	player.global_position = Vector2(0, 1750)
	_pass(1.0)
	assert_eq(said, ["MIREK: A wreck."] as Array[String])
	assert_eq(director.step_index, 0, "the step goes on")
	_pass(5.0)
	assert_eq(said.size(), 1, "once, and the other waits for its step")
	_pass(3.0)
	_pass(1.0)
	assert_eq(said, ["MIREK: A wreck.", "MIREK: It moved."] as Array[String])


func test_a_line_some_seconds_into_a_step() -> void:
	_start([_hold(10), _hold(5), _hold()], [], [{"text": "VARGA: Report.", "step": 2, "after": 8.0}])
	_pass(10.0)
	assert_eq(director.step_index, 1)
	_pass(5.0)
	assert_eq(director.step_index, 2)
	_pass(2.0)
	assert_eq(said.size(), 0)
	_pass(1.0)
	assert_eq(said, ["VARGA: Report."] as Array[String], "also when the step is over")
	_pass(20.0)
	assert_eq(said.size(), 1, "once")


func test_two_lines_at_once_are_said_one_after_the_other() -> void:
	var long := "VARGA: " + "word ".repeat(24)
	_start([_hold()], [], [{"text": long, "after": 1.0}, {"text": "MIREK: Copy.", "after": 1.0}])
	_pass(1.0)
	director.say("MIREK: Harvester's down!", Vector2.ZERO, true)
	assert_eq(said, [long] as Array[String])
	_pass(9.0)
	assert_eq(said.size(), 1, "25 words at 2.5 a second")
	_pass(1.0)
	assert_eq(said, [long, "MIREK: Copy."] as Array[String])
	_pass(4.0)
	assert_eq(said[-1], "MIREK: Harvester's down!", "losses and kills wait too")


## The feed keeps a line at least until the next one is said.
func test_a_long_line_stays_until_it_is_read() -> void:
	var feed: CanvasLayer = load("res://ui/alert_feed.gd").new()
	world.add_child(feed)
	feed._on_alert("word ".repeat(30), Vector2.INF, false)
	feed._on_alert("Harvester ready", Vector2.INF, false)
	feed._process(10.0)
	assert_false((feed._box.get_child(0) as Label).is_queued_for_deletion(), "30 words need 12 s")
	assert_true((feed._box.get_child(1) as Label).is_queued_for_deletion())
	feed._process(2.0)
	assert_true((feed._box.get_child(0) as Label).is_queued_for_deletion())


func test_short_alerts_do_not_push_out_a_long_line() -> void:
	var feed: CanvasLayer = load("res://ui/alert_feed.gd").new()
	world.add_child(feed)
	var line := "word ".repeat(35)
	feed._on_alert(line, Vector2.INF, false)
	for i in 5:
		feed._process(1.0)
		feed._on_alert("Under fire %d" % i, Vector2.INF, true)
	assert_eq(_texts(feed), [line, "Under fire 2", "Under fire 3", "Under fire 4"])
	for i in 3:
		feed._on_alert(line, Vector2.INF, false)
	feed._on_alert("Base critical!", Vector2.INF, true)
	assert_eq(_texts(feed)[-1], "Base critical!", "a new one is always seen")


func test_the_panel_lists_side_goals() -> void:
	var panel := TutorialPanel.new()
	world.add_child(panel)
	_start([_hold(10), _hold()], [{"text": "Hold a while", "goal": &"survive", "goal_count": 3},
		{"text": "Bring more home", "goal": &"scrap_delivered", "goal_count": 40, "from_step": 2}])
	_pass(1.0)
	panel._process(0.0)
	assert_eq(_texts(panel._side), ["[ ] Optional: Hold a while  ·  HOLD  0:02"])
	_pass(9.0)
	panel._process(0.0)
	assert_eq(_texts(panel._side), ["[✓] Optional: Hold a while", "[ ] Optional: Bring more home  ·  DELIVERED: 0 / 40"])
	assert_eq(panel._keys.text, "[ HOLD  1:40 ]", "the step as before")
	director.mission.side_goals.clear()
	panel._process(0.0)
	assert_false(panel._side.visible)
