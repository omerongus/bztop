extends Node
## Plays one mission of the campaign without drawing it: it does what the steps
## ask for. Started by campaign.py, never by hand. The user arguments are this
## file and a JSON:
##   {"mission": "res://campaign/missions/x.tres", "seed": 1, "minutes": 25,
##    "speed": 10}
## Prints one line "MISSION {json}".
##
## Who plays: the player's tank fights like a tank of the computer and goes where
## the step points; the base is run by the commander AI of the skirmishes; the
## army attacks together. In a mission without a Foundry it drives and attacks
## with what there is. It does not read, get out, lay mines or use the mortar.
## It does not seek side goals: it says which were done on the way.

## Seconds between two samples and two decisions.
const SAMPLE := 5.0
const THINK := 1.0
## Game seconds in one step before it counts as a dead end.
const STEP_LIMIT := 480.0
## Scrap worth of army it wants before it attacks a building, and the least it
## goes on with; after PATIENCE seconds it goes with what there is.
const ARMY := 200
const ARMY_BROKEN := 60
const PATIENCE := 150.0
## Enemies this close (px) to the Foundry are fought first.
const HOME_RADIUS := 900.0
const COMMANDER := "res://data/ai/commander_normal.tres"
const PILOT_PROFILE := "res://data/ai/default_ai.tres"
## Goals it knows how to reach.
const KNOWN: Array[StringName] = [&"read", &"reach", &"targets_destroyed", &"foundry_deployed", &"deployed",
	&"own", &"own_any", &"enemy_foundry_destroyed", &"survive", &"destroyed_named", &"scrap_delivered", &"health_below"]


## The player's tank, driven by a brain of the computer.
class Pilot extends PlayerController:
	var brain: UnitAIController

	func attach(unit: Node2D) -> void:
		if brain:
			brain.queue_free()
		brain = UnitAIController.new()
		brain.profile = load(PILOT_PROFILE)
		add_child(brain)
		brain.attach(unit)

	func update_intent(unit: Node2D, delta: float) -> void:
		brain.update_intent(unit, delta)
		for part in [&"move_dir", &"aim_point", &"fire_primary", &"fire_secondary", &"boost"]:
			set(part, brain.get(part))


var _plan: Dictionary
var _director: TutorialDirector
var _team: Team.Id
var _time := 0.0
var _steps := []
var _samples := []
var _lost := []
var _killed := []
var _pilot_lost := 0
var _had_base := false
var _skipped := []
var _attacking := false
var _waited := 0.0
var _goal := Vector2.INF


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1]))
	seed(int(_plan.seed))
	RenderingServer.render_loop_enabled = false
	var mission := load(_plan.mission) as TutorialMission
	EventBus.unit_destroyed.connect(_on_destroyed)
	get_tree().change_scene_to_file(mission.map)
	await get_tree().scene_changed
	_director = TutorialDirector.of(get_tree())
	_director.mission = mission  # also one that is not in the catalogue yet
	_team = Visibility.player_team(get_tree())
	_quiet()
	Engine.max_physics_steps_per_frame = int(_plan.speed) * 2
	GameSpeed.test_factor = _plan.speed
	var next := 0.0
	var step := -1
	while not _director.finished and not _director.failed and _time < _plan.minutes * 60.0:
		await get_tree().physics_frame
		_time += get_physics_process_delta_time()
		if _director.step_index != step:
			step = _director.step_index
			_steps.append({"began": snappedf(_time, 0.1)})
			_waited = 0.0
		if _director.step_time > STEP_LIMIT:
			break
		var now := _director.current_step()
		if now and not now.goal in KNOWN:
			_skip()
			continue
		if _time >= next:
			next = _time + THINK
			_think()
		if _time >= _samples.size() * SAMPLE:
			_sample()
	print("MISSION ", JSON.stringify({"seconds": snappedf(_time, 0.1), "won": _director.finished, "lost": _director.failed,
		"reason": _director.fail_reason, "stopped_at": _director.step_index, "steps": _steps, "samples": _samples, "losses": _lost, "kills": _killed,
		"pilot_lost": _pilot_lost, "skipped": _skipped, "side_goals": mission.side_goals.map(func(goal: SideGoal) -> Dictionary:
			return {"text": goal.text, "done": goal in _director.side_done})}))
	get_tree().quit()


