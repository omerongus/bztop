class_name CommanderAI
extends Node
## Strategic AI for one team. Plays by the same rules as the player: it pays
## for units through its Foundry's ProductionQueue and commands them with the
## same Orders (Command pattern). Every `think_interval` it:
##   1. repairs: sends badly damaged combat units back to the Foundry,
##   2. defends: sends available units at enemies near its Foundry or harvesters,
##   3. produces: harvesters while there is scrap, sentries, then tanks,
##   4. attacks: forms Squads (see Squad): growing attack waves on the enemy
##      Foundry and small raids on the enemy's harvesting area,
##   5. runs its squads (gather → engage → return) and regroups idle units,
##   6. keeps a Constructor busy: a Scrap Silo by a distant field on its
##      side, then Gun Towers in front of the base.
## Its Foundry starts packed; the commander deploys it first (_keep_deployed).

## Group of every CommanderAI (the debug HUD lists them).
const GROUP := "commander_ai"
## Spacing (px) of the formation a squad gathers in.
const FORMATION_SPACING := 80.0
## A squad has "arrived" when this fraction of it is within ARRIVE_RADIUS.
const ARRIVE_FRACTION := 0.7
## Distance (px) to the objective that counts as arrived.
const ARRIVE_RADIUS := 260.0

## Team this commander plays.
@export var team: Team.Id = Team.Id.RED
## Behaviour tuning (what to build, wave sizes, timings).
@export var profile: CommanderProfile

## This team's Foundry (null once destroyed: the commander then stops).
var foundry: Foundry
## Number of attack waves sent so far.
var wave_number := 0
## Combat units (Light/Heavy) built so far; drives the Heavy Tank rhythm.
var combat_built := 0
## Seconds since the match started.
var elapsed := 0.0
## Squads currently on a task.
var squads: Array[Squad] = []

## Countdown to the next decision.
var _think_timer := 0.0
## Countdown to the next raid.
var _raid_timer := 0.0
## Units on their way to / being repaired (instance id -> true).
var _repairing := {}
## Sentries posted so far (used to pick the next guard slot).
var _sentries_posted := 0


func _ready() -> void:
	add_to_group(GROUP)
	_raid_timer = profile.raid_start
	_bind_foundry.call_deferred()


func _bind_foundry() -> void:
	foundry = _own_foundry()
	if foundry:
		foundry.unit_built.connect(_on_unit_built)


func _physics_process(delta: float) -> void:
	elapsed += delta
	_raid_timer -= delta
	_think_timer -= delta
	if _think_timer > 0.0:
		return
	_think_timer = profile.think_interval
	if not is_instance_valid(foundry) or foundry.is_queued_for_deletion():
		return
	_keep_deployed()
	var units := _own_units()
	_run_squads()
	_repair(units)
	_defend(units)
	_produce(units)
	_launch_wave(units)
	_launch_raid(units)
	_regroup(units)
	_construct(units)


## One-line status for the debug HUD.
func describe() -> String:
	var parts := ["%s cmd  waves %d  repairing %d" % [Team.Id.keys()[team], wave_number, _repairing.size()]]
	for squad in squads:
		parts.append(squad.describe())
	return "   ".join(parts)


# --- Decisions (static so they can be unit-tested) -------------------------

## What to build next given the current counts (queued orders included).
static func choose_build(p: CommanderProfile, harvesters: int, sentries: int, scrap_pieces: int, p_combat_built: int) -> BuildableData:
	if harvesters < p.desired_harvesters and scrap_pieces > 0:
		return p.harvester_item
	if sentries < p.desired_sentries:
		return p.sentry_item
	if p.heavy_every > 0 and p_combat_built % p.heavy_every == p.heavy_every - 1:
		return p.heavy_item
	if p.artillery_item and p.artillery_every > 0 and p_combat_built % p.artillery_every == p.artillery_every - 1:
		return p.artillery_item
	return p.light_item


## Combat units needed for wave number `number` (0-based).
static func wave_size(p: CommanderProfile, number: int) -> int:
	return mini(p.first_wave_size + number * p.wave_growth, p.max_wave_size)


## Wave size given the scrap left on the map: with the fields (nearly) empty
## the only income is wrecks, so attack with what we have to start a fight.
static func needed_wave_size(p: CommanderProfile, number: int, scrap_pieces: int) -> int:
	var size := wave_size(p, number)
	if scrap_pieces <= p.starved_scrap_pieces:
		size = mini(size, p.starved_wave_size)
	return size


## Fraction (0..1) of `positions` within `radius` of `point`.
static func fraction_near(positions: Array[Vector2], point: Vector2, radius: float) -> float:
	if positions.is_empty():
		return 0.0
	var near := positions.filter(func(p: Vector2): return p.distance_to(point) <= radius).size()
	return near / float(positions.size())


