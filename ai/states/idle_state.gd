extends AIState
## No target: drift back to the home position and wait.

const HOME_TOLERANCE := 80.0


func physics_update(_delta: float) -> void:
	if ai.has_target():
		machine.transition_to(&"chase")
		return
	if ai.unit.global_position.distance_to(ai.home) > HOME_TOLERANCE:
		ai.move_dir = ai.navigate_to(ai.home)
