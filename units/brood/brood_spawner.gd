class_name BroodSpawner
extends Node
## Child of a Brood building (Spawning Pit, Hive Core): while active and the
## building lives, spawns a wave every `interval` seconds and sends it to the
## target marker (else the player's Foundry), keeping at most `cap` of its
## units alive. A campaign step can wake sleeping spawners (TutorialActions).

## Group of every spawner (see all_in()).
const GROUP := "brood_spawners"
## Distance (px) beyond the building's radius where units appear.
const SPAWN_DISTANCE := 55.0

## Unit keys (Brood.SCENES) spawned in turn, round robin.
@export var units: PackedStringArray = PackedStringArray(["skitter", "stalker"])
## Units per wave.
@export var wave_size := 2
## Seconds between waves.
@export var interval := 45.0
## Seconds before the first wave once active.
@export var first_delay := 15.0
## Most units of this spawner alive at once.
@export var cap := 8
## Marker (under the map's "Markers") the waves attack; "" = the player's Foundry.
@export var target_marker := ""
## Spawning now. Off = asleep until wake().
@export var active := true

## Units this spawner made that may still be alive.
var spawned: Array[Unit] = []
## Seconds until the next wave.
var countdown := 0.0
## Index of the next key in `units`.
var _next := 0


## Every spawner in `tree`.
static func all_in(tree: SceneTree) -> Array[BroodSpawner]:
	var result: Array[BroodSpawner] = []
	for node in tree.get_nodes_in_group(GROUP):
		result.append(node as BroodSpawner)
	return result


## How many units the next wave has: `wave_size`, limited so that no more
## than `cap` are alive.
static func wave_count(alive: int, p_cap: int, p_wave_size: int) -> int:
	return clampi(p_cap - alive, 0, p_wave_size)


func _ready() -> void:
	add_to_group(GROUP)
	countdown = first_delay


## Starts spawning (first wave after `first_delay`).
func wake() -> void:
	if not active:
		active = true
		countdown = first_delay


func _physics_process(delta: float) -> void:
	var building := get_parent() as Unit
	if not active or building == null or building.health.is_dead or NetSession.is_guest(get_tree()):
		return
	countdown -= delta
	if countdown > 0.0:
		return
	countdown = interval
	spawn_wave()


## Spawns one wave now and sends it; returns the new units.
func spawn_wave() -> Array[Unit]:
	var building := get_parent() as Unit
	var made: Array[Unit] = []
	if building == null or units.is_empty():
		return made
	spawned.assign(spawned.filter(func(u: Unit) -> bool: return is_instance_valid(u) and not u.health.is_dead))
	var tree := get_tree()
	var target := Brood.marker(tree, target_marker)
	if not target.is_finite():
		target = Brood.default_target(tree, building.global_position)
	for i in wave_count(spawned.size(), cap, wave_size):
		var key := units[_next % units.size()]
		_next += 1
		var angle := randf() * TAU
		var unit := Brood.spawn(tree, key, building.global_position + Vector2.from_angle(angle) * (building.stats.radius + SPAWN_DISTANCE), building.team)
		if unit == null:
			continue
		spawned.append(unit)
		made.append(unit)
		Brood.send(unit, target)
	return made
