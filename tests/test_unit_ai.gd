@tool
extends McpTestSuite
## UnitAIController: a unit held by something on its way goes around it.

const DELTA := 1.0 / 60.0

var ai: UnitAIController
var unit: Unit


func suite_name() -> String:
	return "unit_ai"


func setup() -> void:
	unit = (load("res://units/tank.tscn") as PackedScene).instantiate() as Unit
	(Engine.get_main_loop() as SceneTree).root.add_child(unit)
	ai = track(UnitAIController.new()) as UnitAIController
	ai.profile = AIProfile.new()
	ai.unit = unit


func teardown() -> void:
	unit.free()


## The directions it takes in `seconds` when it wants to go right; `speed` in px/s.
func _drive(seconds: float, speed: float) -> Array[Vector2]:
	var taken: Array[Vector2] = []
	for i in roundi(seconds / DELTA):
		taken.append(ai._around_blocker(Vector2.RIGHT, DELTA))
		unit.global_position.x += speed * DELTA
	return taken


## Issue #79: Harvesters pushed against a parked Sentry for ever.
func test_a_held_unit_goes_sideways_to_one_side_and_then_the_other() -> void:
	var taken := _drive(6.0, 0.0)
	assert_eq(taken[0], Vector2.RIGHT, "straight at first")
	assert_true(taken.any(func(d: Vector2): return d.y > 0.9), "one side")
	assert_true(taken.any(func(d: Vector2): return d.y < -0.9), "the other side")


func test_a_slow_unit_keeps_its_way() -> void:
	for dir in _drive(6.0, 25.0):
		assert_eq(dir, Vector2.RIGHT)
