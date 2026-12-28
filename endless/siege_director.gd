class_name SiegeDirector
extends Node
## The endless siege on one sector (ENDLESS mode): sends Brood waves that
## keep growing from the map's Maw markers at the player's Foundry, warns
## before each one, counts the waves wiped out, arms the Spawning Pits, keeps
## Gorgers out eating scrap and lets new pits grow (BroodExpansion). The host
## runs it; online guests only show it. Tuning: SiegeProfile.
## Wrecks of the Brood leave only SiegeProfile.brood_salvage of their value.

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
## Share of a split wave that comes from its first Maw.
const SPLIT_SHARE := 0.6
## Name of the flank Maw marker (layout index 2, on the base side of the
## wall). It opens with the split waves: earlier waves come from the front.
const FLANK_MAW := "Maw3"
## Names of the special waves (SiegeProfile.special_every), by the one unit
## they are made of. HUNTERS go for the Harvesters instead of the Foundry.
const SPECIAL_NAMES := {"skitter": "SWARM", "stalker": "HUNTERS", "brute": "SPEARHEAD"}
const HUNTERS := "stalker"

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
## Maws of the next wave once announced (empty before).
var _next_maws: Array[Vector2] = []
## Units of the next wave once announced.
var _next_keys := PackedStringArray()
## The next wave goes for the Harvesters (HUNTERS).
var _next_hunts := false
## The sector's modifier.
var modifier := SectorModifier.Id.NONE
## Display name of each Brood unit key (cache).
var _names := {}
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
	modifier = SectorModifier.current()
	profile = profile.duplicate() as SiegeProfile  # the modifier changes it
	SectorModifier.apply_to(profile, modifier)
	_announce_modifier.call_deferred()
	wave = run.waves_sent if run else 0
	_rng.seed = (run.sector_seed() if run else 1) + 1
	countdown = profile.first_delay
	var expansion := BroodExpansion.new()
	expansion.interval = profile.expansion_interval
	add_child(expansion)
	add_child(UpgradeApplier.new())
	EventBus.unit_spawned.connect(_adopt_brood)
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	_arm_existing_pits.call_deferred()


## Tells this player what is special about the sector, and brings the night.
func _announce_modifier() -> void:
	if modifier == SectorModifier.Id.NONE:
		return
	EventBus.alert_raised.emit("%s: %s" % [SectorModifier.NAMES[modifier],
		SectorModifier.DESCRIPTIONS[modifier]], Vector2.INF, false)
	if modifier == SectorModifier.Id.NIGHT:
		var visibility := Visibility.of(get_tree())
		if visibility:
			visibility.sight_scale = SectorModifier.NIGHT_SIGHT
		var night := CanvasModulate.new()
		night.color = SectorModifier.NIGHT_TINT
		get_tree().current_scene.add_child(night)


func _physics_process(delta: float) -> void:
	if NetSession.is_guest(get_tree()):
		return
	var match_controller := MatchController.of(get_tree())
	if match_controller and match_controller.is_over:
		return
	if _coop() and RunState.current:
		RunState.current.take_turns(delta)
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = CHECK_INTERVAL
		_check_waves()
	countdown -= delta
	if _next_maws.is_empty() and countdown <= profile.warning_time:
		_plan_wave()
	if countdown <= 0.0:
		send_wave()


## Sends the next wave now (planning it first if it was not announced);
## returns its units.
func send_wave() -> Array[Unit]:
	if _next_maws.is_empty():
		_plan_wave()
	wave += 1
	var run := RunState.current
	if run:
		run.waves_sent = wave
	var maws := _next_maws
	var keys := _next_keys
	_next_maws = []
	_next_keys = PackedStringArray()
	countdown = profile.interval
	var cap := profile.max_alive + (profile.coop_alive_bonus if _coop() else 0)
	var room := maxi(cap - _alive_count(), 0)
	keys = keys.slice(0, room)
	var first_share := ceili(keys.size() * SPLIT_SHARE) if maws.size() > 1 else keys.size()
	var made: Array[Unit] = []
	for i in keys.size():
		var maw: Vector2 = maws[0] if i < first_share else maws[1]
		var spot := maw + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * SPAWN_SPREAD
		var unit := Brood.spawn(get_tree(), keys[i], Terrain.open_spot(get_tree(), spot))
		if unit:
			Brood.send(unit, _wave_target(maw))
			made.append(unit)
	_next_hunts = false
	_waves[wave] = made
	if wave >= profile.gorger_wave:
		_send_gorger()
	wave_started.emit(wave, maws[0])
	if made.is_empty():
		_clear(wave)
	return made


## Where a wave from `maw` goes: the nearest Foundry, or the nearest Harvester
## for a wave of HUNTERS.
func _wave_target(maw: Vector2) -> Vector2:
	var target := Brood.default_target(get_tree(), maw)
	if not _next_hunts:
		return target
	var team := Visibility.player_team(get_tree())
	var best := INF
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and unit.controller is HarvesterController:
			var distance := unit.global_position.distance_to(maw)
			if distance < best:
				best = distance
				target = unit.global_position
	return target


