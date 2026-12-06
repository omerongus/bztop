@tool
extends McpTestSuite
## Vision.in_view: range, view cone, awareness radius.

const RANGE := 700.0
const ANGLE := 120.0
const AWARE := 150.0


func suite_name() -> String:
	return "vision"


func _sees(point: Vector2, facing := 0.0, angle := ANGLE) -> bool:
	return Vision.in_view(Vector2.ZERO, facing, point, RANGE, angle, AWARE)


func test_sees_ahead_in_range() -> void:
	assert_true(_sees(Vector2(500, 0)))


func test_blind_beyond_range() -> void:
	assert_false(_sees(Vector2(800, 0)))


func test_blind_outside_cone() -> void:
	assert_false(_sees(Vector2(-500, 0)), "directly behind")
	assert_false(_sees(Vector2(300, 600).normalized() * 500.0), "~63° off axis with a 120° cone")


func test_cone_edges() -> void:
	assert_true(_sees(Vector2.from_angle(deg_to_rad(59.0)) * 500.0), "just inside 60° half-angle")
	assert_false(_sees(Vector2.from_angle(deg_to_rad(61.0)) * 500.0), "just outside")


func test_cone_follows_facing() -> void:
	assert_true(_sees(Vector2(-500, 0), PI), "facing left sees left")
	assert_false(_sees(Vector2(500, 0), PI), "facing left is blind to the right")


func test_awareness_radius_sees_behind() -> void:
	assert_true(_sees(Vector2(-100, 0)), "close enemy behind is noticed")


func test_full_circle_view() -> void:
	assert_true(_sees(Vector2(-500, 0), 0.0, 360.0))
