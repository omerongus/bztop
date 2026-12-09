@tool
class_name SpriteCatalog
## The top-down pixel art in assets/gfx (generated: tools/export_graphics.py):
## sheets with one frame per heading for units, buildings and shots, plus
## effects and ground tiles. A sheet is never rotated by the engine: the light
## is drawn into each frame, so draw_frame() picks the frame for an angle.
## Units are looked up by the file name of their UnitStats
## (data/units/<name>.tres), mapped to the art's name by ART_NAMES.

const ROOT := "res://assets/gfx/"
## Game px per art pixel (640x360 art on the 1152x648 layout).
const ART_PIXEL := 1.8
## Unit types whose art has another name than their stats file.
const ART_NAMES := {"light_tank": "light", "heavy_tank": "heavy", "rocket_tank": "rocket", "assault_tank": "assault"}
## Health ratios at and under which the hurt and critical sheets are shown.
const HURT := 0.6
const CRITICAL := 0.3
## Scrap piece variants.
const SCRAP_PIECES := 3

## Loaded resources by path (null = no such file).
static var _cache := {}
## Sheets already put together (see sheet()). Callers must not change them.
static var _sheets := {}


## The resource at ROOT + `path`, or null if there is none (cached).
static func resource(path: String) -> Resource:
	if not _cache.has(path):
		var full := ROOT + path
		_cache[path] = load(full) if ResourceLoader.exists(full) else null
	return _cache[path]


static func texture(path: String) -> Texture2D:
	return resource(path) as Texture2D


static func data(path: String) -> Dictionary:
	var json := resource(path) as JSON
	return json.data if json else {}


## Sprite name of a unit or building: its UnitStats file name ("light_tank").
static func key_of(unit: Unit) -> String:
	return unit.stats.resource_path.get_file().get_basename() if unit and unit.stats else ""


## The art's name for the unit type `key` ("light_tank" -> "light").
static func art_name(key: String) -> String:
	return ART_NAMES.get(key, key)


## 0 fine, 1 hurt, 2 critical, from a health ratio.
static func damage_level(ratio: float) -> int:
	return 2 if ratio <= CRITICAL else 1 if ratio <= HURT else 0


## The sheet of `art` ("heavy"), `layer` ("hull" or "top") in `team`'s colours
## (props such as shots have no teams) at `damage` (damage_level): {texture,
## glow, frame, columns, headings, and the layer's positions}, or {}.
static func sheet(art: String, layer: String, team := Team.Id.BLUE, damage := 0) -> Dictionary:
	var id := "%s/%s/%d/%d" % [art, layer, team, damage]
	if not _sheets.has(id):
		_sheets[id] = _make_sheet(art, layer, team, damage)
	return _sheets[id]


static func _make_sheet(art: String, layer: String, team: Team.Id, damage: int) -> Dictionary:
	var info: Dictionary = data("sprites/%s.json" % art).get("layers", {}).get(layer, {})
	if info.is_empty():
		return {}
	var stem := "sprites/%s_%s" % [art, layer]
	var painted := false
	if not ResourceLoader.exists(ROOT + stem + ".png"):
		painted = ResourceLoader.exists(ROOT + stem + "_template.png")
		stem += "_template" if painted else "_red" if team == Team.Id.RED else "_blue"
		if damage > 0:
			stem += "_hurt" if damage == 1 else "_critical"
	var result := info.duplicate()
	result.painted = painted  # team paint is in marker colours: draw with team_material()
	result.texture = texture(stem + ".png")
	result.glow = texture(stem + "_glow.png")
	return result if result.texture else {}


## Materials that swap the marker colours of a template sheet for `team`'s paint, per team and kind.
static var _materials := {}


## The ShaderMaterial for `team`'s paint (additive for glow layers).
static func team_material(team: Team.Id, additive := false) -> ShaderMaterial:
	return paint_material(Team.paint_colors.get(team, Color.WHITE), additive)


