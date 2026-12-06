class_name CommanderAI
extends Node
## Strategic AI for one team. Plays by the same rules as the player: it pays
## for units through its Foundry's ProductionQueue and commands them with the
## same Orders (Command pattern). Every `think_interval` it:
##   1. defends: sends home units at enemies near its Foundry,
##   2. produces: harvesters while there is scrap, sentries, then tanks,
##   3. attacks: once enough idle combat units exist, sends them as a wave
##      toward the enemy Foundry (waves grow over the match).

## Team this commander plays.
@export var team: Team.Id = Team.Id.RED
## Behaviour tuning (what to build, wave sizes, timings).
@export var profile: CommanderProfile

## This team's Foundry (null once destroyed: the commander then stops).
var foundry: Foundry
## Number of waves sent so far.
var wave_number := 0
## Combat units (Light/Heavy) built so far; drives the Heavy Tank rhythm.
var combat_built := 0
## Seconds since the match started.
var elapsed := 0.0

## Countdown to the next decision.
var _think_timer := 0.0
## Units currently assigned to an attack wave (instance id -> true).
var _wave_members := {}
## Sentries posted so far (used to pick the next guard slot).
var _sentries_posted := 0


func _ready() -> void:
	_bind_foundry.call_deferred()


func _bind_foundry() -> void:
	foundry = _own_foundry()
	if foundry:
		foundry.unit_built.connect(_on_unit_built)


func _physics_process(delta: float) -> void:
	elapsed += delta
	_think_timer -= delta
	if _think_timer > 0.0:
		return
	_think_timer = profile.think_interval
	if not is_instance_valid(foundry) or foundry.is_queued_for_deletion():
		return
	var units := _own_units()
	_defend(units)
	_produce(units)
	_attack(units)


# --- Decisions (static so they can be unit-tested) -------------------------

## What to build next given the current counts (queued orders included).
static func choose_build(p: CommanderProfile, harvesters: int, sentries: int, scrap_pieces: int, p_combat_built: int) -> BuildableData:
	if harvesters < p.desired_harvesters and scrap_pieces > 0:
		return p.harvester_item
	if sentries < p.desired_sentries:
		return p.sentry_item
	if p.heavy_every > 0 and p_combat_built % p.heavy_every == p.heavy_every - 1:
		return p.heavy_item
	return p.light_item


## Combat units needed for wave number `number` (0-based).
static func wave_size(p: CommanderProfile, number: int) -> int:
	return mini(p.first_wave_size + number * p.wave_growth, p.max_wave_size)


# --- Steps -----------------------------------------------------------------

func _defend(units: Array[Unit]) -> void:
	var threats := _enemies_near(foundry.global_position, profile.defense_radius)
	if threats.is_empty():
		return
	for unit in _home_guard(units):
		var ai := unit.controller as UnitAIController
		if ai.target_locked:
			continue
		ai.give_order(AttackOrder.new(_closest(threats, unit.global_position)))


func _produce(units: Array[Unit]) -> void:
	var queue := foundry.production.items
	if queue.size() >= profile.max_queue:
		return
	var harvesters := queue.count(profile.harvester_item)
	var sentries := queue.count(profile.sentry_item)
	for unit in units:
		if _is_harvester(unit):
			harvesters += 1
		elif _is_sentry(unit):
			sentries += 1
	var scrap_pieces := get_tree().get_node_count_in_group(ScrapPickup.GROUP)
	var item := choose_build(profile, harvesters, sentries, scrap_pieces, combat_built + _queued_combat())
	if item:
		foundry.build_item(item)  # fails while we can't afford it: we simply save up


func _attack(units: Array[Unit]) -> void:
	if elapsed < profile.first_wave_delay:
		return
	var target := _enemy_foundry()
	if target == null:
		return
	var reserve := _home_guard(units)
	if reserve.size() < wave_size(profile, wave_number):
		return
	var approach := (foundry.global_position - target.global_position).normalized()
	var staging := target.global_position + approach * profile.assault_standoff
	var slots := Formation.grid(staging, reserve.size(), 80.0)
	for i in reserve.size():
		reserve[i].controller.give_order(MoveOrder.new(slots[i]))
		_wave_members[reserve[i].get_instance_id()] = true
	wave_number += 1


func _on_unit_built(unit: Unit) -> void:
	if _is_sentry(unit):
		unit.controller.give_order(MoveOrder.new(_sentry_slot(_sentries_posted)))
		_sentries_posted += 1
	elif _is_combat(unit):
		combat_built += 1


# --- Helpers ---------------------------------------------------------------

func _own_units() -> Array[Unit]:
	var result: Array[Unit] = []
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and not unit.is_queued_for_deletion() and unit.controller is UnitAIController:
			result.append(unit)
	return result


## Combat units not out on a wave (the Foundry's defenders and next wave).
func _home_guard(units: Array[Unit]) -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in units:
		if _is_combat(unit) and not _wave_members.has(unit.get_instance_id()):
			result.append(unit)
	return result


func _is_harvester(unit: Unit) -> bool:
	return unit.controller is HarvesterController


func _is_sentry(unit: Unit) -> bool:
	var ai := unit.controller as UnitAIController
	return ai != null and ai.profile != null and ai.profile.holds_position


func _is_combat(unit: Unit) -> bool:
	return unit.primary != null and not _is_sentry(unit) and not _is_harvester(unit)


func _queued_combat() -> int:
	return foundry.production.items.filter(func(b): return b == profile.light_item or b == profile.heavy_item).size()


func _own_foundry() -> Foundry:
	for node in get_tree().get_nodes_in_group(Foundry.GROUP):
		if (node as Foundry).team == team:
			return node
	return null


func _enemy_foundry() -> Foundry:
	var best: Foundry = null
	for node in get_tree().get_nodes_in_group(Foundry.GROUP):
		var other := node as Foundry
		if other.team != team and other.team != Team.Id.NEUTRAL and not other.is_queued_for_deletion() \
				and (best == null or other.global_position.distance_to(foundry.global_position) < best.global_position.distance_to(foundry.global_position)):
			best = other
	return best


func _enemies_near(center: Vector2, radius: float) -> Array[Unit]:
	var result: Array[Unit] = []
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team != team and unit.team != Team.Id.NEUTRAL and not unit.is_queued_for_deletion() \
				and unit.global_position.distance_to(center) <= radius:
			result.append(unit)
	return result


func _closest(units: Array[Unit], point: Vector2) -> Unit:
	var best: Unit = units[0]
	for unit in units:
		if unit.global_position.distance_squared_to(point) < best.global_position.distance_squared_to(point):
			best = unit
	return best


## Guard post for the Nth sentry: an arc in front of the Foundry, facing the map centre.
func _sentry_slot(index: int) -> Vector2:
	var facing := foundry.rally_offset.normalized()
	var spread := 0.6  # radians between posts
	var angle := facing.angle() + (index % 4 - 1.5) * spread
	return foundry.global_position + Vector2.from_angle(angle) * profile.sentry_distance
