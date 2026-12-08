@tool
class_name GroundVisual
extends Node2D
## Top-down ground: the night ground tile with its painted survey grid (one
## line every 64 px, so movement speed is readable).

const BG_COLOR := Color(0.06, 0.07, 0.1)
## How far (px) the dark surround reaches past the map.
const OUTSIDE := 2000.0


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # the ground tile repeats across the map
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ground := get_parent() as Ground
	if ground:
		ground.changed.connect(queue_redraw)


func _draw() -> void:
	var ground := get_parent() as Ground
	if ground == null:
		return
	draw_rect(ground.area.grow(OUTSIDE), BG_COLOR.darkened(0.5))  # beyond the map: night, not the clear colour
	var tile := SpriteCatalog.texture("tiles/ground.png")
	if tile:
		SpriteCatalog.draw_tiled(self, tile, ground.area)
	else:
		draw_rect(ground.area, BG_COLOR)
