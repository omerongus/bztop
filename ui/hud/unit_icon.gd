class_name UnitIcon
extends Control
## Selection-panel tile for one unit: its phosphor icon (or short name) in a
## team-coloured box with a health bar. Click = select only this unit; Shift+click = drop it.

## Tile size in px.
const SIZE := Vector2(44, 38)

## The unit shown (may die while shown).
var unit: Unit


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(Hud.BLOCKING_GROUP)


func _process(_delta: float) -> void:
	queue_redraw()  # health changes


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var selection := SelectionManager.of(get_tree())
	if selection and is_instance_valid(unit):
		selection.click_select(unit, click.shift_pressed)  # shift on a selected unit removes it
	accept_event()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if not is_instance_valid(unit):
		draw_rect(rect, Color(0.2, 0.2, 0.2, 0.6))
		return
	var color := Team.color_of(unit.team)
	draw_rect(rect, color.darkened(0.8))
	draw_rect(rect, color, false, 1.0)
	var icon := SpriteCatalog.unit_icon(SpriteCatalog.key_of(unit))
	if icon:
		draw_texture(icon, Vector2((size.x - icon.get_width()) * 0.5, 1.0).floor())
	else:
		draw_string(get_theme_default_font(), Vector2(0, 16), unit.stats.short_name,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, HudTheme.SMALL_FONT_SIZE, HudTheme.TEXT_COLOR)
	var ratio := unit.health.ratio()
	var bar := Rect2(2, size.y - 5, size.x - 4, 3)
	draw_rect(bar, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), ratio))
