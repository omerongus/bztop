class_name AmmoStack
extends Control
## The ammo as a stack of shells, one on top of the other: full shells are
## lit, spent ones only outlined, and the next one to go fades as it empties.

## Shells in a full stack.
const SHELLS := 10
## Size (px) of a shell, and the gap between two.
const SHELL := Vector2(17.0, 4.0)
const GAP := 2.0
## Share of the shell's length taken by its pointed nose.
const NOSE := 0.3

var _ratio := -1.0
var _color := HudTheme.ACCENT


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SHELL.x, SHELLS * (SHELL.y + GAP) - GAP)
	size_flags_vertical = Control.SIZE_SHRINK_END


## `ratio` (0..1) of the ammo left. Redraws only on a change.
func set_ammo(ratio: float, color: Color) -> void:
	if ratio == _ratio and color == _color:
		return
	_ratio = ratio
	_color = color
	queue_redraw()


## How full shell `index` is (0 = bottom, the last one spent) at `ratio`.
static func fill_of(index: int, ratio: float) -> float:
	return clampf(ratio * SHELLS - index, 0.0, 1.0)


func _draw() -> void:
	for i in SHELLS:
		var top := size.y - (i + 1) * (SHELL.y + GAP) + GAP
		var nose := SHELL.x * (1.0 - NOSE)
		var shape := PackedVector2Array([Vector2(0, top), Vector2(nose, top), Vector2(SHELL.x, top + SHELL.y * 0.5),
			Vector2(nose, top + SHELL.y), Vector2(0, top + SHELL.y)])
		draw_colored_polygon(shape, Color(_color, lerpf(0.12, 1.0, fill_of(i, _ratio))))
