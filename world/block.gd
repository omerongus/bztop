@tool
class_name Block
extends StaticBody2D
## Axis-aligned solid obstacle (walls, rocks). Builds its own collision shape
## from `size` so levels can be laid out by setting one property.

## Width and height in px; the collision shape is rebuilt when it changes.
@export var size := Vector2(128, 128):
	set(value):
		size = value
		_rebuild()
## How the block looks: rock (obstacles inside the map) or the map boundary.
enum Style { ROCK, BOUNDARY }

## Placeholder fill color (rocks).
@export var color := Color(0.4, 0.33, 0.26)
## Visual style; BOUNDARY draws dark hazard stripes so the map edge doesn't
## look like a rock or a mountain.
@export var style := Style.ROCK:
	set(value):
		style = value
		queue_redraw()


## Group of every Block (the minimap draws them).
const GROUP := "blocks"


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Layers.WORLD
	collision_mask = 0
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var shape_node := get_node_or_null("Shape") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "Shape"
		add_child(shape_node)  # not owned: regenerated at runtime, never saved
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	queue_redraw()


func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	if style == Style.BOUNDARY:
		draw_rect(r, Color(0.08, 0.08, 0.08))
		_draw_stripes(r, Color(0.55, 0.45, 0.15, 0.35))
		draw_rect(r, Color(0.55, 0.45, 0.15, 0.6), false, 2.0)
		return
	draw_rect(r, color)
	draw_rect(r.grow(-6.0), color.darkened(0.15))  # bevel: reads as a raised rock
	draw_rect(r, color.lightened(0.25), false, 2.0)


## Diagonal stripes clipped to `r` (boundary walls).
func _draw_stripes(r: Rect2, stripe: Color) -> void:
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
		draw_line(a, b, stripe, 6.0)
		t += step