## Where to raid: the scrap closest to the enemy base but at least
## `min_distance` from it (enemy harvesters work there; the base itself is
## guarded). Returns null when there is no such scrap.
static func pick_raid_point(scrap: Array[Vector2], enemy_base: Vector2, min_distance: float) -> Variant:
	var best: Variant = null
	for point in scrap:
		var distance := point.distance_to(enemy_base)
		if distance >= min_distance and (best == null or distance < (best as Vector2).distance_to(enemy_base)):
			best = point
	return best


# --- Steps -----------------------------------------------------------------

func _run_squads() -> void:
	for squad in squads.duplicate():
		squad.prune()
		squad.phase_time += profile.think_interval
		if squad.members.is_empty():
			squads.erase(squad)
			continue
		match squad.phase:
			Squad.Phase.GATHER:
				var timeout := profile.gather_timeout
				if fraction_near(squad.positions(), squad.objective, ARRIVE_RADIUS) >= ARRIVE_FRACTION \
						or squad.phase_time > timeout:
					squad.set_phase(Squad.Phase.ENGAGE)
			Squad.Phase.ENGAGE:
				_engage(squad)
			Squad.Phase.RETURN:
				if fraction_near(squad.positions(), _rally_point(), ARRIVE_RADIUS * 1.5) >= ARRIVE_FRACTION \
						or squad.phase_time > profile.gather_timeout:
					squads.erase(squad)  # home: members are available again


func _engage(squad: Squad) -> void:
	var retreat_below := profile.wave_retreat_strength if squad.kind == Squad.Kind.WAVE else profile.raid_retreat_strength
	var raid_over := squad.kind == Squad.Kind.RAID and squad.phase_time > profile.raid_duration
	var base := _enemy_foundry()
	if squad.strength() < retreat_below or raid_over or (squad.kind == Squad.Kind.WAVE and base == null):
		_send_home(squad)
		return
	for unit in squad.members:
		var ai := unit.controller as UnitAIController
		var enemies := _enemies_near(unit.global_position, profile.engage_radius)
		if not enemies.is_empty():
			# Fight the closest enemy unit first (unless already on one).
			if not (ai.target_locked and is_instance_valid(ai.target) and ai.target is Unit and enemies.has(ai.target)):
				ai.give_order(AttackOrder.new(_closest(enemies, unit.global_position)))
		elif squad.kind == Squad.Kind.WAVE:
			if not (ai.target_locked and ai.target == base):
				ai.give_order(AttackOrder.new(base))  # nothing in the way: hit the Foundry
		else:
			_hunt(unit, squad)


## Raid member with no enemy unit close: go after the nearest enemy harvester
## around the raid area. Raids never assault buildings (that's the waves' job).
func _hunt(unit: Unit, squad: Squad) -> void:
	var ai := unit.controller as UnitAIController
	var prey: Unit = null
	for enemy in _enemies_near(squad.objective, profile.raid_hunt_radius):
		if enemy.controller is HarvesterController \
				and (prey == null or enemy.global_position.distance_to(unit.global_position) < prey.global_position.distance_to(unit.global_position)):
			prey = enemy
	if prey:
		if not (ai.target_locked and ai.target == prey):
			ai.give_order(AttackOrder.new(prey))
	elif (is_instance_valid(ai.target) and ai.target is Foundry) or unit.global_position.distance_to(squad.objective) > ARRIVE_RADIUS * 2.0:
		ai.give_order(MoveOrder.new(squad.objective, profile.raid_move_mode))  # don't drift into the enemy base


func _send_home(squad: Squad) -> void:
	squad.set_phase(Squad.Phase.RETURN)
	var slots := Formation.grid(_rally_point(), squad.members.size(), FORMATION_SPACING)
	for i in squad.members.size():
		squad.members[i].controller.give_order(MoveOrder.new(slots[i]))


func _repair(units: Array[Unit]) -> void:
	for id in _repairing.keys():
		if not is_instance_valid(instance_from_id(id)):
			_repairing.erase(id)
	for unit in units:
		if not _is_combat(unit):
			continue
		var id := unit.get_instance_id()
		var ratio := unit.health.ratio()
		if _repairing.has(id):
			if ratio >= profile.repaired_ratio:
				_repairing.erase(id)
			continue
		if ratio < profile.repair_ratio:
			for squad in squads:
				squad.remove(unit)
			_repairing[id] = true
			var spread := Vector2.from_angle(randf() * TAU) * randf() * 50.0
			unit.controller.give_order(MoveOrder.new(foundry.service_point() + spread))


