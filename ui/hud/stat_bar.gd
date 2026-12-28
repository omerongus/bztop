class_name StatBar
extends Control
## Labelled gauge for the HUD (hull, ammo, cargo, reload...) on one line: title
## at the left, value text at the right, the segmented bar between them,
## vertically centred.

## Height (px) of the segmented bar.
const BAR_HEIGHT := 5.0
## Width (px) of one segment and of the gap after it.
const SEGMENT := 6.0
const GAP := 2.0
## Height (px) of the whole line: the bar and its texts.
const LINE_HEIGHT := 14.0
## Gap (px) between the texts and the bar.
const TEXT_GAP := 6.0
## Narrowest bar (px) worth drawing; below it only the texts show.
const MIN_BAR := 24.0

## Text on the left.
var title := ""
## Width (px) reserved for the title, so bars in a column line up; a longer
## title takes the room it needs.
var title_width := 0.0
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
	custom_minimum_size = Vector2(160, LINE_HEIGHT)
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
	var font_size := HudTheme.SMALL_FONT_SIZE
	var baseline := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	# A title longer than title_width pushes the bar right instead of covering it.
	var title_space := maxf(title_width,
		font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var right := text if text != "" else "%d / %d" % [ceili(value - 0.01), roundi(max_value)]
	var right_width := font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(0, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size, HudTheme.DIM_COLOR)
	draw_string(font, Vector2(0, baseline), right, HORIZONTAL_ALIGNMENT_RIGHT, size.x,
		font_size, HudTheme.TEXT_COLOR)
	var left := title_space + TEXT_GAP
	var bar_right := size.x - right_width - TEXT_GAP
	if bar_right - left < MIN_BAR:
		return
	var top := (size.y - BAR_HEIGHT) * 0.5
	var ratio := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	var bar_width := bar_right - left
	var count := maxi(1, int((bar_width + GAP) / (SEGMENT + GAP)))
	var width := (bar_width + GAP) / count - GAP
	var lit := ceili(ratio * count - 0.001)
	for i in count:
		var cell := Rect2(left + i * (width + GAP), top, width, BAR_HEIGHT)
		draw_rect(cell, fill_color if i < lit else Color(fill_color, 0.14))
