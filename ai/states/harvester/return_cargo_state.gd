extends AIState
## Drive to the nearest friendly Foundry or Silo and unload, then go back to seeking.


func enter() -> void:
	(ai as HarvesterController).release_scrap()


func physics_update(_delta: float) -> void:
	var harvester := ai as HarvesterController
	var drop := harvester.home_drop_off()
	if drop == null:
		return  # no base left: nowhere to unload
	if ai.unit.global_position.distance_to(drop.global_position) <= drop.radius:
		if drop.enabled:
			drop.accept(harvester.cargo())
			machine.transition_to(&"seek")
		return  # e.g. the Foundry is still packed: wait next to it
	ai.move_dir = (ai.navigate_to(drop.global_position, true) + ai.separation() * 0.5).limit_length(1.0)
