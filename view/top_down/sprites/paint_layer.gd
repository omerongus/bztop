@tool
class_name PaintLayer
extends Node2D
## One drawing layer of a visual: calls `paint` with itself to draw. Lets a
## visual keep its shadow, glow (additive) and labels in separate layers with
## their own blending and draw order.

## Callable(PaintLayer) that draws this layer.
var paint: Callable

## One additive material shared by every glowing layer.
static var _additive: CanvasItemMaterial


## Adds a layer named `layer_name` under `parent`.
static func add(parent: Node, layer_name: String, p_paint: Callable, additive := false) -> PaintLayer:
	var layer := PaintLayer.new()
	layer.name = layer_name
	layer.paint = p_paint
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if additive:
		layer.material = additive_material()
	parent.add_child(layer)
	return layer


static func additive_material() -> CanvasItemMaterial:
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive


func _draw() -> void:
	if paint.is_valid():
		paint.call(self)
