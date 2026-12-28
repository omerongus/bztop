class_name AmmoStack
extends GaugeStack
## The ammo of the player's tank as a stack of shells.

## Share of the shell's length taken by its pointed nose.
const NOSE := 0.3


func _draw_piece(top: float, piece_color: Color) -> void:
	var nose := PIECE.x * (1.0 - NOSE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, top), Vector2(nose, top),
		Vector2(PIECE.x, top + PIECE.y * 0.5), Vector2(nose, top + PIECE.y),
		Vector2(0, top + PIECE.y)]), piece_color)
