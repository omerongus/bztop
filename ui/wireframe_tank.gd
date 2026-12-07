class_name WireframeTank
extends Control
## A hovertank turning on a grid, drawn as a vector-display wireframe (the
## main menu's briefing screen). Purely decorative.

## Radians per second.
const SPIN := 0.5
## How far the camera looks down, radians.
const PITCH := 0.45
## Camera distance in model units (perspective).
const DISTANCE := 11.0

var _angle := 0.6


func _init() -> void:
	custom_minimum_size = Vector2(0, 150)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_angle += delta * SPIN
	queue_redraw()


func _draw() -> void:
	var grid := Color(HudTheme.PHOSPHOR, 0.18)
	for i in range(-4, 5):
		_line(Vector3(i, -1.1, -4), Vector3(i, -1.1, 4), grid)
		_line(Vector3(-4, -1.1, i), Vector3(4, -1.1, i), grid)
	var hull := HudTheme.PHOSPHOR
	# Hull: a wedge, nose toward +x.
	_prism([Vector2(-2.4, -1.2), Vector2(1.4, -1.2), Vector2(2.8, 0.0), Vector2(1.4, 1.2), Vector2(-2.4, 1.2)], -0.5, 0.1, hull)
	# Hover pods.
	for z in [-1.9, 1.5]:
		_prism([Vector2(-2.0, z), Vector2(1.6, z), Vector2(1.6, z + 0.4), Vector2(-2.0, z + 0.4)], -0.8, -0.2, Color(hull, 0.7))
	# Turret and gun.
	_prism([Vector2(-1.2, -0.7), Vector2(0.4, -0.5), Vector2(0.4, 0.5), Vector2(-1.2, 0.7)], 0.1, 0.8, HudTheme.ACCENT)
	_line(Vector3(0.4, 0.5, 0), Vector3(3.4, 0.5, 0), HudTheme.ACCENT)
	_line(Vector3(-0.9, 0.8, 0.4), Vector3(-0.9, 1.9, 0.4), Color(HudTheme.ACCENT, 0.7))  # antenna


## Edges of the outline `points` (x, z) extruded from `low` to `high`.
func _prism(points: Array, low: float, high: float, color: Color) -> void:
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		_line(Vector3(a.x, low, a.y), Vector3(b.x, low, b.y), color)
		_line(Vector3(a.x, high, a.y), Vector3(b.x, high, b.y), color)
		_line(Vector3(a.x, low, a.y), Vector3(a.x, high, a.y), color)


func _line(a: Vector3, b: Vector3, color: Color) -> void:
	draw_line(_project(a), _project(b), color, 1.2, true)


func _project(point: Vector3) -> Vector2:
	var p := point.rotated(Vector3.UP, _angle).rotated(Vector3.RIGHT, PITCH)
	var scale_px := minf(size.x / 8.5, size.y / 4.6) * DISTANCE / (DISTANCE - p.z)
	return size * 0.5 + Vector2(p.x, -p.y) * scale_px