## What only shows the mission goes; the end screen would pause the game. The
## view stays, because the units draw on its layers.
func _quiet() -> void:
	var scene := get_tree().current_scene
	var view := WorldView.of(get_tree())
	for kind in ["CanvasLayer", "AudioDirector", "CommandInput"]:
		for part in scene.find_children("*", kind, true, false):
			if not (view and view.is_ancestor_of(part)):
				part.queue_free()


## A step the bot cannot do counts as done, and the result says so.
func _skip() -> void:
	_skipped.append(_director.step_index)
	_director.step_index += 1
	if _director.current_step():
		_director._start_step()
	else:
		_director.finished = true


# --- Playing ----------------------------------------------------------------

func _think() -> void:
	var step := _director.current_step()
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	if step == null:
		return
	if body and not body.controller is Pilot:
		var old := body.controller
		body.set_controller(Pilot.new())
		old.queue_free()
		_goal = Vector2.INF
	var foundry := Foundry.of_team(get_tree(), _team)
	_run_base(foundry, step)
	var enemies := _wanted(step)
	var near := _units(Brood.TEAM).filter(func(u): return u.is_mobile() and u.global_position.distance_to(foundry.global_position) < HOME_RADIUS) \
		if foundry else []
	var army := _army()
	if body and body.stats.on_foot:
		Crew.hop(body)  # a tank next to it, or a new one when it is ready
	elif body:
		_drive(body, step, foundry, near if not near.is_empty() else enemies.filter(func(u): return u.is_mobile()))
	_waited += THINK
	var worth := _worth(army)
	# Without a Foundry the army does not grow: nothing to wait for.
	_attacking = not enemies.is_empty() and (foundry == null or worth >= ARMY or _waited > PATIENCE or (_attacking and worth >= ARMY_BROKEN))
	if not near.is_empty():
		_attack(army, near)
	elif _attacking:
		_attack(army + ([body] if body and not body.stats.on_foot else []), enemies)


## The enemies the step wants destroyed.
func _wanted(step: TutorialStep) -> Array:
	if step.goal == &"enemy_foundry_destroyed":
		var base := Foundry.of_team(get_tree(), Brood.TEAM)
		return [base] if base else []
	return TutorialChecks.targets(_director, step)


## Where the player's tank goes: at the enemy, to the marker, or home (`foundry`
## may be null: then there is no home).
func _drive(body: Unit, step: TutorialStep, foundry: Foundry, targets: Array) -> void:
	var brain := (body.controller as Pilot).brain
	if foundry and body.health.ratio() < 0.35:
		_go(brain, foundry.service_point(), MoveMode.Id.RUSH)
	elif foundry and body.health.ratio() < 0.9 and body.global_position.distance_to(foundry.service_point()) < 200.0 and targets.is_empty():
		return  # it is being repaired
	elif not targets.is_empty():
		_attack([body], targets)
	elif step.goal == &"scrap_delivered" and body.cargo and not body.cargo.is_full() and ScrapPickup.total_on_map(get_tree()) > 0:
		_go(brain, _closest(get_tree().get_nodes_in_group(ScrapPickup.GROUP), body.global_position).global_position, MoveMode.Id.RUSH)
	elif _director.marker_position().is_finite() and step.goal in [&"reach", &"survive", &"read"]:
		_go(brain, _director.marker_position(), MoveMode.Id.SWEEP)
	elif foundry and not _attacking:
		_go(brain, foundry.service_point(), MoveMode.Id.SWEEP)


