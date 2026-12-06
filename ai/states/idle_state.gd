extends AIState
## No target: drift back home and sweep the turret to look around.

## Pixels from home that count as "at home" (no need to move back).
const HOME_TOLERANCE := 80.0


func physics_update(delta: float) -> void:
	if ai.has_target():
		machine.transition_to(&"chase")
		return
	if ai.unit.global_position.distance_to(ai.home) > HOME_TOLERANCE:
		ai.move_dir = ai.navigate_to(ai.home)
	ai.scan(delta)
