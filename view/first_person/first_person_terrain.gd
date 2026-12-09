class_name FirstPersonTerrain
## The 3D ground of a map with relief: a grid mesh from its Heightfield, the
## open terrain zones painted into its vertex colours (alpha = how much).

## How far (px) the mesh reaches past the map, behind the boundary walls.
const SKIRT := 240.0


## `paint(zones, point) -> Color` gives the vertex colours (default: zone tints).
static func mesh(field: Heightfield, zones: Array, paint := Callable()) -> ArrayMesh:
	var area := field.area.grow(SKIRT)
	var count := Vector2i(ceili(area.size.x / Heightfield.CELL) + 1, ceili(area.size.y / Heightfield.CELL) + 1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in count.y:
		for x in count.x:
			var p := area.position + Vector2(x, y) * Heightfield.CELL
			var rise := field.gradient_at(p)
			vertices.append(Vector3(p.x, field.height_at(p), p.y) * FirstPersonView.SCALE)
			normals.append(Vector3(-rise.x, 1.0, -rise.y).normalized())
			colors.append(paint.call(zones, p) if paint.is_valid() else _color(zones, p))
	for y in count.y - 1:
		for x in count.x - 1:
			var i := y * count.x + x
			indices.append_array([i, i + 1, i + count.x, i + 1, i + count.x + 1, i + count.x])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


static func _color(zones: Array, point: Vector2) -> Color:
	var best: TerrainType = null
	for node in zones:
		var zone := node as TerrainZone
		if zone and zone.type and (best == null or zone.type.priority > best.priority) and zone.contains(point):
			best = zone.type
	if best == null:
		return Color(0, 0, 0, 0)
	var color := best.color.darkened(0.35)
	color.a = 0.85
	return color
