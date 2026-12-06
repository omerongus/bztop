class_name HarvesterController
extends UnitAIController
## Harvester AI: find scrap → drive over it → when full (or nothing left),
## carry it home and unload at the nearest Foundry → repeat.
## Runs home when shot at. Pieces are "claimed" so harvesters spread out.

## Harvester state id -> script.
const HARVEST_STATES := {
	&"seek": preload("res://ai/states/harvester/seek_state.gd"),
	&"return_cargo": preload("res://ai/states/harvester/return_cargo_state.gd"),
}

## The scrap piece this harvester is heading for (claimed by it), or null.
var scrap_target: ScrapPickup


func _state_scripts() -> Dictionary:
	return HARVEST_STATES


func _initial_state() -> StringName:
	return &"seek"


## Harvesters run their own economy loop and ignore unit orders (MVP).
func accepts_orders() -> bool:
	return false


func cargo() -> CargoComponent:
	return unit.cargo


## The Foundry this harvester unloads at, or null if its team has none left.
func home_foundry() -> Foundry:
	return Foundry.nearest(unit.get_tree(), unit.team, unit.global_position)


## Claims the nearest piece nobody else is heading for that still fits in the cargo.
func claim_nearest_scrap() -> ScrapPickup:
	release_scrap()
	var best: ScrapPickup = null
	var best_dist := INF
	var room := cargo().free_space()
	for node in unit.get_tree().get_nodes_in_group(ScrapPickup.GROUP):
		var piece := node as ScrapPickup
		if piece == null or not piece.is_available_for(self) or piece.value > room:
			continue
		var dist := unit.global_position.distance_squared_to(piece.global_position)
		if dist < best_dist:
			best = piece
			best_dist = dist
	if best:
		best.claimed_by = self
	scrap_target = best
	return best


func release_scrap() -> void:
	if is_instance_valid(scrap_target) and scrap_target.claimed_by == self:
		scrap_target.claimed_by = null
	scrap_target = null


func _on_damaged(amount: float, source: Node) -> void:
	super(amount, source)
	if machine and machine.current_id != &"return_cargo":
		machine.transition_to(&"return_cargo")  # flee home with whatever we carry


func _exit_tree() -> void:
	release_scrap()
