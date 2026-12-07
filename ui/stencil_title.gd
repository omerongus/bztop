class_name StencilTitle
extends Control
## The game's name sprayed through a stencil: big condensed letters with the
## stencil's bridges cut across them, over a hazard-striped rule.

const TITLE_SIZE := 64
## Height (px) of the striped rule under the letters.
const STRIPES := 7.0

var title := "SCRAPFRONT"
## Color behind the title (the bridges are cut in it).
var background := Color.BLACK


func _init(p_background := Color.BLACK) -> void:
	background = p_background
	custom_minimum_size = Vector2(0, 86)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var font := HudTheme.title_font()
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	var left := roundf((size.x - width) * 0.5)
	var baseline := 62.0
	for glow in [[10, 0.07], [4, 0.14]]:
		draw_string_outline(font, Vector2(left, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
			TITLE_SIZE, glow[0], Color(HudTheme.PHOSPHOR, glow[1]))
	draw_string(font, Vector2(left, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, HudTheme.PHOSPHOR)
	for y in [baseline - 33.0, baseline - 12.0]:
		draw_rect(Rect2(left - 4, y, width + 8, 3), background)
	var x := left
	while x < left + width - 12.0:
		draw_colored_polygon(PackedVector2Array([Vector2(x + 6, size.y - STRIPES - 8.0), Vector2(x + 14, size.y - STRIPES - 8.0),
			Vector2(x + 8, size.y - 8.0), Vector2(x, size.y - 8.0)]), HudTheme.ACCENT)
		x += 18.0
