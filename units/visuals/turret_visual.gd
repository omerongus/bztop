extends Node2D
## Placeholder turret drawing: a disc plus a barrel toward +X.


func _draw() -> void:
	var unit := get_parent() as Unit
	var color := Team.color_of(unit.team) if unit else Color.WHITE
	draw_rect(Rect2(Vector2(0, -3), Vector2(26, 6)), color.lightened(0.3))
	draw_circle(Vector2.ZERO, 8.0, color.lightened(0.1))