## The ShaderMaterial that paints a template sheet in the paint whose middle
## shade is `color` (see team_paint.gdshaderinc); one per colour and kind.
static func paint_material(color: Color, additive := false) -> ShaderMaterial:
	var id := color.to_rgba32() * 2 + int(additive)
	if not _materials.has(id):
		var paint := TeamPalette.paint(color)
		var material := ShaderMaterial.new()
		material.shader = load("res://view/top_down/shaders/team_paint%s.gdshader" % ("_glow" if additive else ""))
		for i in 5:
			material.set_shader_parameter("ramp%d" % i, paint.ramp[i])
			material.set_shader_parameter("worn%d" % i, paint.worn[i])
		material.set_shader_parameter("bright", paint.bright)
		material.set_shader_parameter("deep", paint.deep)
		_materials[id] = material
	return _materials[id]


## The frame for `angle` (radians, as Node2D.rotation) of a sheet with `headings`.
static func frame_of(angle: float, headings: int) -> int:
	return posmod(roundi(angle / TAU * headings), headings)


## Source rect of frame `index` in a sheet.
static func region(index: int, size: float, columns: int) -> Rect2:
	return Rect2((index % columns) * size, floorf(index / float(columns)) * size, size, size)


## Draws frame `index` of `tex` on `canvas`, centred on `at`, at art pixel size.
static func draw_cell(canvas: CanvasItem, tex: Texture2D, index: int, size: float, columns: int,
		at := Vector2.ZERO, tint := Color.WHITE, zoom := 1.0) -> void:
	var side := size * ART_PIXEL * zoom
	canvas.draw_texture_rect_region(tex, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)),
		region(index, size, columns), tint)


## Draws the frame of `sheet_data` (see sheet()) that faces `angle`; `key`
## "glow" draws only its glowing pixels.
static func draw_frame(canvas: CanvasItem, sheet_data: Dictionary, angle: float, at := Vector2.ZERO,
		key := "texture", tint := Color.WHITE, zoom := 1.0) -> void:
	var tex: Texture2D = sheet_data.get(key)
	if tex:
		draw_cell(canvas, tex, frame_of(angle, int(sheet_data.headings)), sheet_data.frame, int(sheet_data.columns), at, tint, zoom)


## Settings of the effect `key` (assets/gfx/effects/effects.json), or {}.
static func effect(key: String) -> Dictionary:
	return data("effects/effects.json").get(key, {})


## Draws frame `n` of the effect `key` (heading `angle` where it has several).
static func draw_effect(canvas: CanvasItem, key: String, n: int, at := Vector2.ZERO, angle := 0.0, glow := false) -> void:
	var info := effect(key)
	var tex := texture("effects/%s%s.png" % [key, "_glow" if glow else ""])
	if info.is_empty() or tex == null:
		return
	var count := int(info.frames)
	var index := posmod(n, count)
	if int(info.headings) > 1:
		index += frame_of(angle, int(info.headings)) * count
	draw_cell(canvas, tex, index, info.frame, int(info.columns), at)


## Green phosphor icon of a unit type or building, or null.
static func unit_icon(key: String) -> Texture2D:
	return texture("icons/unit_%s.png" % art_name(key))


## Repeats `tex` over `rect` of `canvas` at art pixel size (the canvas needs
## repeat enabled and nearest filtering).
static func draw_tiled(canvas: CanvasItem, tex: Texture2D, rect: Rect2) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ART_PIXEL)
	canvas.draw_texture_rect(tex, Rect2(rect.position / ART_PIXEL, rect.size / ART_PIXEL), true)
	canvas.draw_set_transform(Vector2.ZERO)


## Fill tile of a terrain type: tiles/terrain_<TerrainType file name>.png, or null.
static func terrain_texture(type: TerrainType) -> Texture2D:
	return texture("tiles/terrain_%s.png" % type.resource_path.get_file().get_basename()) if type else null


## A soft round light, for glow on the ground.
static func light_texture() -> Texture2D:
	if not _cache.has("light"):
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_cache["light"] = tex
	return _cache["light"]
