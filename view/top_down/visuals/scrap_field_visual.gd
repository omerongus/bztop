@tool
class_name ScrapFieldVisual
extends Node2D
## Top-down scrap field marking: faint disc, ring and a label.


func _ready() -> void:
	var field := get_parent() as ScrapField
	if field:
		field.changed.connect(queue_redraw)


func _draw() -> void:
	var field := get_parent() as ScrapField
	if field == null:
		return
	var radius := field.radius
	draw_circle(Vector2.ZERO, radius + 20.0, Color(0.6, 0.55, 0.4, 0.08))
	draw_arc(Vector2.ZERO, radius + 20.0, 0.0, TAU, 48, Color(0.6, 0.55, 0.4, 0.25), 1.5)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size("SCRAP FIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, Vector2(-width * 0.5, -radius - 26.0), "SCRAP FIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.72, 0.5, 0.45))
