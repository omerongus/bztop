@tool
class_name TerrainZone
extends Node2D
## A polygon of one TerrainType painted on the map. Open terrain only changes
## units inside it (see Terrain.at()); blocking terrain also builds a collider:
## on Layers.WORLD for solid terrain (blocks shots and sight), on
## Layers.WATER for terrain that only blocks movement. Put blocking zones
## under the Nav region so the navigation mesh routes around them. Zones draw
## in tree order: place them after the ground and before the units.

## Group of every TerrainZone (see Terrain.at()).
const GROUP := "terrain_zones"
## Spacing (px) of the placeholder pattern.
const PATTERN_SPACING := 36.0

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
## Pattern anchor points inside the polygon (local), computed once.
var _pattern_points: PackedVector2Array = []


func _ready() -> void:
	add_to_group(GROUP)
	_refresh()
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
	_pattern_points = []
	if polygon.size() >= 3:
		var x := _bounds.position.x + PATTERN_SPACING * 0.5
		var row := 0
		while x < _bounds.end.x:
			var y := _bounds.position.y + PATTERN_SPACING * (0.5 if row % 2 == 0 else 1.0)
			while y < _bounds.end.y:
				var p := Vector2(x, y)
				if Geometry2D.is_point_in_polygon(p, polygon):
					_pattern_points.append(p)
				y += PATTERN_SPACING
			x += PATTERN_SPACING
			row += 1
	queue_redraw()


func _build_collider() -> void:
	var body := StaticBody2D.new()
	body.name = "Collider"
	body.collision_layer = Layers.WORLD if type.passability == TerrainType.Passability.BLOCKS_ALL else Layers.WATER
	body.collision_mask = 0
	var shape := CollisionPolygon2D.new()
	shape.polygon = polygon
	body.add_child(shape)
	add_child(body)  # not owned: rebuilt at runtime, never saved


func _draw() -> void:
	if type == null or polygon.size() < 3:
		return
	draw_colored_polygon(polygon, type.color)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	draw_polyline(outline, type.color.lightened(0.25), 2.0)
	var mark := type.color.lightened(0.35)
	mark.a = minf(type.color.a + 0.3, 1.0)
	match type.pattern:
		TerrainType.Pattern.DOTS:
			for p in _pattern_points:
				draw_circle(p, 2.5, mark)
		TerrainType.Pattern.DASHES:
			for p in _pattern_points:
				draw_line(p - Vector2(7, 0), p + Vector2(7, 0), mark, 2.0)
		TerrainType.Pattern.PEAKS:
			for p in _pattern_points:
				draw_polyline(PackedVector2Array([p + Vector2(-10, 6), p + Vector2(0, -8), p + Vector2(10, 6)]), mark, 2.0)
		TerrainType.Pattern.WAVES:
			for p in _pattern_points:
				draw_arc(p + Vector2(-5, 0), 5.0, PI, TAU, 6, mark, 1.5)
				draw_arc(p + Vector2(5, 0), 5.0, 0.0, PI, 6, mark, 1.5)
		TerrainType.Pattern.CONTOURS:
			var center := _bounds.get_center()
			for t in [0.7, 0.4]:
				var ring := PackedVector2Array()
				for p in outline:
					ring.append(center + (p - center) * t)
				draw_polyline(ring, mark, 1.5)
