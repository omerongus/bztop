extends Node2D
## Placeholder hull drawing, tinted by the owning unit's team.


func _draw() -> void:
	var unit := get_parent() as Unit
	var color := Team.color_of(unit.team) if unit else Color.WHITE
	var r: float = unit.stats.radius if unit and unit.stats else 18.0
	# Wedge pointing toward +X (forward).
	var pts := PackedVector2Array([
		Vector2(r * 1.2, 0), Vector2(-r * 0.6, -r), Vector2(-r, -r * 0.6),
		Vector2(-r, r * 0.6), Vector2(-r * 0.6, r),
	])
	draw_colored_polygon(pts, color.darkened(0.3))
	pts.append(pts[0])
	draw_polyline(pts, color, 2.0)
