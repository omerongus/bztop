@tool
class_name Vision
## Pure geometry for AI perception (no physics), so it is easy to test.
## Line of sight against walls is checked separately by the caller.


## True when `point` is inside the viewer's perception:
## - always inside `awareness_radius` (the unit "hears" very close enemies),
## - otherwise within `sight_range` AND inside the view cone of
##   `view_angle_deg` centred on `facing` (radians). 360° = sees all around.
static func in_view(origin: Vector2, facing: float, point: Vector2,
		sight_range: float, view_angle_deg: float, awareness_radius: float) -> bool:
	var offset := point - origin
	var distance := offset.length()
	if distance <= awareness_radius:
		return true
	if distance > sight_range:
		return false
	if view_angle_deg >= 360.0:
		return true
	return absf(angle_difference(facing, offset.angle())) <= deg_to_rad(view_angle_deg) * 0.5
