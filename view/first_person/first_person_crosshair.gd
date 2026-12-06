class_name FirstPersonCrosshair
extends Control
## FirstPersonView's screen overlay: crosshair, the vehicle a pilot can get
## into, and the controls.


func _draw() -> void:
	var center := size * 0.5
	var color := Color(0.9, 1.0, 0.9, 0.85)
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + dir * 5.0, center + dir * 14.0, color, 2.0)
	draw_circle(center, 1.5, color)
	var font := ThemeDB.fallback_font
	var pilot := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var vehicle := Crew.nearest_boardable(pilot) if pilot and pilot.stats.on_foot else null
	if vehicle:
		var prompt := "SPACE  get in the %s" % vehicle.stats.display_name
		if vehicle.team != pilot.team:
			prompt += " (steal it)"
		_centered(font, center + Vector2(0, 46), prompt, 18, Color(0.5, 1.0, 0.6))
	_centered(font, Vector2(center.x, size.y - 92.0), "ON FOOT  ·  mouse look  ·  Y top-down view", 13, Color(1, 1, 1, 0.6))


func _centered(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
