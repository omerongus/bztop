@tool
extends McpTestSuite
## AmmoComponent: consumption, insufficient ammo, regeneration clamp.

var ammo: AmmoComponent


func suite_name() -> String:
	return "ammo"


func setup() -> void:
	ammo = track(AmmoComponent.new()) as AmmoComponent
	ammo.setup(50.0, 10.0)


func test_consume() -> void:
	assert_true(ammo.try_consume(20.0))
	assert_eq(ammo.current, 30.0)


func test_insufficient_ammo_fails_without_change() -> void:
	ammo.try_consume(45.0)
	assert_false(ammo.try_consume(10.0))
	assert_eq(ammo.current, 5.0)


func test_regen_clamped_to_max() -> void:
	ammo.try_consume(5.0)
	ammo.regenerate(0.25)
	assert_eq(ammo.current, 47.5)
	ammo.regenerate(10.0)
	assert_eq(ammo.current, 50.0)
