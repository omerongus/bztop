@tool
extends McpTestSuite
## ScrapField defaults: scrap is a finite resource.


func suite_name() -> String:
	return "scrap_field"


func test_does_not_regrow_by_default() -> void:
	var field := track(ScrapField.new()) as ScrapField
	assert_eq(field.regrow_interval, 0.0, "finite scrap: no regrowth unless a map opts in")


## Issue #79: a Harvester that unloads on top of a piece stayed there for ever.
func test_a_full_unit_gets_the_piece_it_stands_on_once_it_has_room() -> void:
	var piece := track(ScrapPickup.new()) as ScrapPickup
	var unit := track(Unit.new()) as Unit
	var cargo := CargoComponent.new()
	cargo.name = "Cargo"
	cargo.capacity = 30
	cargo.amount = 30
	unit.add_child(cargo)
	piece._on_body_entered(unit)
	piece._physics_process(0.1)
	assert_eq(cargo.amount, 30, "no room")
	cargo.unload()
	piece._physics_process(0.1)
	assert_eq(cargo.amount, piece.value)
	piece._physics_process(0.1)
	assert_eq(cargo.amount, piece.value, "only once")