func _defend(units: Array[Unit]) -> void:
	var responders := _available(units)
	if responders.is_empty():
		return
	var threats := _enemies_near(foundry.global_position, profile.defense_radius)
	if threats.is_empty():
		# Nothing at the base: protect harvesters with the closest few units.
		for unit in units:
			if _is_harvester(unit):
				threats.append_array(_enemies_near(unit.global_position, profile.harvester_defense_radius))
		if threats.is_empty():
			return
		var at := threats[0].global_position
		responders.sort_custom(func(a: Unit, b: Unit): return a.global_position.distance_to(at) < b.global_position.distance_to(at))
		responders = responders.slice(0, profile.harvester_responders)
	for unit in responders:
		var ai := unit.controller as UnitAIController
		if not ai.target_locked:
			ai.give_order(AttackOrder.new(_closest(threats, unit.global_position)))


## The Foundry starts packed: deploy it where it stands (the map puts it at a
## sensible base spot). If that ground is refused, drive toward the rally
## point and try again there.
func _keep_deployed() -> void:
	if foundry.mode != Foundry.Mode.PACKED:
		return
	var ai := foundry.controller as FoundryController
	if ai == null or ai.state_id() == &"move":
		return
	if foundry.deploy_problem(foundry.global_position) == "":
		ai.give_order(HoldOrder.new())
	else:
		ai.give_order(MoveOrder.new(foundry.global_position + foundry.rally_offset.normalized() * 150.0))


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
	if _wants_constructor(units) and item != profile.harvester_item:
		item = profile.constructor_item
	if item:
		foundry.build_item(item)  # fails while we can't afford it: we simply save up


func _wants_constructor(units: Array[Unit]) -> bool:
	if profile.constructor_item == null or combat_built < profile.constructor_after_combat:
		return false
	var count := foundry.production.items.count(profile.constructor_item)
	for unit in units:
		if unit.controller is ConstructorController:
			count += 1
	return count < profile.desired_constructors


## Gives idle Constructors a job: a silo first (if a distant field on our side
## still has scrap), then gun towers up to desired_towers.
func _construct(units: Array[Unit]) -> void:
	var idle: Array[ConstructorController] = []
	var towers := 0
	var silos := 0
	var planned := {}
	for unit in units:
		var ai := unit.controller as ConstructorController
		if ai:
			if ai.job:
				planned[ai.job] = planned.get(ai.job, 0) + 1
			elif ai.state_id() == &"standby":
				idle.append(ai)
		elif profile.tower_item and unit.scene_file_path == profile.tower_item.scene.resource_path:
			towers += 1
		elif profile.silo_item and unit.scene_file_path == profile.silo_item.scene.resource_path:
			silos += 1
	towers += planned.get(profile.tower_item, 0)
	silos += planned.get(profile.silo_item, 0)
	for ai in idle:
		var site: Variant = null
		var item: BuildableData = null
		if profile.silo_item and silos == 0:
			site = _silo_site()
			item = profile.silo_item
		if site == null and profile.tower_item and towers < profile.desired_towers and wave_number >= profile.towers_after_wave:
			site = _tower_site(towers)
			item = profile.tower_item
		if site == null:
			return
		ai.give_order(BuildOrder.new(item, site))
		if ai.job == item:
			if item == profile.silo_item:
				silos += 1
			else:
				towers += 1


## Next to the densest scrap on our side of the map at least
## silo_min_distance from the Foundry, or null.
func _silo_site() -> Variant:
	var enemy := _enemy_foundry()
	var points: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(ScrapPickup.GROUP):
		var p := (node as Node2D).global_position
		if p.distance_to(foundry.global_position) >= profile.silo_min_distance \
				and (enemy == null or p.distance_to(foundry.global_position) < p.distance_to(enemy.global_position)):
			points.append(p)
	var best: Variant = null
	var best_count := 0
	for p in points:
		var count := points.filter(func(q: Vector2): return q.distance_to(p) < 250.0).size()
		if count > best_count:
			best = p
			best_count = count
	if best == null:
		return null
	return _valid_site(profile.silo_item, (best as Vector2).move_toward(foundry.global_position, 160.0))


## The Nth tower post: an arc in front of the Foundry, outside the sentries.
func _tower_site(index: int) -> Variant:
	var facing := foundry.rally_offset.normalized()
	var angle := facing.angle() + (index % 3 - 1) * 0.7
	return _valid_site(profile.tower_item, foundry.global_position + Vector2.from_angle(angle) * profile.tower_distance)


