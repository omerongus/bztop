class_name ThreeDGround
## The 3D view's ground: the top-down tiles laid over the relief mesh (see
## ground_3d.gdshader).

const TILES := {&"plain": "tiles/ground.png", &"rock": "tiles/rock.png", &"swamp": "tiles/terrain_swamp.png",
	&"rubble": "tiles/terrain_rubble.png", &"lake": "tiles/terrain_lake.png"}


static func material(field: Heightfield) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://view/three_d/ground_3d.gdshader")
	for key: StringName in TILES:
		var tile := SpriteCatalog.texture(TILES[key])
		if tile:
			result.set_shader_parameter(key, tile)
			result.set_shader_parameter(&"tile_size", tile.get_width() * SpriteCatalog.ART_PIXEL)
	result.set_shader_parameter(&"metre", FirstPersonView.SCALE)
	if not field.is_flat():
		result.set_shader_parameter(&"cliffs", ImageTexture.create_from_image(Relief.cliff_image(field)))
		result.set_shader_parameter(&"grid_origin", field.origin)
		result.set_shader_parameter(&"grid_size", Vector2(field.size))
		result.set_shader_parameter(&"cell", Heightfield.CELL)
		result.set_shader_parameter(&"climb_slope", Heightfield.CLIMB_SLOPE)
		result.set_shader_parameter(&"cliff_slope", Heightfield.CLIFF_SLOPE)
		result.set_shader_parameter(&"hills", true)
	return result


## Vertex colour of the relief mesh at `point`: which zone tile shows there
## (red swamp, green rubble, blue lake).
static func zone_weights(zones: Array, point: Vector2) -> Color:
	var best: TerrainType = null
	for node in zones:
		var zone := node as TerrainZone
		if zone and zone.type and (best == null or zone.type.priority > best.priority) and zone.contains(point):
			best = zone.type
	var name := best.resource_path.get_file().get_basename() if best else ""
	return Color(float(name == "swamp"), float(name == "rubble"), float(name == "lake"), 1.0)