## The Brood's answer to a lift-off: a wave now, its budget x surge_scale.
func surge() -> void:
	_next_maws = []
	_next_keys = PackedStringArray()
	_plan_wave(profile.surge_scale)
	send_wave()


## Online co-op guest: copies the host's wave number and countdown (the host
## runs the siege; see NetSync.receive_run).
func mirror(p_wave: int, p_countdown: float) -> void:
	wave = p_wave
	countdown = p_countdown


## Chooses the next wave's Maws and units and announces them: where from (as
## seen from the Foundry) and what is coming.
func _plan_wave(scale := 1.0) -> void:
	var number := wave + 1
	var run := RunState.current
	var special := profile.is_special(number)
	var split := number >= profile.split_wave and not special  # a special wave comes as one
	_next_maws = [_pick_maw(number >= profile.split_wave)]
	if split:
		var second := _pick_maw(true)
		for i in 8:
			if second != _next_maws[0]:
				break
			second = _pick_maw(true)
		if second != _next_maws[0]:
			_next_maws.append(second)
	var players := profile.coop_scale if _coop() else 1.0
	var budget := int(profile.budget(number, run.depth if run else 0, GameRules.difficulty()) * scale * players)
	var costs := _costs_for(number)
	var title := "Brood wave %d" % number
	_next_hunts = false
	if special:
		var kind := special_kind(costs, _rng)
		costs = {kind: costs[kind]}
		budget = maxi(int(budget * profile.special_scale), int(costs[kind]))
		title = "%s, wave %d," % [SPECIAL_NAMES.get(kind, "SWARM"), number]
		_next_hunts = kind == HUNTERS
	_next_keys = compose(budget, costs, _rng)
	var from := PackedStringArray()
	for maw in _next_maws:
		var foundry := Foundry.nearest(get_tree(), Visibility.player_team(get_tree()), maw)
		from.append(AlertMonitor.compass(maw - foundry.global_position) if foundry else "edge")
	NetSync.alert_team(get_tree(), "%s from the %s: %s.%s" % [title, " and the ".join(from),
		describe(_next_keys, _names), " They hunt your Harvesters!" if _next_hunts else ""], _next_maws[0], true)


## The one kind of unit of a special wave: any of those unlocked (`costs`).
static func special_kind(costs: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys: Array = costs.keys()
	keys.sort()
	return keys[rng.randi_range(0, keys.size() - 1)]


## What a wave holds, for the warning: "3 Skitters, 1 Stalker" (keys in the
## order they first appear; `names` maps a key to its display name, else the
## key is capitalized).
static func describe(keys: PackedStringArray, names: Dictionary) -> String:
	var order: Array[String] = []
	var counts := {}
	for key in keys:
		if not counts.has(key):
			order.append(key)
			counts[key] = 0
		counts[key] += 1
	var parts := PackedStringArray()
	for key in order:
		var unit_name: String = names.get(key, key.capitalize())
		parts.append("%d %s%s" % [counts[key], unit_name, "s" if counts[key] > 1 else ""])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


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
			_names[key] = stats.display_name if stats else key.capitalize()
		result[key] = _costs[key]
	return result


## A random Maw marker of the sector (the map centre if it has none). The
## flank Maw (FLANK_MAW) is left out unless `flank_open`, from the split waves.
func _pick_maw(flank_open: bool) -> Vector2:
	var scene_root := get_tree().current_scene
	var markers := scene_root.get_node_or_null("Markers") if scene_root else null
	var maws: Array[Vector2] = []
	if markers:
		for child in markers.get_children():
			var marker_name := String(child.name)
			if marker_name.begins_with(MAW_PREFIX) and (flank_open or marker_name != FLANK_MAW):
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
		if run.earn_credit(profile.upgrade_every, profile.sector_quota):
			NetSync.alert_team(get_tree(),
				"Upgrade ready: pick one (top of the screen, Alt+number).",
				Vector2.INF, false)
	wave_cleared.emit(number)
	NetSync.alert_team(get_tree(), "Wave %d wiped out." % number, Vector2.INF, false)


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


## Adopts the Brood the sector starts with (pits).
func _arm_existing_pits() -> void:
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		_adopt_brood(node)


## Every Brood unit of the sector: its wreck leaves only brood_salvage of its
## value, and a pit gets its spawner armed.
func _adopt_brood(node: Node) -> void:
	var unit := node as Unit
	if unit == null or unit.team != Brood.TEAM:
		return
	unit.salvage_factor = profile.brood_salvage
	_arm_pit(unit)


## Counts the Brood destroyed in the run.
func _on_unit_destroyed(unit: Node) -> void:
	var run := RunState.current
	if run and unit.get("team") == Brood.TEAM:
		run.kills += 1


## Whether this is an online co-op run (two players: bigger waves).
func _coop() -> bool:
	var session := NetSession.of(get_tree())
	return NetSession.is_online(get_tree()) and session.mode == NetSession.Mode.COOP
