class_name Relief
## The material that shades ground art by the map's height field (see
## relief.gdshader), one per field.

## Cell (px) of a zone's edge mask.
const MASK_CELL := 14.0

static var _field: Heightfield
static var _material: ShaderMaterial


## The relief material for `tree`'s map, or null when the map is flat.
static func material(tree: SceneTree) -> ShaderMaterial:
	var field := Terrain.heights(tree)
	if field == null or field.is_flat():
		return null
	if field != _field:
		_field = field
		_material = ShaderMaterial.new()
		_material.shader = preload("res://view/top_down/shaders/relief.gdshader")
		_material.set_shader_parameter(&"heights", ImageTexture.create_from_image(field.image()))
		_material.set_shader_parameter(&"grid_origin", field.origin)
		_material.set_shader_parameter(&"grid_size", Vector2(field.size))
		_material.set_shader_parameter(&"cell", Heightfield.CELL)
		_material.set_shader_parameter(&"climb_slope", Heightfield.CLIMB_SLOPE)
		_material.set_shader_parameter(&"cliff_slope", Heightfield.CLIFF_SLOPE)
		_material.set_shader_parameter(&"cliffs", ImageTexture.create_from_image(cliff_image(field)))
		var rock := SpriteCatalog.texture("tiles/rock.png")
		if rock:
			_material.set_shader_parameter(&"rock", rock)
			_material.set_shader_parameter(&"rock_size", rock.get_width() * SpriteCatalog.ART_PIXEL)
	return _material


## One pixel per grid point, white where the ground is a wall.
static func cliff_image(field: Heightfield) -> Image:
	var picture := Image.create(field.size.x, field.size.y, false, Image.FORMAT_L8)
	for y in field.size.y:
		for x in field.size.x:
			picture.set_pixel(x, y, Color.WHITE if field.blocked[y * field.size.x + x] == 1 else Color.BLACK)
	return picture


## `base` with a soft-edge mask of `zone`'s polygon, or null if it has none.
## The mask is coarse; the shader frays it, so the edge blends over a few px
## either side of the true outline (which gameplay keeps using).
static func zone_material(base: ShaderMaterial, zone: TerrainZone) -> ShaderMaterial:
	var area := zone.local_bounds().grow(MASK_CELL * 2.0)
	var size := Vector2i((area.size / MASK_CELL).ceil())
	var picture := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	for y in size.y:
		for x in size.x:
			var point := area.position + (Vector2(x, y) + Vector2.ONE * 0.5) * MASK_CELL
			if Geometry2D.is_point_in_polygon(point, zone.polygon):
				picture.set_pixel(x, y, Color.WHITE)
	var material := base.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"masked", true)
	material.set_shader_parameter(&"zone_mask", ImageTexture.create_from_image(picture))
	material.set_shader_parameter(&"mask_origin", zone.global_position + area.position)
	material.set_shader_parameter(&"mask_extent", Vector2(size) * MASK_CELL)
	return material
