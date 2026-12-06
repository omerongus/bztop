extends AIState
## Move toward the target along the navigation path. If the target is out of
## sight, go to its last known position and look around there.

## Pixels from the last known position that count as "arrived".
const ARRIVE_DISTANCE := 40.0


func physics_update(delta: float) -> void:
	if not ai.has_target():
		machine.transition_to(&"idle")
		return
	if ai.should_retreat():
		machine.transition_to(&"retreat")
		return
	if ai.beyond_leash():
		ai.forget_target()  # don't get lured away from the guard point / leader
		machine.transition_to(&"idle")
		return
	if ai.target_visible and ai.distance_to_target() <= ai.profile.attack_range:
		machine.transition_to(&"attack")
		return
	var goal := ai.target_position()
	if ai.holds_position():
		ai.aim_point = goal  # can't chase: keep watching where the target went
		return
	if not ai.target_visible and ai.unit.global_position.distance_to(goal) <= ARRIVE_DISTANCE:
		ai.scan(delta)  # searched the spot: look around until memory runs out
		return
	ai.move_dir = (ai.navigate_to(goal) + ai.separation()).limit_length(1.0)
	ai.aim_point = goal  # point the turret (and view cone) where we expect the target
