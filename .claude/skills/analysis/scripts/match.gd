extends Node
## Plays one whole match, AI against AI, without drawing it. Started by
## matches.py, never by hand. The user arguments are this file and a JSON:
##   {"scene": "res://world/map_01.tscn", "seed": 1, "difficulty": 1,
##    "fog": true, "minutes": 30, "set": {"brute.max_health": 300},
##    "arena": "/a/arena.gd"}
## Prints one line "MATCH {json}".

const TICKS := 60
## Physics ticks per frame: what only shows the match runs less often.
const SPEED := 10
## Seconds between two samples, as MatchController.SAMPLE_SECONDS.
const SAMPLE := 5.0
## A unit with something to do that stays within STILL px this long is stuck.
const STUCK_SECONDS := 40.0
const STILL := 25.0
const COMMANDER := "res://data/ai/commander_normal.tres"
const SIDES := {Team.Id.BLUE: "blue", Team.Id.RED: "red"}

var _plan: Dictionary
## Tunes numbers (balance/scripts/arena.gd); kept, or they are forgotten.
var _arena: Node
var _lost := []
var _samples := []
## Unit -> {at, since, cargo, told}.
var _watched := {}
var _stuck := []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1]))
	_arena = load(_plan.arena).new()
	for change: String in _plan.set:
		if not _arena._tune(change, _plan.set[change]):
			print("BAD There is no number \"%s\" to change" % change)
			get_tree().quit(1)
			return
	seed(int(_plan.seed))
	RenderingServer.render_loop_enabled = false
	GameRules.set_fog_of_war(_plan.fog)
	GameRules.set_difficulty(int(_plan.difficulty))
	EventBus.unit_destroyed.connect(_on_lost)
	get_tree().change_scene_to_file(_plan.scene)
	await get_tree().scene_changed
	await get_tree().physics_frame
	_prepare()
	var rules := MatchController.of(get_tree())
	Engine.max_physics_steps_per_frame = SPEED * 2
	GameSpeed.test_factor = SPEED
	while not rules.is_over and rules.elapsed < _plan.minutes * 60.0:
		await get_tree().physics_frame
		if rules.elapsed >= _samples.size() * SAMPLE:
			_sample(rules)
	print("MATCH ", JSON.stringify(_result(rules)))
	get_tree().quit()


## Blue gets the commander Red has; what only shows the match goes.
func _prepare() -> void:
	var scene := get_tree().current_scene
	var commander := CommanderAI.new()
	commander.team = Team.Id.BLUE
	commander.profile = load(COMMANDER)
	scene.add_child(commander)
	var systems: Node = scene.find_children("*", "MatchSystems", true, false)[0]
	for part in systems.get_children():
		if part is CanvasLayer or part is AudioDirector or part is WorldView:
			part.queue_free()


func _on_lost(node: Node) -> void:
	var unit := node as Unit
	if unit and SIDES.has(unit.team):
		_lost.append([snappedf(MatchController.of(get_tree()).elapsed, 0.1), SIDES[unit.team],
			unit.stats.display_name, roundi(unit.global_position.x), roundi(unit.global_position.y)])


func _sample(rules: MatchController) -> void:
	var economy := Economy.of(get_tree())
	var row := {"time": snappedf(rules.elapsed, 0.1), "on_map": ScrapPickup.total_on_map(get_tree())}
	for team: Team.Id in SIDES:
		var history: PackedInt32Array = rules.history[team]
		row[SIDES[team]] = {"worth": history[-1] if history.size() else 0,
			"bank": economy.get_scrap(team), "gathered": economy.gathered.get(team, 0)}
	_samples.append(row)
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		_watch(node as Unit, rules.elapsed)


## Harvesters that go for scrap or home, and units on the move, that do not get
## anywhere.
func _watch(unit: Unit, now: float) -> void:
	if unit == null or not unit.controller is UnitAIController or not SIDES.has(unit.team):
		return
	var ai := unit.controller as UnitAIController
	var cargo := CargoComponent.of(unit)
	var load_: int = cargo.amount if cargo else 0
	var seen: Dictionary = _watched.get_or_add(unit, {"at": unit.global_position, "since": now, "cargo": load_, "told": false})
	var state := String(ai.state_id())
	var busy := state == "move" or (ai is HarvesterController and (state == "return_cargo"
			or (state == "seek" and is_instance_valid((ai as HarvesterController).scrap_target))))
	if not busy or load_ != seen.cargo or unit.global_position.distance_to(seen.at) > STILL:
		_watched[unit] = {"at": unit.global_position, "since": now, "cargo": load_, "told": false}
	elif now - seen.since >= STUCK_SECONDS and not seen.told:
		seen.told = true
		_stuck.append([snappedf(seen.since, 0.1), SIDES[unit.team], unit.stats.display_name,
			roundi(seen.at.x), roundi(seen.at.y), "%s %s, load %d" % [ai.state_id(), ai.order_label(), load_]])


func _result(rules: MatchController) -> Dictionary:
	var built := {}
	var lost := {}
	for team: Team.Id in SIDES:
		built[SIDES[team]] = rules.built_by_name.get(team, {})
		lost[SIDES[team]] = rules.losses_by_name.get(team, {})
	return {"seconds": snappedf(rules.elapsed, 0.1), "winner": SIDES.get(rules.winner, "") if rules.is_over else "",
		"built": built, "lost": lost, "losses": _lost, "samples": _samples, "stuck": _stuck}
