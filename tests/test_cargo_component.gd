@tool
extends McpTestSuite
## CargoComponent: capacity, whole-piece pickups, unloading.

var cargo: CargoComponent


func suite_name() -> String:
	return "cargo"


func setup() -> void:
	cargo = track(CargoComponent.new()) as CargoComponent
	cargo.capacity = 12


func test_collects_until_full() -> void:
	assert_true(cargo.try_collect(5, Team.Id.BLUE))
	assert_true(cargo.try_collect(5, Team.Id.BLUE))
	assert_eq(cargo.amount, 10)
	assert_false(cargo.try_collect(5, Team.Id.BLUE), "piece does not fit in the remaining 2")
	assert_eq(cargo.amount, 10)
	assert_eq(cargo.free_space(), 2)


func test_is_full() -> void:
	cargo.capacity = 10
	cargo.try_collect(5, Team.Id.BLUE)
	assert_false(cargo.is_full())
	cargo.try_collect(5, Team.Id.BLUE)
	assert_true(cargo.is_full())


func test_unload_returns_and_empties() -> void:
	cargo.try_collect(5, Team.Id.BLUE)
	assert_eq(cargo.unload(), 5)
	assert_eq(cargo.amount, 0)
	assert_eq(cargo.unload(), 0)


func test_direct_deposit_never_full_and_needs_economy() -> void:
	cargo.direct_deposit = true
	assert_false(cargo.is_full())
	assert_false(cargo.try_collect(5, Team.Id.BLUE), "no Economy in the tree: nothing banked")
	assert_eq(cargo.amount, 0, "direct deposit never carries")
