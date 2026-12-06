@tool
extends McpTestSuite
## AimMath.intercept_point: target leading.

const SPEED := 900.0


func suite_name() -> String:
	return "aim_math"


func test_stationary_target_aims_directly() -> void:
	var p := AimMath.intercept_point(Vector2.ZERO, Vector2(500, 0), Vector2.ZERO, SPEED)
	assert_true(p.is_equal_approx(Vector2(500, 0)))


func test_moving_target_is_met_by_projectile() -> void:
	var origin := Vector2(10, -20)
	var target := Vector2(600, 100)
	var vel := Vector2(0, 250)
	var p := AimMath.intercept_point(origin, target, vel, SPEED)
	# Time for the target to reach p equals time for the shot to reach p.
	var t_target := (p - target).length() / vel.length()
	var t_shot := (p - origin).length() / SPEED
	assert_true(absf(t_target - t_shot) < 0.001, "times match: %f vs %f" % [t_target, t_shot])
	assert_gt(p.y, target.y, "aims ahead of the target")


func test_unreachable_target_falls_back() -> void:
	# Target running directly away faster than the projectile.
	var p := AimMath.intercept_point(Vector2.ZERO, Vector2(500, 0), Vector2(2000, 0), SPEED)
	assert_true(p.is_equal_approx(Vector2(500, 0)))


func test_target_approaching() -> void:
	var p := AimMath.intercept_point(Vector2.ZERO, Vector2(900, 0), Vector2(-900, 0), SPEED)
	assert_true(p.is_equal_approx(Vector2(450, 0)), "meets halfway, got %s" % p)
