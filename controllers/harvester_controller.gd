class_name HarvesterController
extends UnitAIController
## Harvester AI: find scrap → drive over it → when full (or nothing left),
## carry it home and unload at the nearest Foundry or Scrap Silo → repeat.
## Runs home when shot at while working. Pieces are "claimed" so harvesters
## spread out.
##
## Orders: Move = drive there, then harvest from that spot (nearest scrap
## first); Hold = park until the next order; Follow = escort the leader
## (not working); Return = unload at the Foundry, then work. Attack orders
## are ignored (unarmed).

## Harvester state id -> script.
const HARVEST_STATES := {
	&"seek": preload("res://ai/states/harvester/seek_state.gd"),
	&"return_cargo": preload("res://ai/states/harvester/return_cargo_state.gd"),
	&"parked": preload("res://ai/states/harvester/parked_state.gd"),
	&"move": preload("res://ai/states/move_state.gd"),
}

## Seconds a piece it could not get to is left alone.
const SKIP_SECONDS := 30.0

## The scrap piece this harvester is heading for (claimed by it), or null.
var scrap_target: ScrapPickup
## Pieces it could not get to -> physics frame when it may try them again.
var _skipped := {}


func _state_scripts() -> Dictionary:
	return HARVEST_STATES


func _initial_state() -> StringName:
	return &"seek"


func after_move_state() -> StringName:
	return &"seek"  # back to work, starting from the new spot


func guard_state() -> StringName:
	return &"parked"


func order_attack(_enemy: Node2D) -> void:
	pass  # unarmed: keep doing what we were doing


func order_return() -> void:
	_clear_order_state()
	machine.transition_to(&"return_cargo")


func cargo() -> CargoComponent:
	return unit.cargo


## Where this harvester unloads: the nearest Foundry or Silo that accepts
## scrap now, else the nearest one that will (a packed Foundry: wait there).
## Null when the team has none.
func home_drop_off() -> DropOff:
	var drop := DropOff.nearest(unit.get_tree(), unit.team, unit.global_position)
	return drop if drop else DropOff.nearest(unit.get_tree(), unit.team, unit.global_position, true)


## Claims the nearest piece nobody else is heading for that still fits in the cargo.
func claim_nearest_scrap() -> ScrapPickup:
	release_scrap()
	var best: ScrapPickup = null
	var best_dist := INF
	var room := cargo().free_space()
	for node in unit.get_tree().get_nodes_in_group(ScrapPickup.GROUP):
		var piece := node as ScrapPickup
		if piece == null or not piece.is_available_for(self) or piece.value > room \
				or _skipped.get(piece.get_instance_id(), 0) > Engine.get_physics_frames():
			continue
		var dist := unit.global_position.distance_squared_to(piece.global_position)
		if dist < best_dist:
			best = piece
			best_dist = dist
	if best:
		best.claimed_by = self
	scrap_target = best
	return best


## Leaves the claimed piece alone for a while: there is no way to it now.
func skip_scrap() -> void:
	if is_instance_valid(scrap_target):
		_skipped[scrap_target.get_instance_id()] = Engine.get_physics_frames() \
			+ roundi(SKIP_SECONDS * Engine.physics_ticks_per_second)
	release_scrap()


func release_scrap() -> void:
	if is_instance_valid(scrap_target) and scrap_target.claimed_by == self:
		scrap_target.claimed_by = null
	scrap_target = null


func _on_damaged(amount: float, source: Node) -> void:
	super(amount, source)
	# Flee home with whatever we carry, but only while working on our own:
	# an explicit move/hold/follow order from the player is respected.
	if machine and machine.current_id == &"seek":
		machine.transition_to(&"return_cargo")


func _exit_tree() -> void:
	release_scrap()
