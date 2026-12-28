class_name HudHeader
extends Control
## Header strip of a panel: a stencilled amber tab with the title, a rule to
## the right edge ending in slanted warning ticks, or in a short note.

## Height (px) of the strip.
const HEIGHT := 15.0
## Font size of the title.
const TITLE_SIZE := 12
## Width (px) kept for the warning ticks.
const TICKS := 22.0

## Title on the tab (redraws when changed).
var title := "":
	set(value):
		title = value
		_resize()
## Small text at the right end, instead of the ticks (redraws when changed).
var note := "":
	set(value):
		if value != note:
			note = value
			_resize()
## Color of the strip (redraws when changed).
var color := HudTheme.ACCENT:
	set(value):
		if value != color:
			color = value
			queue_redraw()


func _init(p_title := "", p_color := HudTheme.ACCENT) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = p_color
	title = p_title


func _resize() -> void:
	custom_minimum_size = Vector2(_tab_width() + maxf(TICKS, _note_width()) + 4.0, HEIGHT)
	queue_redraw()


func _tab_width() -> float:
	return HudTheme.title_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x + 14.0


func _note_width() -> float:
	return HudTheme.font().get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, HudTheme.SMALL_FONT_SIZE).x


func _draw() -> void:
	var tab := _tab_width()
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(tab, 0),
		Vector2(tab - 6.0, HEIGHT - 1.0), Vector2(0, HEIGHT - 1.0)]), color)
	draw_string(HudTheme.title_font(), Vector2(4, HEIGHT - 3.0), title,
		HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, HudTheme.INK)
	draw_rect(Rect2(0, HEIGHT - 1.0, size.x, 1.0), Color(color, 0.6))
	if note != "":
		draw_string(HudTheme.font(), Vector2(0, HEIGHT - 4.0), note,
			HORIZONTAL_ALIGNMENT_RIGHT, size.x, HudTheme.SMALL_FONT_SIZE, HudTheme.TEXT_COLOR)
		return
	for i in 3:
		var x := size.x - TICKS + i * 8.0
		draw_line(Vector2(x, HEIGHT - 3.0), Vector2(x + 5.0, 3.0), Color(color, 0.75), 2.0)
