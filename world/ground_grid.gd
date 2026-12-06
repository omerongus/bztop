@tool
extends Node2D
## Placeholder ground: a grid so movement speed is readable without assets.

## World rectangle covered by the ground.
@export var area := Rect2(-1500, -1000, 3000, 2000)
## Grid cell size in px.
@export var cell := 64.0
## Draw a brighter line every N cells.
@export var major_every := 8
## Ground color.
@export var bg_color := Color(0.11, 0.12, 0.1)
## Minor grid line color.
@export var line_color := Color(0.18, 0.2, 0.17)
## Major grid line color.
@export var major_color := Color(0.25, 0.28, 0.22)


func _draw() -> void:
	draw_rect(area, bg_color)
	var i := 0
	var x := area.position.x
	while x <= area.end.x:
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), major_color if i % major_every == 0 else line_color, 1.0)
		x += cell
		i += 1
	i = 0
	var y := area.position.y
	while y <= area.end.y:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), major_color if i % major_every == 0 else line_color, 1.0)
		y += cell
		i += 1
