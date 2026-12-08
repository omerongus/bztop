class_name ScorchVisual
extends Node2D
## A scorch mark a big explosion leaves on the ground: it fades out over
## LIFETIME seconds. At most MAX_MARKS at a time.

## Group of every scorch mark.
const GROUP := "scorch_marks"
## Seconds until it's gone.
const LIFETIME := 20.0
## Explosions at least this big (radius, px) leave a mark.
const MIN_RADIUS := 16.0
## Most marks at once (more explosions leave none).
const MAX_MARKS := 60

## Mark radius in px.
var radius := 20.0
## Seconds since it was made.
var _t := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
		return
	modulate.a = 1.0 - _t / LIFETIME


func _draw() -> void:
	var tex := SpriteCatalog.texture("tiles/scorch.png")
	if tex:
		draw_texture_rect(tex, Rect2(-radius, -radius, radius * 2.0, radius * 2.0), false)
