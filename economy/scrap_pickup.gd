class_name ScrapPickup
extends Area2D
## A piece of scrap on the ground. Any unit with a CargoComponent that drives
## over it collects it (if it has room). Harvesters "claim" pieces so two of
## them don't race for the same one.

## Group of every scrap piece on the map (used by Harvesters to find work).
const GROUP := "scrap"
## Radius of the pickup area in px.
const PICKUP_RADIUS := 14.0

## Scrap credited when collected.
@export var value := 5

## Harvester currently heading for this piece (may be freed; check validity).
var claimed_by: Node
## Set once collected, so two units touching it in the same frame can't both take it.
var _collected := false
## Bodies on the piece whose cargo had no room for it: they get it as soon as
## there is (e.g. a Harvester that unloads right here, next to its Foundry).
var _waiting: Array[Node2D] = []


## Spawns a piece at `pos`. Deferred-safe: call it from physics callbacks too.
## Scrap lying on the map, all pieces together.
static func total_on_map(tree: SceneTree) -> int:
	var total := 0
	for node in tree.get_nodes_in_group(GROUP):
		total += (node as ScrapPickup).value
	return total


static func spawn(tree: SceneTree, pos: Vector2, p_value: int) -> void:
	var layer := SpawnLayers.projectiles(tree)
	if layer == null:
		return
	var piece := ScrapPickup.new()
	piece.value = p_value
	piece.position = Terrain.open_spot(tree, pos)  # never inside a cliff or lake
	layer.add_child.call_deferred(piece)


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Layers.SCRAP
	collision_mask = Layers.UNITS
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = PICKUP_RADIUS
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_physics_process(false)  # only while somebody waits on it
	WorldView.attach(self, WorldView.KIND_SCRAP)


## True when nobody else is heading for this piece.
func is_available_for(harvester: Node) -> bool:
	return not _collected and (claimed_by == null or claimed_by == harvester or not is_instance_valid(claimed_by))


func _on_body_entered(body: Node2D) -> void:
	if NetSession.is_guest(get_tree()):
		return  # a copy: the host collects it
	if not _collected and not _collect(body) and CargoComponent.of(body):
		_waiting.append(body)
		set_physics_process(true)


func _on_body_exited(body: Node2D) -> void:
	_waiting.erase(body)
	set_physics_process(not _waiting.is_empty())


func _physics_process(_delta: float) -> void:
	for body in _waiting:
		if is_instance_valid(body) and _collect(body):
			set_physics_process(false)
			return


## Puts the piece in the cargo of `body`. Returns false when it does not fit.
func _collect(body: Node2D) -> bool:
	var cargo := CargoComponent.of(body)
	var team = body.get("team")
	if _collected or cargo == null or team == null or not cargo.try_collect(value, team):
		return false
	_collected = true
	queue_free()
	return true
