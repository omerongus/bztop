class_name SiegeDirector
extends Node
## The endless siege on one sector (ENDLESS mode): sends Brood waves that
## keep growing from the map's Maw markers at the player's Foundry, warns
## before each one, counts the waves wiped out, arms the Spawning Pits, keeps
## Gorgers out eating scrap and lets new pits grow (BroodExpansion). The host
## runs it; online guests only show it. Tuning: SiegeProfile.

## Emitted when wave `number` is sent from `maw`.
signal wave_started(number: int, maw: Vector2)
## Emitted when every unit of wave `number` is gone.
signal wave_cleared(number: int)

## Group of the director (see of()).
const GROUP := "siege_director"
## Prefix of the Maw markers (children of the map's "Markers").
const MAW_PREFIX := "Maw"
## Units of a wave appear within this distance (px) of their Maw.
const SPAWN_SPREAD := 90.0
## Distance (px) beyond a pit's radius where its Gorgers appear.
const GORGER_DISTANCE := 55.0
## Seconds between checks of which waves are wiped out.
const CHECK_INTERVAL := 0.5
## Profile used when none is set.
const DEFAULT_PROFILE := "res://data/endless/siege_normal.tres"

## Tuning of this siege.
@export var profile: SiegeProfile

## Number of the last wave sent (counted over the whole run).
var wave := 0
## Seconds until the next wave.
var countdown := 0.0
## Units still alive of each wave not yet wiped out: wave number -> Array[Unit].
var _waves := {}
## Gorgers sent by this director that may still be alive.
var _gorgers: Array[Unit] = []
## Maw of the next wave once announced (Vector2.INF before).
var _next_maw := Vector2.INF
## Scrap value of each Brood unit key (cache).
var _costs := {}
## Seconds until the next check of the waves (_check_waves()).
var _check_timer := 0.0
## Picks Maws, wave units and Gorger pits (seeded from the sector).
var _rng := RandomNumberGenerator.new()


## The sector's director, or null outside ENDLESS mode.
static func of(tree: SceneTree) -> SiegeDirector:
	return tree.get_first_node_in_group(GROUP) as SiegeDirector if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	if profile == null:
		profile = load(DEFAULT_PROFILE) as SiegeProfile
	var run := RunState.current
	wave = run.waves_sent if run else 0
	_rng.seed = (run.sector_seed() if run else 1) + 1
	countdown = profile.first_delay
	var expansion := BroodExpansion.new()
	expansion.interval = profile.expansion_interval
	add_child(expansion)
	EventBus.unit_spawned.connect(_arm_pit)
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	_arm_existing_pits.call_deferred()


func _physics_process(delta: float) -> void:
	if NetSession.is_guest(get_tree()):
		return
	var match_controller := MatchController.of(get_tree())
	if match_controller and match_controller.is_over:
		return
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = CHECK_INTERVAL
		_check_waves()
	countdown -= delta
	if not _next_maw.is_finite() and countdown <= profile.warning_time:
		_next_maw = _pick_maw()
		EventBus.alert_raised.emit("Brood wave %d incoming. Contact on the tacmap." % (wave + 1), _next_maw, true)
	if countdown <= 0.0:
		send_wave()


## Sends the next wave now; returns its units.
func send_wave() -> Array[Unit]:
	wave += 1
	var run := RunState.current
	if run:
		run.waves_sent = wave
	var maw := _next_maw if _next_maw.is_finite() else _pick_maw()
	_next_maw = Vector2.INF
	countdown = profile.interval
	var budget := profile.budget(wave, run.depth if run else 0, GameRules.difficulty())
	var keys := compose(budget, _costs_for(wave), _rng)
	var room := maxi(profile.max_alive - _alive_count(), 0)
	var target := Brood.default_target(get_tree(), maw)
	var made: Array[Unit] = []
	for key in keys.slice(0, room):
		var spot := maw + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * SPAWN_SPREAD
		var unit := Brood.spawn(get_tree(), key, Terrain.open_spot(get_tree(), spot))
		if unit:
			Brood.send(unit, target)
			made.append(unit)
	_waves[wave] = made
	if wave >= profile.gorger_wave:
		_send_gorger()
	wave_started.emit(wave, maw)
	if made.is_empty():
		_clear(wave)
	return made


