@tool
class_name MarkLayer
extends PaintLayer
## Labels, bars and rings of one world visual, kept sharp above the screen
## effects: it lives on the view's marks layer, follows `owner_visual` and is
## shown and freed with it. Without a view (editor) it stays under the visual.

var owner_visual: Node2D


## Adds the marks layer of `visual`, drawn by `p_paint`.
static func attach(visual: Node2D, p_paint: Callable) -> MarkLayer:
	var layer := MarkLayer.new()
	layer.name = "Marks"
	layer.paint = p_paint
	layer.owner_visual = visual
	layer.process_priority = 100  # after the units have moved
	var view: TopDownView = null
	if not Engine.is_editor_hint() and visual.is_inside_tree():
		view = WorldView.of(visual.get_tree()) as TopDownView
	if view:
		view.marks_layer().add_child(layer)
		visual.tree_exiting.connect(layer.queue_free)
		layer._follow()
	else:
		layer.owner_visual = null
		visual.add_child(layer)
	return layer


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	if owner_visual == null:
		return
	if not is_instance_valid(owner_visual) or not owner_visual.is_inside_tree():
		queue_free()
		return
	global_position = owner_visual.global_position
	var view := WorldView.of(get_tree()) as ThreeDView
	if view:
		global_position += view.lift(owner_visual.global_position)
	visible = owner_visual.is_visible_in_tree()
