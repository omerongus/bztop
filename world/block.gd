@tool
class_name Block
extends StaticBody2D
## Axis-aligned solid obstacle (walls, rocks). Builds its own collision shape
## from `size` so levels can be laid out by setting one property.

## Emitted when a property the view shows changes (editor feedback).
signal changed

## Width and height in px; the collision shape is rebuilt when it changes.
@export var size := Vector2(128, 128):
	set(value):
		size = value
		_rebuild()
## What the block is: a rock inside the map or the map boundary (views draw
## them differently).
enum Style { ROCK, BOUNDARY }

## Kind of block (see Style).
@export var style := Style.ROCK:
	set(value):
		style = value
		changed.emit()


## Group of every Block (the minimap draws them).
const GROUP := "blocks"


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Layers.WORLD
	collision_mask = 0
	_rebuild()
	WorldView.attach(self, WorldView.KIND_BLOCK)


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
	changed.emit()
