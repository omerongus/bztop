class_name Explosion
extends Node2D
## Placeholder burst: a flash plus an expanding, fading ring.

## Final ring radius in px.
var radius := 20.0
## Ring color.
var color := Color.ORANGE
## Lifetime in seconds.
var duration := 0.3
## Seconds since the explosion started.
var _t := 0.0


static func spawn(tree: SceneTree, pos: Vector2, p_radius: float, p_color: Color, p_duration := 0.3) -> Explosion:
	var layer := SpawnLayers.projectiles(tree)
	if layer == null:
		return null
	var e := Explosion.new()
	e.radius = p_radius
	e.color = p_color
	e.duration = p_duration
	e.global_position = pos
	e.z_index = 2  # over units
	layer.add_child(e)
	return e


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var c := color
	c.a = 1.0 - k
	if k < 0.35:
		draw_circle(Vector2.ZERO, radius * (0.4 + k), Color(1, 1, 1, 1.0 - k * 2.0))
	draw_arc(Vector2.ZERO, radius * lerpf(0.3, 1.0, k), 0.0, TAU, 24, c, 3.0)
