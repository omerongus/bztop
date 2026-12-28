extends Node
## Fights armies against each other on open flat ground, AI against AI, with
## the game's own scenes, weapons and AI. Started by balance.py, never by hand.
##
## The user arguments are this file and a JSON file:
##   {"set": {"brute.max_health": 300}, "dump": false, "keys": ["scout"],
##    "fights": [{"id": 0, "a": {"brute": 4}, "b": {"scout": 9}, "seed": 1,
##                "swap": false, "record": false}], "claims": "/a/folder"}
## Several processes get the same fights; each takes the next free one by
## making its folder in "claims".
## Prints one line "UNITS {json}" if dump, and one "FIGHT {json}" per fight.

## Half the distance between the armies when they start, px.
const HALF_GAP := 420.0
## Distance between neighbours in a line, and between lines, px.
const SPACING := 60.0
const PER_LINE := 10
## Random shift of each starting position, px.
const JITTER := 10.0
## A fight nobody wins ends after this many game seconds.
const TIME_LIMIT := 60.0
const TICKS := 60
## Ticks between two moments of a recorded fight.
const RECORD_EVERY := 6
## Ticks the arena rests between fights, so nothing in flight is left.
const REST := 30
## Open ground the units can drive on, px around the middle.
const GROUND := Rect2(-1500, -1000, 3000, 2000)
const SIDES: Array[Team.Id] = [Team.Id.BLUE, Team.Id.RED]
## The parts of a match a fight needs. The rest is removed: sounds and
## effects also use random numbers, at a pace that depends on the real clock,
## and the same seed would then not give the same fight.
const NEEDED_PARTS := ["Economy", "MatchController", "Selection",
		"Visibility", "Units", "Projectiles"]
## Folders with tunable values. A key is a file name in one of them.
const TUNABLE := ["res://data/units/%s.tres", "res://weapons/data/%s.tres",
		"res://data/ai/%s.tres"]

var _arena: Node2D
## The resources _tune() changed. Godot forgets a resource nobody holds and
## would load it from disk again, unchanged.
var _tuned: Array[Resource] = []
## Damage dealt by each unit type, per side (0 = a, 1 = b).
var _dealt: Array[Dictionary] = [{}, {}]
var _first_hit := -1.0
var _tick := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := OS.get_cmdline_user_args()[1]
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for change: String in plan.set:
		if not _tune(change, plan.set[change]):
			print("BAD There is no number \"%s\" to change" % change)
			get_tree().quit(1)
			return
	if plan.dump:
		print("UNITS ", JSON.stringify(_describe(plan.keys)))
	if not plan.fights.is_empty():
		await _build_arena()
		for fight: Dictionary in plan.fights:
			var claim := "%s/%d" % [plan.claims, fight.id]
			if DirAccess.make_dir_absolute(claim) == OK:
				print("FIGHT ", JSON.stringify(await _fight(fight)))
	get_tree().quit()


## A tunable resource by key ("brute", "scythes", "brood_melee"), or null.
func _resource(key: String) -> Resource:
	for folder: String in TUNABLE:
		if ResourceLoader.exists(folder % key):
			return load(folder % key)
	return null


## Changes "key.property" in memory. Resources are shared, so every unit
## made afterwards has it. False when there is no such number.
func _tune(change: String, value: float) -> bool:
	var parts := change.split(".")
	var resource := _resource(parts[0]) if parts.size() == 2 else null
	if resource == null:
		return false
	var old: Variant = resource.get(parts[1])
	if old is bool:
		resource.set(parts[1], value != 0.0)
	elif old is int:
		resource.set(parts[1], roundi(value))
	elif old is float:
		resource.set(parts[1], value)
	else:
		return false
	_tuned.append(resource)
	return true


## The scene and AI profile a unit is built with in the game.
func _recipe(key: String) -> Array:
	if Brood.SCENES.has(key):
		return [Brood.scene(key), Brood.profile(key)]
	var item := load("res://data/buildables/%s.tres" % key) as BuildableData
	return [item.scene, item.ai_profile]


func _spawn(key: String, team: Team.Id, at: Vector2) -> Unit:
	var recipe := _recipe(key)
	return UnitFactory.spawn(recipe[0], team, at, SpawnLayers.units(get_tree()),
			UnitFactory.ControllerKind.AI, recipe[1])


## Every number of `keys` and their weapons, for balance.py.
func _describe(keys: Array) -> Dictionary:
	var result := {}
	for key: String in keys:
		var unit := _recipe(key)[0].instantiate() as Unit
		var weapons := []
		for mount in ["PrimaryWeapon", "SecondaryWeapon"]:
			var weapon := unit.get_node_or_null("Turret/" + mount) as WeaponComponent
			if weapon and weapon.data:
				weapons.append(_numbers(weapon.data))
		result[key] = _numbers(unit.stats)
		result[key].weapons = weapons
		result[key].profile = _recipe(key)[1].resource_path.get_file().get_basename()
		unit.free()
	return result


func _numbers(resource: Resource) -> Dictionary:
	var result := {"key": resource.resource_path.get_file().get_basename()}
	for property in resource.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE \
				and property.type in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_STRING]:
			result[property.name] = resource.get(property.name)
	return result


