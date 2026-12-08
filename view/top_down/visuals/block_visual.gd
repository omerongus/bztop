@tool
class_name BlockVisual
extends Node2D
## Top-down Block: a raised slab of night rock (lit edge up and left, shadow
## down and right), or the dark striped map boundary.

const EDGE_LIT := Color(0.28, 0.29, 0.31)
const EDGE_DARK := Color(0.02, 0.02, 0.04)


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # the rock tile repeats across the block
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var block := get_parent() as Block
	if block:
		block.changed.connect(queue_redraw)


func _draw() -> void:
	var block := get_parent() as Block
	if block == null:
		return
	var r := Rect2(-block.size * 0.5, block.size)
	var boundary := block.style == Block.Style.BOUNDARY
	var tile := SpriteCatalog.texture("tiles/boundary.png" if boundary else "tiles/rock.png")
	if not boundary:
		draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.55))  # shadow
	if tile:
		SpriteCatalog.draw_tiled(self, tile, r)
	else:
		draw_rect(r, Color(0.14, 0.14, 0.18))
	var w := SpriteCatalog.ART_PIXEL * 2.0
	draw_rect(Rect2(r.position, Vector2(r.size.x, w)), EDGE_LIT)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), EDGE_LIT)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - w), Vector2(r.size.x, w)), EDGE_DARK)
	draw_rect(Rect2(Vector2(r.end.x - w, r.position.y), Vector2(w, r.size.y)), EDGE_DARK)
