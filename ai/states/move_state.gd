extends AIState
## Carrying out a MoveOrder: drive to ai.move_goal without stopping to fight
## (but shoot at visible enemies on the way), then switch to the controller's
## after_move_state() (guard the spot, or go back to work for Harvesters).

## Pixels from the goal that count as "arrived".
const ARRIVE_DISTANCE := 40.0


func physics_update(_delta: float) -> void:
	var pos := ai.unit.global_position
	if pos.distance_to(ai.move_goal) <= ARRIVE_DISTANCE:
		ai.home = ai.move_goal
		machine.transition_to(ai.after_move_state())
		return
	ai.move_dir = (ai.navigate_to(ai.move_goal) + ai.separation() * 0.5).limit_length(1.0)
	if ai.has_target() and ai.target_visible:
		ai.aim_at_target()
		ai.fire_if_aimed()
	else:
		ai.aim_point = ai.move_goal
