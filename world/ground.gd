@tool
class_name Ground
extends Node2D
## The ground plane of a map: the area units play on. The view draws it.

## Emitted when `area` changes (the view redraws).
signal changed

## Ground rectangle covered by the map.
@export var area := Rect2(-1500, -1000, 3000, 2000):
	set(value):
		area = value
		changed.emit()

## Seed of the height field's noise (generated sectors pass their own).
@export var noise_seed := 7


## Group of the map's Ground.
const GROUP := "ground"

var _heights: Heightfield


## Cliffs stop vehicles and pilots like water does (shots are stopped by the
## ground's height itself, see Projectile).
func _build_cliffs() -> void:
	var polygons := heights().cliff_polygons()
	if polygons.is_empty():
		return
	var body := StaticBody2D.new()
	body.name = "Cliffs"
	body.collision_layer = Layers.WATER
	body.collision_mask = 0
	add_child(body)  # not owned: rebuilt at runtime, never saved
	body.global_position = Vector2.ZERO
	var owner_id := body.create_shape_owner(body)
	for polygon in polygons:
		var shape := ConvexPolygonShape2D.new()
		shape.points = polygon
		body.shape_owner_add_shape(owner_id, shape)


## The map's altitude, built from its HeightFeatures when first asked (so ask
## after the scene is ready).
func heights() -> Heightfield:
	if _heights == null:
		var features := get_tree().get_nodes_in_group(HeightFeature.GROUP).filter(
			func(node): return owner == null or node.owner == owner)
		_heights = Heightfield.build(area, features, noise_seed)
	return _heights


func _ready() -> void:
	add_to_group(GROUP)
	if not Engine.is_editor_hint():
		_build_cliffs.call_deferred()
	WorldView.attach(self, WorldView.KIND_GROUND)
