class_name StatBar
extends Control
## Labelled horizontal bar for the HUD (hull, ammo, cargo, reload...):
## title on the left, value text on the right, the bar underneath.

## Text on the left.
var title := ""
## Color of the filled part (redraws when changed).
var fill_color := Color(0.4, 0.9, 0.5):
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


func _init(p_title := "", p_color := Color(0.4, 0.9, 0.5)) -> void:
	title = p_title
	fill_color = p_color
	custom_minimum_size = Vector2(160, 18)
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
	var bar := Rect2(Vector2(0, size.y - 4), Vector2(size.x, 4))
	draw_rect(bar, Color(0, 0, 0, 0.6))
	var ratio := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), fill_color)
	var baseline := size.y - 6
	draw_string(font, Vector2(0, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
		HudTheme.SMALL_FONT_SIZE, HudTheme.DIM_COLOR)
	var right := text if text != "" else "%d / %d" % [ceili(value), int(max_value)]
	draw_string(font, Vector2(0, baseline), right, HORIZONTAL_ALIGNMENT_RIGHT, size.x,
		HudTheme.SMALL_FONT_SIZE, HudTheme.TEXT_COLOR)
