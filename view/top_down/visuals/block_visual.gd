@tool
class_name BlockVisual
extends Node2D
## Top-down Block: brown bevelled rock, or dark striped map boundary.

const ROCK_COLOR := Color(0.4, 0.33, 0.26)
const BOUNDARY_COLOR := Color(0.08, 0.08, 0.08)
const STRIPE_COLOR := Color(0.55, 0.45, 0.15, 0.35)


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # the rock tile repeats across the block
	var block := get_parent() as Block
	if block:
		block.changed.connect(queue_redraw)


func _draw() -> void:
	var block := get_parent() as Block
	if block == null:
		return
	var r := Rect2(-block.size * 0.5, block.size)
	if block.style == Block.Style.BOUNDARY:
		draw_rect(r, BOUNDARY_COLOR)
		_draw_stripes(r)
		draw_rect(r, Color(STRIPE_COLOR, 0.6), false, 2.0)
		return
	var tile := SpriteCatalog.texture(SpriteCatalog.ROCK_TILE)
	if tile:
		draw_texture_rect(tile, r, true)
		draw_rect(r.grow(-6.0), ROCK_COLOR.darkened(0.4), false, 2.0)  # bevel: reads as a raised rock
	else:
		draw_rect(r, ROCK_COLOR)
		draw_rect(r.grow(-6.0), ROCK_COLOR.darkened(0.15))  # bevel: reads as a raised rock
	draw_rect(r, ROCK_COLOR.lightened(0.25), false, 2.0)


## Diagonal stripes clipped to `r`.
func _draw_stripes(r: Rect2) -> void:
	var step := 28.0
	var span := r.size.x + r.size.y
	var t := 0.0
	while t < span:
		# Segment of the line x + y = r.position.x + r.position.y + t inside r.
		var a := Vector2(r.position.x + t, r.position.y)
		var b := Vector2(r.position.x, r.position.y + t)
		if a.x > r.end.x:
			a = Vector2(r.end.x, r.position.y + (a.x - r.end.x))
		if b.y > r.end.y:
			b = Vector2(r.position.x + (b.y - r.end.y), r.end.y)
		draw_line(a, b, STRIPE_COLOR, 6.0)
		t += step