func _go(brain: UnitAIController, at: Vector2, mode: MoveMode.Id) -> void:
	if brain.move_active and _goal.distance_to(at) < 60.0 or brain.unit.global_position.distance_to(at) < 50.0:
		return
	_goal = at
	brain.give_order(MoveOrder.new(at, mode))


func _attack(units: Array, targets: Array) -> void:
	for unit: Unit in units:
		var ai: UnitAIController = (unit.controller as Pilot).brain if unit.controller is Pilot else unit.controller
		if not ai.target_locked:
			ai.give_order(AttackOrder.new(_closest(targets, unit.global_position)))


## The Foundry goes where the step says; then the commander builds.
func _run_base(foundry: Foundry, step: TutorialStep) -> void:
	if foundry and foundry.is_deployed() and not CommanderAI.GROUP in get_groups():
		add_to_group(CommanderAI.GROUP)  # once
		var commander := CommanderAI.new()
		commander.team = _team
		commander.use_difficulty = false
		var profile := (load(COMMANDER) as CommanderProfile).duplicate() as CommanderProfile
		profile.first_wave_delay = INF  # this script says when to attack
		profile.raid_start = INF
		commander.profile = profile
		get_tree().current_scene.add_child(commander)
	elif foundry and foundry.mode == MobileBuilding.Mode.PACKED and step.goal == &"foundry_deployed":
		var ai := foundry.controller as UnitAIController
		var at := _director.marker_position()
		if ai and ai.state_id() != &"move":
			ai.give_order(MoveOrder.new(at) if at.is_finite() and foundry.global_position.distance_to(at) > 60.0 else HoldOrder.new())
	if step.goal in [&"own", &"own_any"]:
		for building in MobileBuilding.of_team_all(get_tree(), _team):
			for item in building.buildables:
				if item.display_name in step.goal_arg.split("|") and building.production.items.is_empty():
					building.build_item(item)


# --- Looking ----------------------------------------------------------------

func _units(team: Team.Id) -> Array:
	return get_tree().get_nodes_in_group(Unit.ALL_GROUP).filter(func(u): return u is Unit and u.team == team and not u.health.is_dead)


## Tanks that can be sent somewhere (no Sentries, no player).
func _army() -> Array:
	return _units(_team).filter(func(u): return u.is_mobile() and u.is_armed() and not u.is_player_controlled() \
		and u.controller is UnitAIController and not (u.controller as UnitAIController).profile.holds_position)


func _worth(units: Array) -> int:
	return units.reduce(func(sum, u): return sum + u.stats.scrap_value, 0)


func _closest(nodes: Array, at: Vector2) -> Node2D:
	return nodes.reduce(func(best, n): return n if best == null or n.global_position.distance_squared_to(at) \
		< best.global_position.distance_squared_to(at) else best, null)


func _on_destroyed(node: Node) -> void:
	var unit := node as Unit
	if unit == null:
		return
	var row := [snappedf(_time, 0.1), unit.stats.display_name, unit.stats.scrap_value]
	if unit.team == _team:
		_lost.append(row)
		if unit.is_player_controlled() or unit.is_in_group(Unit.PLAYER_GROUP):
			_pilot_lost += 1
	else:
		_killed.append(row)


func _sample() -> void:
	var foundry := Foundry.of_team(get_tree(), _team)
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	_had_base = _had_base or foundry != null
	var no_base: Variant = 0.0 if _had_base else null  # destroyed, or the mission has none
	_samples.append({"step": _director.step_index, "base": snappedf(foundry.health.ratio(), 0.01) if foundry else no_base,
		"tank": snappedf(body.health.ratio(), 0.01) if body and not body.stats.on_foot else 0.0,
		"army": _worth(_army()), "enemies": _worth(_units(Brood.TEAM).filter(func(u): return u.is_mobile())),
		"bank": Economy.of(get_tree()).get_scrap(_team), "on_map": ScrapPickup.total_on_map(get_tree())})
