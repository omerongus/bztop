extends AIState
## Drive to the claimed scrap piece; claim a new one when it's gone.
## Go home when full, or when there is nothing left to pick up.

## Within this distance (px) of the piece, slow down so we don't overshoot it.
const ARRIVE_SLOWDOWN_DISTANCE := 90.0
## Never slow below this fraction of full speed while arriving.
const MIN_ARRIVE_SPEED := 0.35


func physics_update(_delta: float) -> void:
	var harvester := ai as HarvesterController
	var cargo := harvester.cargo()
	if cargo.is_full():
		machine.transition_to(&"return_cargo")
		return
	var piece := harvester.scrap_target
	if not is_instance_valid(piece) or not piece.is_available_for(harvester):
		piece = harvester.claim_nearest_scrap()
	if piece == null:
		if cargo.amount > 0:
			machine.transition_to(&"return_cargo")
		else:
			_wait_at_home(harvester)
		return
	var distance := ai.unit.global_position.distance_to(piece.global_position)
	var speed := clampf(distance / ARRIVE_SLOWDOWN_DISTANCE, MIN_ARRIVE_SPEED, 1.0)
	ai.move_dir = ((ai.navigate_to(piece.global_position) + ai.separation() * 0.5).limit_length(1.0)) * speed


func _wait_at_home(harvester: HarvesterController) -> void:
	var foundry := harvester.home_foundry()
	if foundry and ai.unit.global_position.distance_to(foundry.global_position) > foundry.deposit_radius * 1.5:
		ai.move_dir = ai.navigate_to(foundry.global_position)
