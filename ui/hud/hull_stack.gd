class_name HullStack
extends GaugeStack
## The hull of the player's tank as a stack of riveted armour plates.

## Size (px) of the cut corners of a plate (top right and bottom left).
const CUT := 2.0
## Side (px) of a rivet, and its distance from the end of the plate.
const RIVET := 2.0
const RIVET_INSET := 3.0


func _draw_piece(top: float, piece_color: Color) -> void:
	var bottom := top + PIECE.y
	draw_colored_polygon(PackedVector2Array([Vector2(0, top),
		Vector2(PIECE.x - CUT, top), Vector2(PIECE.x, top + CUT),
		Vector2(PIECE.x, bottom), Vector2(CUT, bottom),
		Vector2(0, bottom - CUT)]), piece_color)
	for x: float in [RIVET_INSET, PIECE.x - RIVET_INSET - RIVET]:
		draw_rect(Rect2(x, top + (PIECE.y - RIVET) * 0.5, RIVET, RIVET), HudTheme.INK)
