class_name GaugeStack
extends Control
## A vertical gauge made of pieces, one on top of the other: full pieces are
## lit, spent ones only outlined, and the next one to go fades as it empties.
## Subclasses draw one piece: AmmoStack (shells) and HullStack (plates).

## Pieces in a full stack.
const PIECES := 10
## Size (px) of a piece, and the gap between two.
const PIECE := Vector2(17.0, 4.0)
const GAP := 2.0
## Opacity of a spent piece.
const SPENT := 0.12

var _ratio := -1.0
var _color := HudTheme.ACCENT


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(PIECE.x, PIECES * (PIECE.y + GAP) - GAP)
	size_flags_vertical = Control.SIZE_SHRINK_END


## `ratio` (0..1) of what is left. Redraws only on a change.
func set_level(ratio: float, color: Color) -> void:
	if ratio == _ratio and color == _color:
		return
	_ratio = ratio
	_color = color
	queue_redraw()


## How full piece `index` is (0 = bottom, the last one spent) at `ratio`.
static func fill_of(index: int, ratio: float) -> float:
	return clampf(ratio * PIECES - index, 0.0, 1.0)


func _draw() -> void:
	for i in PIECES:
		var top := size.y - (i + 1) * (PIECE.y + GAP) + GAP
		_draw_piece(top, Color(_color, lerpf(SPENT, 1.0, fill_of(i, _ratio))))


## Draws the piece whose upper edge is at `top` (px).
func _draw_piece(_top: float, _piece_color: Color) -> void:
	pass
