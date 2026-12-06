@tool
class_name TerrainZone
extends Node2D
## A polygon of one TerrainType painted on the map. Open terrain only changes
## units inside it (see Terrain.at()); blocking terrain also builds a collider:
## on Layers.WORLD for solid terrain (blocks shots and sight), on
## Layers.WATER for terrain that only blocks movement. Put blocking zones
## under the Nav region so the navigation mesh routes around them. The view
## draws the zone (TerrainType.color/pattern); zones draw in tree order, so
## place them after the ground and before the units.

## Emitted when the type or polygon changes (the view redraws).
signal changed

## Group of every TerrainZone (see Terrain.at()).
const GROUP := "terrain_zones"

## Kind of ground.
@export var type: TerrainType:
	set(value):
		type = value
		_refresh()
## Outline, relative to the node's position.
@export var polygon := PackedVector2Array():
	set(value):
		polygon = value
		_refresh()

## Bounding box of `polygon` (local), for quick rejection in contains().
var _bounds := Rect2()


func _ready() -> void:
	add_to_group(GROUP)
	_refresh()
	WorldView.attach(self, WorldView.KIND_TERRAIN_ZONE)
	if not Engine.is_editor_hint() and type and type.blocks_movement():
		_build_collider()


## Whether the global `point` is inside this zone.
func contains(point: Vector2) -> bool:
	var origin := global_position if is_inside_tree() else position
	var local := point - origin
	return _bounds.has_point(local) and Geometry2D.is_point_in_polygon(local, polygon)


func _refresh() -> void:
	_bounds = Rect2()
	if polygon.size() > 0:
		_bounds = Rect2(polygon[0], Vector2.ZERO)
		for p in polygon:
			_bounds = _bounds.expand(p)
	changed.emit()


## Bounding box of the polygon, relative to the node.
func local_bounds() -> Rect2:
	return _bounds


func _build_collider() -> void:
	var body := StaticBody2D.new()
	body.name = "Collider"
	body.collision_layer = Layers.WORLD if type.passability == TerrainType.Passability.BLOCKS_ALL else Layers.WATER
	body.collision_mask = 0
	var shape := CollisionPolygon2D.new()
	shape.polygon = polygon
	body.add_child(shape)
	add_child(body)  # not owned: rebuilt at runtime, never saved
