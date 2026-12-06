extends Node2D
## Small bar above a unit; hidden while at full health.

## Bar size in px.
const SIZE := Vector2(36, 4)

## Health component of the parent unit.
var health: HealthComponent


func _ready() -> void:
	health = HealthComponent.of(get_parent())
	if health:
		health.damaged.connect(func(_a, _s): queue_redraw())
		health.healed.connect(func(_a): queue_redraw())


func _draw() -> void:
	if health == null or health.ratio() >= 1.0:
		return
	var origin := Vector2(-SIZE.x * 0.5, 0)
	draw_rect(Rect2(origin, SIZE), Color(0, 0, 0, 0.6))
	var r := health.ratio()
	var fill := Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), r)
	draw_rect(Rect2(origin, Vector2(SIZE.x * r, SIZE.y)), fill)
