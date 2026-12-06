extends AIState
## Carrying out a MoveOrder (see MoveMode), then switching to the
## controller's after_move_state() (guard the spot, or go back to work for
## Harvesters).
##  RUSH:  boost along the fastest route; shoot at visible enemies on the way
##         but never stop for them.
##  SWEEP: normal speed along the shortest route; a visible enemy starts a
##         fight (chase/attack, leashed to where it began), and the combat
##         states resume the move once it's over (UnitAIController.resume_move).

## Pixels from the goal that count as "arrived".
const ARRIVE_DISTANCE := 40.0
## SWEEP stops for enemies within this fraction of the leash radius (farther
## ones would be dropped by the chase at once); it shoots at the others.
const ENGAGE_LEASH_FRACTION := 0.9
## RUSH stops boosting this close (px) to the goal, so it doesn't overshoot.
const BRAKE_DISTANCE := 220.0


func physics_update(_delta: float) -> void:
	var pos := ai.unit.global_position
	if pos.distance_to(ai.move_goal) <= ARRIVE_DISTANCE:
		ai.move_active = false
		ai.home = ai.move_goal
		machine.transition_to(ai.after_move_state())
		return
	var rush := ai.move_mode == MoveMode.Id.RUSH
	if not rush and ai.has_target() and ai.target_visible \
			and ai.distance_to_target() <= ai.profile.leash_radius * ENGAGE_LEASH_FRACTION:
		ai.home = pos  # fight here, then carry on
		machine.transition_to(&"chase")
		return
	ai.move_dir = (ai.navigate_to(ai.move_goal, rush) + ai.separation() * 0.5).limit_length(1.0)
	ai.boost = rush and pos.distance_to(ai.move_goal) > BRAKE_DISTANCE
	if ai.has_target() and ai.target_visible:
		ai.aim_at_target()
		ai.fire_if_aimed()
	else:
		ai.aim_point = ai.move_goal
