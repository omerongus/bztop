@tool
extends McpTestSuite
## HoverMotor movement model: convergence, clamping, glide and boost.

const DT := 1.0 / 60.0

var motor: HoverMotor
var stats: UnitStats


func suite_name() -> String:
	return "hover_motor"


func setup() -> void:
	stats = UnitStats.new()
	motor = track(HoverMotor.new()) as HoverMotor
	motor.stats = stats


func _simulate(v: Vector2, dir: Vector2, boost: bool, seconds: float) -> Vector2:
	for i in int(seconds / DT):
		v = motor.step(v, dir, boost, DT)
	return v


func test_accelerates_toward_max_speed() -> void:
	var v := _simulate(Vector2.ZERO, Vector2.RIGHT, false, 2.0)
	assert_true(is_equal_approx(v.length(), stats.max_speed), "reaches max speed, got %s" % v)
	assert_true(v.normalized().is_equal_approx(Vector2.RIGHT), "moves in input direction")


func test_never_exceeds_max_speed() -> void:
	var v := Vector2.ZERO
	for i in 600:
		v = motor.step(v, Vector2(1, 1), false, DT)
		assert_false(v.length() > stats.max_speed + 0.01, "speed clamped at frame %d" % i)


func test_diagonal_input_not_faster() -> void:
	var v := _simulate(Vector2.ZERO, Vector2(1, 1), false, 2.0)
	assert_true(v.length() <= stats.max_speed + 0.01, "diagonal limited to max speed")


func test_boost_raises_top_speed() -> void:
	var v := _simulate(Vector2.ZERO, Vector2.UP, true, 3.0)
	assert_true(is_equal_approx(v.length(), stats.max_speed * stats.boost_multiplier), "boost top speed")


func test_glides_and_decays_without_input() -> void:
	var v0 := Vector2(stats.max_speed, 0)
	var v1 := motor.step(v0, Vector2.ZERO, false, DT)
	assert_true(v1.length() < v0.length(), "slows down without input")
	assert_gt(v1.length(), v0.length() * 0.9, "but keeps momentum (glide)")
	var v_late := _simulate(v0, Vector2.ZERO, false, 10.0)
	assert_true(v_late.length() < 1.0, "eventually stops")


func test_reversal_keeps_momentum() -> void:
	var v := Vector2(stats.max_speed, 0)
	v = motor.step(v, Vector2.LEFT, false, DT)
	assert_gt(v.x, 0.0, "cannot reverse instantly")


func test_no_stats_is_noop() -> void:
	motor.stats = null
	var v := Vector2(10, 20)
	assert_eq(motor.step(v, Vector2.RIGHT, true, DT), v)
