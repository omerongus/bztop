class_name HullSchematic
extends Control
## Damage readout of the player's body: a line drawing of the hovertank (or
## the pilot on foot) seen from above, filled from the rear by hull left and
## coloured green, amber or red.

## Hull ratio below which the drawing turns amber.
const DAMAGED := 0.6

var _ratio := 1.0
var _on_foot := false


func _init() -> void:
	custom_minimum_size = Vector2(36, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Updates the drawing (redraws only when something changed).
func show_hull(ratio: float, on_foot: bool) -> void:
	if is_equal_approx(ratio, _ratio) and on_foot == _on_foot:
		return
	_ratio = ratio
	_on_foot = on_foot
	queue_redraw()


## Colour for a hull `ratio` (0..1).
static func color_of(ratio: float) -> Color:
	if ratio < TankPanel.LOW_HULL:
		return HudTheme.WARNING
	return HudTheme.ACCENT if ratio < DAMAGED else HudTheme.PHOSPHOR


func _draw() -> void:
	var color := color_of(_ratio)
	var c := size * 0.5
	var level := size.y * (1.0 - _ratio)
	for y in range(int(level), int(size.y), 3):
		draw_rect(Rect2(8, y, size.x - 16, 1), Color(color, 0.28))
	if _on_foot:
		draw_arc(c + Vector2(0, -9), 5.0, 0.0, TAU, 14, color, 1.5)
		draw_polyline(PackedVector2Array([c + Vector2(-8, 14), c + Vector2(-5, -2), c + Vector2(5, -2), c + Vector2(8, 14)]), color, 1.5)
		return
	# Hull, nose up.
	draw_polyline(PackedVector2Array([c + Vector2(-5, -15), c + Vector2(5, -15), c + Vector2(10, -6),
		c + Vector2(10, 14), c + Vector2(-10, 14), c + Vector2(-10, -6), c + Vector2(-5, -15)]), color, 1.5)
	# Hover pods.
	for x in [-16.0, 12.0]:
		draw_rect(Rect2(c + Vector2(x, -7), Vector2(4, 18)), color, false, 1.0)
	# Turret and gun.
	draw_arc(c + Vector2(0, 3), 5.0, 0.0, TAU, 14, color, 1.5)
	draw_line(c + Vector2(0, -2), c + Vector2(0, -17), color, 2.0)
