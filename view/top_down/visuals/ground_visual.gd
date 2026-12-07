@tool
class_name GroundVisual
extends Node2D
## Top-down ground: a dusty regolith tile (SpriteCatalog.GROUND_TILE) under a grid, so movement speed is readable.

## Grid cell size in px.
const CELL := 64.0
## Draw a brighter line every N cells.
const MAJOR_EVERY := 8
const BG_COLOR := Color(0.11, 0.12, 0.1)
const LINE_COLOR := Color(0.18, 0.2, 0.17)
const MAJOR_COLOR := Color(0.25, 0.28, 0.22)


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # the ground tile repeats across the map
	var ground := get_parent() as Ground
	if ground:
		ground.changed.connect(queue_redraw)


func _draw() -> void:
	var ground := get_parent() as Ground
	if ground == null:
		return
	var area := ground.area
	var tile := SpriteCatalog.texture(SpriteCatalog.GROUND_TILE)
	if tile:
		draw_texture_rect(tile, area, true)
	else:
		draw_rect(area, BG_COLOR)
	var i := 0
	var x := area.position.x
	while x <= area.end.x:
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), MAJOR_COLOR if i % MAJOR_EVERY == 0 else LINE_COLOR, 1.0)
		x += CELL
		i += 1
	i = 0
	var y := area.position.y
	while y <= area.end.y:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), MAJOR_COLOR if i % MAJOR_EVERY == 0 else LINE_COLOR, 1.0)
		y += CELL
		i += 1
