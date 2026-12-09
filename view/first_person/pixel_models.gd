class_name PixelModels
## The first-person models, built from the same part lists as the top-down
## sprites (assets/gfx/models: OBJ per art name, layer and team; 1 unit =
## 10 px, Y up, facing +X). Lit parts are made to glow here, since the OBJ
## importer drops their emission.

const ROOT := "res://assets/gfx/models/"
## Material names that glow.
const GLOWING := ["tlight", "tcoil", "amber", "molten", "core", "ember", "heat", "white", "eye"]

## Loaded meshes by path and team paint (null = no such model).
static var _cache := {}


## The model painted in `team`'s colours (see TeamPalette): the file is the
## blue one and its team-coloured surfaces are recoloured.
static func mesh(art: String, layer: String, team: Team.Id) -> Mesh:
	var path := "%s%s_%s_blue.obj" % [ROOT, art, layer]
	var paint: Color = Team.paint_colors.get(team, TeamPalette.preset_color("blue"))
	var key := "%s/%d" % [path, paint.to_rgba32()]
	if not _cache.has(key):
		_cache[key] = _prepare(load(path) as ArrayMesh, TeamPalette.paint(paint)) if ResourceLoader.exists(path) else null
	return _cache[key]


static func _prepare(source: ArrayMesh, paint: Dictionary) -> ArrayMesh:
	if source == null:
		return null
	var result := source.duplicate() as ArrayMesh
	for i in result.get_surface_count():
		var material := result.surface_get_material(i) as StandardMaterial3D
		if material == null:
			continue
		material = material.duplicate() as StandardMaterial3D
		material.metallic_specular = 0.1
		material.roughness = 1.0
		var surface := String(material.resource_name if material.resource_name != "" else result.surface_get_name(i))
		if surface == "team":
			material.albedo_color = paint.ramp[2]
		elif surface == "tlight" or surface == "tcoil":
			material.albedo_color = paint.bright
		if GLOWING.has(material.resource_name) or GLOWING.has(result.surface_get_name(i)):
			material.emission_enabled = true
			material.emission = material.albedo_color
			material.emission_energy_multiplier = 0.7
		result.surface_set_material(i, material)
	return result
