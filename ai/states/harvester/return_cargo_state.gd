extends AIState
## Drive to the nearest friendly Foundry and unload, then go back to seeking.


func enter() -> void:
	(ai as HarvesterController).release_scrap()


func physics_update(_delta: float) -> void:
	var harvester := ai as HarvesterController
	var foundry := harvester.home_foundry()
	if foundry == null:
		return  # no base left: nowhere to unload
	if ai.unit.global_position.distance_to(foundry.global_position) <= foundry.deposit_radius:
		foundry.accept_cargo(harvester.cargo())
		machine.transition_to(&"seek")
		return
	ai.move_dir = (ai.navigate_to(foundry.global_position) + ai.separation() * 0.5).limit_length(1.0)
