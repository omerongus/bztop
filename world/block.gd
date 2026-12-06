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
## Placeholder fill color.
@export var color := Color(0.35, 0.33, 0.3)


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
	draw_rect(r, color)
	draw_rect(r, color.lightened(0.2), false, 2.0)
