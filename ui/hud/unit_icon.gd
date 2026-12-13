class_name UnitIcon
extends Control
## Selection-panel tile for one unit, or for a group of units of one type: its
## phosphor icon (or short name) in a team-coloured box with a health bar. A
## group shows a count badge and the average health. Click = select only this
## tile's units; Shift+click = drop them from the selection.

## Tile size in px (icons are 40x30 px pixel art: never scaled but by 0.5).
const SIZE := Vector2(42, 34)
## Padding (px) around the count badge text.
const BADGE_PAD := 2.0
## Health ratio under which a tile is flagged (its border turns WARNING).
const HURT := 0.3
## Width (px) of the team-coloured border.
const BORDER_WIDTH := 1.0
## Width (px) of the border of a flagged tile.
const HURT_BORDER_WIDTH := 2.0
## Height (px) of the health bar at the bottom of the tile.
const HEALTH_BAR_HEIGHT := 4.0

## The unit shown (may die while shown); the icon is its type's.
var unit: Unit
## When more than one, the tile stands for these units of one type (`unit` is
## the first); the badge counts the living ones.
var units: Array = []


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
		if units.size() > 1:
			_click_group(selection, click.shift_pressed)
		else:
			selection.click_select(unit, click.shift_pressed)  # shift on a selected unit removes it
	accept_event()


## Plain click selects only this group; Shift+click drops it from the selection.
func _click_group(selection: SelectionManager, shift: bool) -> void:
	if shift:
		var current := selection.get_selected()
		selection.select_where(func(n): return current.has(n) and not units.has(n))
	else:
		selection.select_where(func(n): return units.has(n))


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if not is_instance_valid(unit):
		draw_rect(rect, Color(0.2, 0.2, 0.2, 0.6))
		return
	var color := Team.color_of(unit.team)
	var hurt := _any_hurt()
	draw_rect(rect, color.darkened(0.8))
	draw_rect(rect, HudTheme.WARNING if hurt else color, false,
		HURT_BORDER_WIDTH if hurt else BORDER_WIDTH)
	var icon := SpriteCatalog.unit_icon(SpriteCatalog.key_of(unit))
	if icon:
		draw_texture(icon, Vector2((size.x - icon.get_width()) * 0.5, 1.0).floor())
	else:
		draw_string(get_theme_default_font(), Vector2(0, 16), unit.stats.short_name,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, HudTheme.SMALL_FONT_SIZE, HudTheme.TEXT_COLOR)
	var ratio := _health_ratio()
	var bar := Rect2(2, size.y - HEALTH_BAR_HEIGHT - 2.0, size.x - 4.0, HEALTH_BAR_HEIGHT)
	draw_rect(bar, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), ratio))
	if units.size() > 1:
		_draw_badge(_alive().size())


## Whether the shown unit, or any living member of a group, is under HURT health.
func _any_hurt() -> bool:
	if units.size() <= 1:
		return unit.health.ratio() < HURT
	for member in _alive():
		if (member as Unit).health.ratio() < HURT:
			return true
	return false


## Health ratio shown by the bar: this unit's, or the average over the living
## units of a group.
func _health_ratio() -> float:
	if units.size() <= 1:
		return unit.health.ratio()
	var alive := _alive()
	var total := 0.0
	for member in alive:
		total += (member as Unit).health.ratio()
	return total / alive.size() if not alive.is_empty() else 0.0


## The units of the group that are still alive.
func _alive() -> Array:
	return units.filter(func(n): return is_instance_valid(n))


## A "×N" count at the top-right on a dark rect, in the accent colour.
func _draw_badge(count: int) -> void:
	var font := get_theme_default_font()
	var font_size := HudTheme.SMALL_FONT_SIZE
	var text := "×%d" % count
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var badge := Rect2(size.x - text_size.x - 2.0 * BADGE_PAD, 0.0,
		text_size.x + 2.0 * BADGE_PAD, text_size.y)
	draw_rect(badge, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(badge.position.x + BADGE_PAD, font.get_ascent(font_size)),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HudTheme.ACCENT)
