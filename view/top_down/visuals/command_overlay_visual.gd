class_name CommandOverlayVisual
extends Node2D
## Top-down feedback for CommandInput (owned by TopDownView): rings around
## selected units and fading markers where orders were given. The drag box
## is drawn by CommandInput itself, in screen space (view-independent).

## Selection ring colour.
const RING_COLOR := Color(0.5, 1.0, 0.6, 0.9)


func _ready() -> void:
	z_index = 90


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		for node in selection.get_selected():
			var unit := node as Unit
			var r := (unit.stats.radius if unit else 18.0) + 8.0
			draw_arc(node.global_position, r, 0.0, TAU, 24, RING_COLOR, 2.0)
	var input := CommandInput.of(get_tree())
	if input == null:
		return
	for marker in input.markers:
		var k: float = marker.t / CommandInput.MARKER_TIME
		var c: Color = marker.color
		c.a = k
		draw_arc(marker.pos, lerpf(26.0, 8.0, k), 0.0, TAU, 20, c, 2.0)
