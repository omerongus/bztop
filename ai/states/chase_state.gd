extends AIState
## Close in on the target along the navigation path.


func physics_update(_delta: float) -> void:
	if not ai.has_target():
		machine.transition_to(&"idle")
		return
	if ai.should_retreat():
		machine.transition_to(&"retreat")
		return
	var target_pos := ai.target.global_position
	if ai.distance_to_target() <= ai.profile.attack_range and ai.has_line_of_sight(target_pos):
		machine.transition_to(&"attack")
		return
	ai.move_dir = (ai.navigate_to(target_pos) + ai.separation()).limit_length(1.0)
	ai.aim_point = target_pos  # pre-aim the turret
