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
## Seconds between two "fed" radio lines, so feeding doesn't spam the feed.
const FED_LINE_COOLDOWN := 30.0
## Most scrap a pit stores.
const FOOD_MAX := 180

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
## Scrap fed by Gorgers per Skitter born (each delivery makes at least one).
@export var scrap_per_skitter := 60
## Most fed Skitters of this pit alive at once (on top of its waves); more food waits in the pit.
@export var fed_cap := 6
## Seconds a fed Skitter gestates in the pit before it crawls out.
@export var gestation := 4.0

## Units this spawner made that may still be alive.
var spawned: Array[Unit] = []
## Scrap fed and not yet turned into Skitters.
var food := 0
## Fed Skitters that may still be alive (apart from spawned, so they never block the waves).
var fed: Array[Unit] = []
## Seconds until the next wave.
var countdown := 0.0
## Index of the next key in `units`.
var _next := 0
## True while a gestation timer is running.
var _gestating := false
## Time (msec, Time.get_ticks_msec()) of the last "fed" radio line.
static var _last_fed_line := -1000000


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
	var drop := get_parent().get_node_or_null("DropOff") as DropOff
	if drop != null:
		drop.accepted.connect(_on_fed)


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
	_prune()
	var target := _target()
	for i in wave_count(spawned.size(), cap, wave_size):
		var key := units[_next % units.size()]
		_next += 1
		var unit := _spawn_one(key, target)
		if unit != null:
			made.append(unit)
	return made


## A Gorger unloaded `amount` scrap here: it is stored as food, and the pit gestates Skitters from it.
func _on_fed(amount: int, _cargo: CargoComponent) -> void:
	var building := get_parent() as Unit
	if building == null or building.health.is_dead or NetSession.is_guest(get_tree()):
		return
	food = mini(food + amount, FOOD_MAX)
	if Time.get_ticks_msec() - _last_fed_line >= FED_LINE_COOLDOWN * 1000:
		_last_fed_line = Time.get_ticks_msec()
		EventBus.alert_raised.emit("MIREK: A Gorger fed a pit. It's on your tacmap: kill them before they unload.", building.global_position, true)
	if not _gestating:
		_gestating = true
		get_tree().create_timer(gestation, false).timeout.connect(_birth)


## The gestation is over: turn stored food into Skitters, up to fed_cap alive.
func _birth() -> void:
	_gestating = false
	var building := get_parent() as Unit
	if building == null or building.health.is_dead:
		return
	fed.assign(fed.filter(func(u) -> bool: return is_instance_valid(u) and not (u as Unit).health.is_dead))
	var count := mini(food / maxi(scrap_per_skitter, 1), fed_cap - fed.size())
	if count <= 0:
		return
	food -= count * scrap_per_skitter
	for i in count:
		var unit := _spawn_one("skitter", _target())
		if unit != null:
			spawned.erase(unit)
			fed.append(unit)


## Spawns `count` units of `key` now, ignoring the cap, and sends them; returns them.
func hatch(key: String, count: int) -> Array[Unit]:
	var made: Array[Unit] = []
	if not (get_parent() is Unit):
		return made
	_prune()
	for i in count:
		var unit := _spawn_one(key, _target())
		if unit != null:
			made.append(unit)
	return made


## Drops the units this spawner made that are gone or dead.
func _prune() -> void:
	spawned.assign(spawned.filter(func(u) -> bool: return is_instance_valid(u) and not (u as Unit).health.is_dead))


## The target of a new unit: the target marker, else the player's Foundry.
func _target() -> Vector2:
	var building := get_parent() as Unit
	var target := Brood.marker(get_tree(), target_marker)
	if not target.is_finite():
		target = Brood.default_target(get_tree(), building.global_position)
	return target


## Spawns one unit of `key` at the building's edge and sends it to `target`; returns it, or null if the spawn failed.
func _spawn_one(key: String, target: Vector2) -> Unit:
	var building := get_parent() as Unit
	if building == null:
		return null
	var angle := randf() * TAU
	var unit := Brood.spawn(get_tree(), key, building.global_position + Vector2.from_angle(angle) * (building.stats.radius + SPAWN_DISTANCE), building.team)
	if unit == null:
		return null
	spawned.append(unit)
	Brood.send(unit, target)
	return unit
