class_name HeadingSprite
extends Sprite2D
## Shows the frame of an exported sheet that matches an angle. The node itself never rotates:
## the light is drawn into each frame, and turning pixel art in the engine makes it ragged.
## View code: keep it under view/.

## Art pixels are 1.8 game px wide (640x360 art on the 1152x648 layout).
const ART_PIXEL := 1.8

var headings := 1


func setup(sheet: Texture2D, heading_count: int, columns: int) -> void:
	headings = heading_count
	texture = sheet
	hframes = columns
	vframes = ceili(float(headings) / columns)
	scale = Vector2.ONE * ART_PIXEL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## angle in radians, as in Node2D.rotation: 0 faces +X, positive turns clockwise.
func face(angle: float) -> void:
	frame = posmod(roundi(angle / TAU * headings), headings)
	global_rotation = 0.0
