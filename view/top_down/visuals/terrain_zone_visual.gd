@tool
class_name TerrainZoneVisual
extends Node2D
## Top-down TerrainZone: filled polygon with the type's tile (SpriteCatalog.terrain_texture), outline, or else the type's pattern
## (TerrainType.color / pattern). Zones draw in tree order: place them after
## the ground and before the units.

## Spacing (px) of the placeholder pattern.
const PATTERN_SPACING := 36.0

## Pattern anchor points inside the polygon (local), rebuilt on change.
var _pattern_points: PackedVector2Array = []


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # the terrain tile repeats across the zone
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var zone := get_parent() as TerrainZone
	if zone:
		zone.changed.connect(_rebuild)
	_rebuild()
	_shade.call_deferred()  # once the height field can be built


func _shade() -> void:
	if not Engine.is_editor_hint() and is_inside_tree():
		var zone := get_parent() as TerrainZone
		var relief := Relief.material(get_tree())
		if relief and zone and zone.type and zone.polygon.size() >= 3:
			material = Relief.zone_material(relief, zone)
			queue_redraw()


func _rebuild() -> void:
	_pattern_points = []
	var zone := get_parent() as TerrainZone
	if zone and zone.polygon.size() >= 3:
		var bounds := zone.local_bounds()
		var x := bounds.position.x + PATTERN_SPACING * 0.5
		var row := 0
		while x < bounds.end.x:
			var y := bounds.position.y + PATTERN_SPACING * (0.5 if row % 2 == 0 else 1.0)
			while y < bounds.end.y:
				var p := Vector2(x, y)
				if Geometry2D.is_point_in_polygon(p, zone.polygon):
					_pattern_points.append(p)
				y += PATTERN_SPACING
			x += PATTERN_SPACING
			row += 1
	queue_redraw()


func _draw() -> void:
	var zone := get_parent() as TerrainZone
	if zone == null or zone.type == null or zone.polygon.size() < 3:
		return
	var type := zone.type
	var polygon := zone.polygon
	if material and SpriteCatalog.terrain_texture(type):
		# Hilly ground: the tile over the whole box, the shader cuts the soft outline.
		SpriteCatalog.draw_tiled(self, SpriteCatalog.terrain_texture(type), zone.local_bounds().grow(Relief.MASK_CELL * 2.0))
		return
	draw_colored_polygon(polygon, type.color)
	var tile := SpriteCatalog.terrain_texture(type)
	if tile:
		var uvs := PackedVector2Array()
		for p in polygon:
			uvs.append(p / (tile.get_size() * SpriteCatalog.ART_PIXEL))
		draw_colored_polygon(polygon, Color.WHITE, uvs, tile)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	draw_polyline(outline, type.color.lightened(0.25), 2.0)
	if tile:
		return  # the tile replaces the placeholder pattern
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
			var center := zone.local_bounds().get_center()
			for t in [0.7, 0.4]:
				var ring := PackedVector2Array()
				for p in outline:
					ring.append(center + (p - center) * t)
				draw_polyline(ring, mark, 1.5)
