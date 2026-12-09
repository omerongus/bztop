class_name MobileBuildingVisual
extends Node2D
## Top-down MobileBuilding (Foundry, Factory) in pixel art. Packed: the
## folded vehicle facing its hull's heading. Deploying / packing: the footprint
## outline and the state, with the packed art until halfway and the open one
## after. Deployed: the open building (ramp toward +X, where units come out),
## production bar above it, the rally flag of the player's own buildings and,
## for the Foundry, the unload (deposit) ring and the repair ring of its
## ServiceAura. Always: health bar and name under it. Scorched sheets as it
## gets hurt. Layers: shadow and ground light, body (this node), glow, marks.

## Height of the health and production bars in px.
const BAR_HEIGHT := 6.0
## Size of the packed vehicle (length along the hull, width).
const PACKED_SIZE := Vector2(96, 64)

var building: MobileBuilding
## The sheet and heading shown now.
var _sheet := {}
var _angle := 0.0
var _packed := true
var _glow: PaintLayer
## Team whose paint is on the materials now (-1 = none yet).
var _paint_team := -1
var _layers: Array[PaintLayer] = []


func _ready() -> void:
	building = get_parent() as MobileBuilding
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadow := PaintLayer.add(self, "Shadow", _paint_shadow)
	var light := PaintLayer.add(self, "Light", _paint_light, true)
	shadow.show_behind_parent = true
	light.show_behind_parent = true
	_glow = PaintLayer.add(self, "Glow", _paint_glow, true)
	_layers = [shadow, light, _glow, MarkLayer.attach(self, _paint_marks)]


func _process(_delta: float) -> void:
	# Fog of war: a deployed enemy building stays shown once found; a packed
	# one only while seen (it moves).
	var tree := get_tree()
	visible = building.is_players() or Visibility.player_sees(tree, building.global_position) \
		or (building.is_deployed() and Visibility.player_explored(tree, building.global_position))
	if not visible or building.health == null:
		return
	_packed = building.deploy_ratio() < 0.5
	_angle = building.hull.rotation if _packed else 0.0
	var art := SpriteCatalog.art_name(SpriteCatalog.key_of(building)) + ("_packed" if _packed else "")
	_sheet = SpriteCatalog.sheet(art, "hull", building.team, SpriteCatalog.damage_level(building.health.ratio()))
	if _paint_team != building.team:
		_paint_team = building.team
		material = SpriteCatalog.team_material(_paint_team)
		_glow.material = SpriteCatalog.team_material(_paint_team, true)
	queue_redraw()  # health, production and rally change often enough
	for layer in _layers:
		layer.queue_redraw()


func _draw() -> void:
	SpriteCatalog.draw_frame(self, _sheet, _angle)


func _paint_shadow(layer: PaintLayer) -> void:
	SpriteCatalog.draw_frame(layer, _sheet, _angle, Vector2(6, 8) if _packed else Vector2(2, 3), "texture", Color(0, 0, 0, 0.6))


func _paint_light(layer: PaintLayer) -> void:
	if building and not _sheet.is_empty():
		GroundLight.draw(layer, _sheet, _angle, building.team, _packed)


func _paint_glow(layer: PaintLayer) -> void:
	SpriteCatalog.draw_frame(layer, _sheet, _angle, Vector2.ZERO, "glow")


## Outline while (un)folding, rings, bars, name and rally flag.
func _paint_marks(layer: PaintLayer) -> void:
	if building == null or building.health == null:
		return
	var color := Team.color_of(building.team)
	var size := building.size
	var mine := building.is_players()
	var font := ThemeDB.fallback_font
	if building.mode != MobileBuilding.Mode.PACKED and not building.is_deployed():
		_draw_dashed_rect(layer, Rect2(-size * 0.5, size), Color(color, 0.7))
		_centered(layer, font, Vector2(0, -size.y * 0.5 - 10.0), BuildPanel.status_text(building).to_upper(), 12, color.lightened(0.4))
	var foundry := building as Foundry
	if foundry and foundry.is_deployed():
		layer.draw_arc(Vector2.ZERO, foundry.drop_off.radius, 0.0, TAU, 48, Color(color, 0.2), 1.0)
		if mine:
			_centered(layer, font, Vector2(0, -foundry.drop_off.radius - 4.0), "UNLOAD SCRAP", 11, Color(color, 0.45))
		_draw_service_ring(layer, font)
	# Health bar and name under the building.
	var bottom := lerpf(PACKED_SIZE.x * 0.5, size.y * 0.5, building.deploy_ratio())  # under the vehicle or the block
	var bar := Rect2(-size.x * 0.5, bottom + 8.0, size.x, BAR_HEIGHT)
	layer.draw_rect(bar, Color(0, 0, 0, 0.6))
	var ratio := building.health.ratio()
	layer.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), ratio))
	_centered(layer, font, bar.position + Vector2(bar.size.x * 0.5, BAR_HEIGHT + 15.0),
		("YOUR " if mine else "ENEMY ") + building.display_name().to_upper(), 13, color.lightened(0.35))
	# Production progress above the building.
	var item := building.production.current()
	if item and building.is_deployed():
		var top := Rect2(-size.x * 0.5, -size.y * 0.5 - 8.0 - BAR_HEIGHT, size.x, BAR_HEIGHT)
		layer.draw_rect(top, Color(0, 0, 0, 0.6))
		layer.draw_rect(Rect2(top.position, Vector2(top.size.x * building.production.current_ratio(), top.size.y)), color.lightened(0.3))
		layer.draw_string(font, top.position + Vector2(0, -4), "Building " + item.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
	if mine and building.is_deployed():
		var exit := building.exit_offset
		var rally := building.rally_offset
		layer.draw_dashed_line(exit, rally, Color(color, 0.5), 1.5, 8.0)
		layer.draw_line(rally, rally + Vector2(0, -26), color.lightened(0.4), 2.0)
		layer.draw_colored_polygon(PackedVector2Array([rally + Vector2(0, -26), rally + Vector2(14, -21),
			rally + Vector2(0, -16)]), color.lightened(0.4))


func _draw_dashed_rect(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	var points := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	for i in 4:
		canvas.draw_dashed_line(points[i], points[i + 1], color, 1.5, 10.0)


func _draw_service_ring(canvas: CanvasItem, font: Font) -> void:
	var aura := building.get_node_or_null("ServiceAura") as ServiceAura
	if aura == null:
		return
	var color := Color(0.4, 1.0, 0.6, 0.12)
	canvas.draw_arc(aura.position, aura.radius, 0.0, TAU, 64, color, 2.0)
	_centered(canvas, font, aura.position + Vector2(0, aura.radius + 14.0), "REPAIR + REARM", 11, Color(color, 0.4))


## Draws `text` centred horizontally on `pos` (baseline at pos.y).
func _centered(canvas: CanvasItem, font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
