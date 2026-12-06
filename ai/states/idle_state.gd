extends AIState
## No target: carry on with an interrupted SWEEP move, or drift back home
## and sweep the turret to look around.

## Pixels from home that count as "at home" (no need to move back).
const HOME_TOLERANCE := 80.0


func physics_update(delta: float) -> void:
	if ai.has_target():
		machine.transition_to(&"chase")
		return
	if ai.resume_move():
		return
	if ai.unit.global_position.distance_to(ai.home) > HOME_TOLERANCE:
		ai.move_dir = (ai.navigate_to(ai.home) + ai.separation()).limit_length(1.0)
	elif not ai.holds_position():
		ai.move_dir = ai.separation() * 0.5  # spread out at the rally point
	ai.scan(delta)
