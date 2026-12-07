class_name StatBar
extends Control
## Labelled gauge for the HUD (hull, ammo, cargo, reload...): title on the
## left, value text on the right, a segmented bar underneath.

## Height (px) of the segmented bar.
const BAR_HEIGHT := 5.0
## Width (px) of one segment and of the gap after it.
const SEGMENT := 6.0
const GAP := 2.0

## Text on the left.
var title := ""
## Color of the filled part (redraws when changed).
var fill_color := HudTheme.PHOSPHOR:
	set(value):
		if value != fill_color:
			fill_color = value
			queue_redraw()
## Current value.
var value := 0.0
## Value of a full bar.
var max_value := 1.0
## Text on the right; empty shows "value / max".
var text := ""


func _init(p_title := "", p_color := HudTheme.PHOSPHOR) -> void:
	title = p_title
	fill_color = p_color
	custom_minimum_size = Vector2(160, 20)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Updates the bar (redraws only when something changed).
func set_values(p_value: float, p_max: float, p_text := "") -> void:
	if p_value == value and p_max == max_value and p_text == text:
		return
	value = p_value
	max_value = p_max
	text = p_text
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var top := size.y - BAR_HEIGHT
	var ratio := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	var count := maxi(1, int((size.x + GAP) / (SEGMENT + GAP)))
	var width := (size.x + GAP) / count - GAP
	var lit := ceili(ratio * count - 0.001)
	for i in count:
		var cell := Rect2(i * (width + GAP), top, width, BAR_HEIGHT)
		draw_rect(cell, fill_color if i < lit else Color(fill_color, 0.14))
	var baseline := top - 3.0
	draw_string(font, Vector2(0, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
		HudTheme.SMALL_FONT_SIZE, HudTheme.DIM_COLOR)
	var right := text if text != "" else "%d / %d" % [ceili(value), int(max_value)]
	draw_string(font, Vector2(0, baseline), right, HORIZONTAL_ALIGNMENT_RIGHT, size.x,
		HudTheme.SMALL_FONT_SIZE, HudTheme.TEXT_COLOR)
