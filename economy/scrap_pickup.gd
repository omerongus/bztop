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


## Spawns a piece at `pos`. Deferred-safe: call it from physics callbacks too.
static func spawn(tree: SceneTree, pos: Vector2, p_value: int) -> void:
	var layer := SpawnLayers.projectiles(tree)
	if layer == null:
		return
	var piece := ScrapPickup.new()
	piece.value = p_value
	piece.position = pos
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
	rotation = randf() * TAU


## True when nobody else is heading for this piece.
func is_available_for(harvester: Node) -> bool:
	return not _collected and (claimed_by == null or claimed_by == harvester or not is_instance_valid(claimed_by))


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	var cargo := CargoComponent.of(body)
	var team = body.get("team")
	if cargo and team != null and cargo.try_collect(value, team):
		_collected = true
		queue_free()


func _draw() -> void:
	var c := Color(0.75, 0.7, 0.55)
	draw_colored_polygon(PackedVector2Array([Vector2(-7, -4), Vector2(2, -8), Vector2(8, 0), Vector2(1, 7), Vector2(-6, 4)]), c.darkened(0.3))
	draw_polyline(PackedVector2Array([Vector2(-7, -4), Vector2(2, -8), Vector2(8, 0), Vector2(1, 7), Vector2(-6, 4), Vector2(-7, -4)]), c, 1.5)