## `point` or a nearby spot where `item` can be built, or null.
func _valid_site(item: BuildableData, point: Vector2) -> Variant:
	for ring in [0.0, 60.0, 120.0]:
		for step in (1 if ring == 0.0 else 8):
			var candidate: Vector2 = point + Vector2.from_angle(TAU * step / 8.0) * ring
			if Builder.site_problem(foundry, item, candidate) == "":
				return candidate
	return null


func _launch_wave(units: Array[Unit]) -> void:
	if elapsed < profile.first_wave_delay or _has_squad(Squad.Kind.WAVE):
		return
	var target := _enemy_foundry()
	if target == null:
		return
	var reserve := _available(units)
	var size := needed_wave_size(profile, wave_number, get_tree().get_node_count_in_group(ScrapPickup.GROUP))
	if reserve.size() - profile.home_guard < size:
		return
	var approach := (foundry.global_position - target.global_position).normalized()
	var staging := target.global_position + approach * profile.assault_standoff
	_form(Squad.Kind.WAVE, _closest_n(reserve, staging, size), staging)
	wave_number += 1


func _launch_raid(units: Array[Unit]) -> void:
	if _raid_timer > 0.0 or _has_squad(Squad.Kind.RAID):
		return
	var target := _enemy_foundry()
	var reserve := _available(units)
	if target == null or reserve.size() - profile.home_guard < profile.raid_size:
		return
	var scrap: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(ScrapPickup.GROUP):
		scrap.append((node as Node2D).global_position)
	var point = pick_raid_point(scrap, target.global_position, profile.raid_min_base_distance)
	if point == null:
		point = pick_raid_point(_enemy_harvester_positions(), target.global_position, profile.raid_min_base_distance)
	if point == null:
		return  # no scrap and no harvester out in the open: nothing worth raiding
	_form(Squad.Kind.RAID, _closest_n(reserve, point, profile.raid_size), point)
	_raid_timer = profile.raid_interval


func _form(kind: Squad.Kind, members: Array[Unit], objective: Vector2) -> void:
	var squad := Squad.new(kind, members, objective)
	squads.append(squad)
	var mode := profile.wave_move_mode if kind == Squad.Kind.WAVE else profile.raid_move_mode
	var slots := Formation.grid(objective, members.size(), FORMATION_SPACING)
	for i in members.size():
		members[i].controller.give_order(MoveOrder.new(slots[i], mode))


## Available units that ended up far from the base (e.g. after a defense)
## walk back to the rally point.
func _regroup(units: Array[Unit]) -> void:
	var rally := _rally_point()
	for unit in _available(units):
		var ai := unit.controller as UnitAIController
		if ai.state_id() == &"idle" and not ai.target_locked and ai.home.distance_to(rally) > profile.regroup_distance:
			var spread := Vector2.from_angle(randf() * TAU) * randf() * foundry.rally_spread
			ai.give_order(MoveOrder.new(rally + spread))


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


## Combat units free for a new task: not in a squad, not being repaired.
func _available(units: Array[Unit]) -> Array[Unit]:
	var busy := {}
	for squad in squads:
		for unit in squad.members:
			busy[unit] = true
	var result: Array[Unit] = []
	for unit in units:
		if _is_combat(unit) and not busy.has(unit) and not _repairing.has(unit.get_instance_id()):
			result.append(unit)
	return result


## Positions of the enemy's harvesters (raid targets when the fields are empty).
func _enemy_harvester_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team != team and _is_harvester(unit) \
				and Visibility.team_sees(get_tree(), team, unit.global_position):
			result.append(unit.global_position)
	return result


func _has_squad(kind: Squad.Kind) -> bool:
	return squads.any(func(s: Squad): return s.kind == kind)


func _closest_n(units: Array[Unit], point: Vector2, count: int) -> Array[Unit]:
	var sorted := units.duplicate()
	sorted.sort_custom(func(a: Unit, b: Unit): return a.global_position.distance_to(point) < b.global_position.distance_to(point))
	return sorted.slice(0, count)


func _rally_point() -> Vector2:
	return foundry.global_position + foundry.rally_offset


func _is_harvester(unit: Unit) -> bool:
	return unit.controller is HarvesterController


func _is_sentry(unit: Unit) -> bool:
	var ai := unit.controller as UnitAIController
	return ai != null and ai.profile != null and ai.profile.holds_position


func _is_combat(unit: Unit) -> bool:
	return unit.is_armed() and unit.is_mobile() and not _is_sentry(unit) and not _is_harvester(unit)


func _queued_combat() -> int:
	return foundry.production.items.filter(func(b): return b == profile.light_item or b == profile.heavy_item \
		or (b != null and b == profile.artillery_item)).size()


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
				and unit.global_position.distance_to(center) <= radius \
				and Visibility.team_sees(get_tree(), team, unit.global_position):  # fog of war: no peeking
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
