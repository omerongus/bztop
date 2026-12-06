extends AIState
## Artillery firing: stand still and shell the target; back off when it gets
## inside the gun's minimum range; chase again when it gets out of reach.


func physics_update(_delta: float) -> void:
	if not ai.has_target():
		machine.transition_to(&"idle")
		return
	if ai.should_retreat():
		machine.transition_to(&"retreat")
		return
	var distance := ai.distance_to_target()
	if not ai.target_visible or distance > ai.profile.attack_range * 1.1:
		machine.transition_to(&"chase")
		return
	var artillery := ai as ArtilleryController
	if distance < maxf(ai.profile.min_distance, artillery.min_range()) and not ai.holds_position():
		var away := (ai.unit.global_position - ai.target_position()).normalized()
		ai.move_dir = (away + ai.separation()).limit_length(1.0)
	ai.aim_at_target()
	ai.fire_if_aimed()