func _build_arena() -> void:
	GameSpeed.set_value(GameSpeed.STRATEGY, 1.0)
	_arena = Node2D.new()
	get_tree().root.add_child(_arena)
	get_tree().current_scene = _arena
	_arena.add_child(_open_ground())
	var systems: Node = load("res://world/match_systems.tscn").instantiate()
	_arena.add_child(systems)
	for part in systems.get_children():
		if not String(part.name) in NEEDED_PARTS:
			part.free()
	# Without a mesh every move order would end in the middle of the map.
	var map := _arena.get_world_2d().navigation_map
	while NavigationServer2D.map_get_closest_point(map, GROUND.end).is_zero_approx():
		await get_tree().physics_frame


## A navigation mesh of one rectangle.
func _open_ground() -> NavigationRegion2D:
	var mesh := NavigationPolygon.new()
	mesh.vertices = PackedVector2Array([GROUND.position,
			Vector2(GROUND.end.x, GROUND.position.y), GROUND.end,
			Vector2(GROUND.position.x, GROUND.end.y)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion2D.new()
	region.navigation_polygon = mesh
	return region


## Lines `army` ({key: count}) up on its side, facing the enemy.
func _line_up(army: Dictionary, side: int, left: bool) -> Array[Unit]:
	var keys := []
	for key: String in army:
		for i in int(army[key]):
			keys.append(key)
	keys.shuffle()
	var units: Array[Unit] = []
	var facing := 1.0 if left else -1.0
	for i in keys.size():
		var line := i / PER_LINE
		var in_line := mini(PER_LINE, keys.size() - line * PER_LINE)
		var at := Vector2(-facing * (HALF_GAP + line * SPACING),
				(i % PER_LINE - (in_line - 1) * 0.5) * SPACING)
		at += Vector2(randf_range(-JITTER, JITTER), randf_range(-JITTER, JITTER))
		var unit := _spawn(keys[i], SIDES[side], at)
		unit.hull.rotation = 0.0 if left else PI
		unit.turret.rotation = unit.hull.rotation
		unit.health.damaged.connect(_on_damaged.bind(1 - side))
		units.append(unit)
	return units


func _on_damaged(amount: float, source: Node, by_side: int) -> void:
	if _first_hit < 0.0:
		_first_hit = float(_tick) / TICKS
	var shooter := source as Unit
	if shooter and shooter.team == SIDES[by_side]:  # not friendly fire
		var key := shooter.stats.resource_path.get_file().get_basename()
		_dealt[by_side][key] = _dealt[by_side].get(key, 0.0) + amount


func _alive(unit: Variant) -> bool:
	return is_instance_valid(unit) and not unit.is_queued_for_deletion() \
			and not unit.health.is_dead


## Scrap value of what is left of an army; a damaged unit counts in part.
func _value(units: Array[Unit]) -> float:
	var total := 0.0
	for unit in units:
		if _alive(unit):
			total += unit.stats.scrap_value * unit.health.ratio()
	return total


func _survivors(units: Array[Unit]) -> int:
	return units.filter(_alive).size()


func _fight(fight: Dictionary) -> Dictionary:
	seed(int(fight.seed))
	_dealt = [{}, {}]
	_first_hit = -1.0
	_tick = 0
	var a := _line_up(fight.a, 0, not fight.swap)
	var b := _line_up(fight.b, 1, fight.swap)
	var start := [_value(a), _value(b)]
	var recorded := a + b
	var roster := recorded.map(func(unit: Unit) -> Array:
		return [int(unit.team == SIDES[1]), unit.stats.display_name, unit.stats.radius])
	var frames := []
	await get_tree().physics_frame
	var goal := Vector2(HALF_GAP if not fight.swap else -HALF_GAP, 0.0)
	for unit in a:
		Brood.send(unit, goal)
	for unit in b:
		Brood.send(unit, -goal)
	while _tick < TIME_LIMIT * TICKS and _value(a) > 0.0 and _value(b) > 0.0:
		if fight.record and _tick % RECORD_EVERY == 0:
			frames.append(_moment(recorded))
		await get_tree().physics_frame
		_tick += 1
	if fight.record:
		frames.append(_moment(recorded))
	var result := {
		"id": fight.id, "seconds": float(_tick) / TICKS, "first_hit": _first_hit,
		"left_a": _value(a) / start[0], "left_b": _value(b) / start[1],
		"alive_a": _survivors(a), "alive_b": _survivors(b),
		"dealt_a": _dealt[0], "dealt_b": _dealt[1],
	}
	if fight.record:
		result.merge({"roster": roster, "frames": frames, "fps": TICKS / RECORD_EVERY})
	await _clear(recorded)
	return result


## One moment of a recorded fight: {"u": [[x, y, hull, turret, health] or 0
## for a dead unit], "p": [[x, y] of every shot]}. Angles in radians.
func _moment(units: Array) -> Dictionary:
	var shots := []
	for node in SpawnLayers.projectiles(get_tree()).get_children():
		if node is Projectile:
			shots.append([roundi(node.global_position.x), roundi(node.global_position.y)])
	return {"p": shots, "u": units.map(func(unit: Variant) -> Variant:
		if not _alive(unit):
			return 0
		return [roundi(unit.global_position.x), roundi(unit.global_position.y),
			snappedf(unit.hull.rotation, 0.01), snappedf(unit.turret.rotation, 0.01),
			snappedf(unit.health.ratio(), 0.01)])}


func _clear(units: Array) -> void:
	for unit: Variant in units:
		if is_instance_valid(unit):
			unit.queue_free()
	for layer in [SpawnLayers.projectiles(get_tree()), SpawnLayers.units(get_tree())]:
		for node: Node in layer.get_children():
			node.queue_free()
	for i in REST:
		await get_tree().physics_frame
