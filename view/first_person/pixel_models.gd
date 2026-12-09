class_name PixelModels
## The first-person models, built from the same part lists as the top-down
## sprites (assets/gfx/models: OBJ per art name, layer and team; 1 unit =
## 10 px, Y up, facing +X). Lit parts are made to glow here, since the OBJ
## importer drops their emission.

const ROOT := "res://assets/gfx/models/"
## Material names that glow.
const GLOWING := ["tlight", "tcoil", "amber", "molten", "core", "ember", "heat", "white", "eye"]

## Brightness of the painted skins.
const SHADE := Color(0.6, 0.62, 0.7)
## Loaded meshes by path (null = no such model).
static var _cache := {}


static func mesh(art: String, layer: String, team: Team.Id) -> Mesh:
	var path := "%s%s_%s_%s.obj" % [ROOT, art, layer, "red" if team == Team.Id.RED else "blue"]
	if not _cache.has(path):
		_cache[path] = _prepare(load(path) as ArrayMesh) if ResourceLoader.exists(path) else null
	return _cache[path]


static func _prepare(source: ArrayMesh) -> ArrayMesh:
	if source == null:
		return null
	var result := source.duplicate() as ArrayMesh
	for i in result.get_surface_count():
		var material := result.surface_get_material(i) as StandardMaterial3D
		if material == null:
			continue
		material = material.duplicate() as StandardMaterial3D
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST  # the skin stays pixel art
		material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON  # light in steps, like the sprites
		material.albedo_color *= SHADE  # the night: no brighter than the sprites
		material.metallic_specular = 0.1
		material.roughness = 1.0
		if GLOWING.has(material.resource_name) or GLOWING.has(result.surface_get_name(i)):
			material.emission_enabled = true
			material.emission = material.albedo_color
			material.emission_energy_multiplier = 0.4
		result.surface_set_material(i, material)
	return result
