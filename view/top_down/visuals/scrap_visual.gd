class_name ScrapVisual
extends Node2D
## Top-down scrap piece: a small beige shard at a random angle.

const SHAPE := [Vector2(-7, -4), Vector2(2, -8), Vector2(8, 0), Vector2(1, 7), Vector2(-6, 4)]


## Seconds until the next fog check (scrap doesn't move: no need every frame).
var _check := 0.0


func _ready() -> void:
	rotation = randf() * TAU


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		visible = Visibility.player_sees(get_tree(), get_parent().global_position)  # fog of war


func _draw() -> void:
	var c := Color(0.75, 0.7, 0.55)
	var pts := PackedVector2Array(SHAPE)
	draw_colored_polygon(pts, c.darkened(0.3))
	pts.append(pts[0])
	draw_polyline(pts, c, 1.5)
