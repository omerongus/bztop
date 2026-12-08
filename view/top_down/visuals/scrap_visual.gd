class_name ScrapVisual
extends Node2D
## Top-down scrap piece: one of the small scrap piles, with its amber cells
## glowing so it can be found in the dark.

## Seconds until the next fog check (scrap doesn't move: no need every frame).
var _check := 0.0
## Which pile art this piece uses.
var _variant := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_variant = randi() % SpriteCatalog.SCRAP_PIECES
	PaintLayer.add(self, "Glow", _paint.bind("_glow"), true)


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		global_rotation = 0.0  # the light is drawn into the art
		visible = Visibility.player_sees(get_tree(), get_parent().global_position)  # fog of war


func _draw() -> void:
	_paint(self, "")


func _paint(canvas: CanvasItem, suffix: String) -> void:
	var tex := SpriteCatalog.texture("sprites/scrap_%d%s.png" % [_variant, suffix])
	if tex:
		SpriteCatalog.draw_cell(canvas, tex, 0, tex.get_width(), 1)