## Units for a wave: random picks among `costs` (Brood key -> scrap value,
## keys costing 0 or less are ignored) until `budget` can't buy any more.
static func compose(budget: int, costs: Dictionary, rng: RandomNumberGenerator) -> PackedStringArray:
	var result := PackedStringArray()
	var keys: Array = costs.keys().filter(func(key) -> bool: return int(costs[key]) > 0)
	keys.sort()
	var left := budget
	while true:
		var affordable: Array = keys.filter(func(key) -> bool: return int(costs[key]) <= left)
		if affordable.is_empty():
			break
		var key: String = affordable[rng.randi_range(0, affordable.size() - 1)]
		result.append(key)
		left -= int(costs[key])
	return result


## Wave units alive now (all waves).
func alive_count() -> int:
	return _alive_count()


func _alive_count() -> int:
	var count := 0
	for units: Array in _waves.values():
		count += units.size()
	return count


## Scrap value of every key unlocked by wave `number`.
func _costs_for(number: int) -> Dictionary:
	var result := {}
	for key in profile.unlocked(number):
		if not _costs.has(key):
			var stats := load("res://data/units/%s.tres" % key) as UnitStats
			_costs[key] = stats.scrap_value if stats else 0
		result[key] = _costs[key]
	return result


## A random Maw marker of the sector (the map centre if it has none).
func _pick_maw() -> Vector2:
	var scene_root := get_tree().current_scene
	var markers := scene_root.get_node_or_null("Markers") if scene_root else null
	var maws: Array[Vector2] = []
	if markers:
		for child in markers.get_children():
			if String(child.name).begins_with(MAW_PREFIX):
				maws.append((child as Node2D).global_position)
	if maws.is_empty():
		return Vector2.ZERO
	return maws[_rng.randi_range(0, maws.size() - 1)]


## Drops dead units from the waves and clears the waves left empty.
func _check_waves() -> void:
	for number: int in _waves.keys():
		var units: Array = _waves[number]
		var alive := units.filter(func(u) -> bool: return is_instance_valid(u) and not (u as Unit).health.is_dead)
		_waves[number] = alive
		if alive.is_empty():
			_clear(number)


## Wave `number` is wiped out: count it and tell the player.
func _clear(number: int) -> void:
	_waves.erase(number)
	var run := RunState.current
	if run:
		run.waves_cleared += 1
		run.sector_waves += 1
	wave_cleared.emit(number)
	EventBus.alert_raised.emit("Wave %d wiped out." % number, Vector2.INF, false)


## A Gorger from a random living pit, while fewer than gorgers_max are out.
func _send_gorger() -> void:
	_gorgers.assign(_gorgers.filter(func(u) -> bool: return is_instance_valid(u) and not (u as Unit).health.is_dead))
	if _gorgers.size() >= profile.gorgers_max:
		return
	var pits := Brood.living_named(get_tree(), Brood.TEAM, Brood.PIT_NAME)
	if pits.is_empty():
		return
	var pit: Unit = pits[_rng.randi_range(0, pits.size() - 1)]
	var at := pit.global_position + Vector2.from_angle(_rng.randf() * TAU) * (pit.stats.radius + GORGER_DISTANCE)
	var gorger := Brood.spawn(get_tree(), "gorger", Terrain.open_spot(get_tree(), at))
	if gorger:
		_gorgers.append(gorger)


## Wakes a Brood pit's spawner with the profile's pit settings (once per pit).
func _arm_pit(node: Node) -> void:
	var unit := node as Unit
	if unit == null or unit.team != Brood.TEAM or unit.has_meta(&"siege_armed"):
		return
	var spawner := unit.get_node_or_null("BroodSpawner") as BroodSpawner
	if spawner == null:
		return
	unit.set_meta(&"siege_armed", true)
	spawner.interval = profile.pit_interval
	spawner.wave_size = profile.pit_wave_size
	spawner.cap = profile.pit_cap
	spawner.first_delay = profile.pit_first_delay
	spawner.active = false
	spawner.wake()


## Arms the pits the sector starts with.
func _arm_existing_pits() -> void:
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		_arm_pit(node)


## Counts the Brood destroyed in the run.
func _on_unit_destroyed(unit: Node) -> void:
	var run := RunState.current
	if run and unit.get("team") == Brood.TEAM:
		run.kills += 1
