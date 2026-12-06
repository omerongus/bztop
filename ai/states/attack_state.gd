extends AIState
## Circle-strafe around the target at a preferred distance, leading shots.

const STUCK_SPEED := 60.0
const RANGE_BAND := 60.0

var strafe_sign := 1.0
var strafe_timer := 0.0


func enter() -> void:
	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_reset_strafe_timer()


func physics_update(delta: float) -> void:
	if not ai.has_target():
		machine.transition_to(&"idle")
		return
	if ai.should_retreat():
		machine.transition_to(&"retreat")
		return
	var target_pos := ai.target.global_position
	var distance := ai.distance_to_target()
	if distance > ai.profile.attack_range * 1.2 or not ai.has_line_of_sight(target_pos):
		machine.transition_to(&"chase")
		return

	strafe_timer -= delta
	var blocked := ai.unit.get_slide_collision_count() > 0 and ai.unit.velocity.length() < STUCK_SPEED
	if strafe_timer <= 0.0 or (blocked and strafe_timer < ai.profile.strafe_interval_min * 0.5):
		strafe_sign = -strafe_sign
		_reset_strafe_timer()

	var to_target := (target_pos - ai.unit.global_position).normalized()
	var radial := 0.0
	if distance > ai.profile.preferred_distance + RANGE_BAND:
		radial = 1.0
	elif distance < ai.profile.min_distance:
		radial = -1.0
	elif distance < ai.profile.preferred_distance - RANGE_BAND:
		radial = -0.5
	ai.move_dir = (to_target.orthogonal() * strafe_sign + to_target * radial + ai.separation()).limit_length(1.0)
	ai.aim_at_target()
	ai.fire_if_aimed()


func _reset_strafe_timer() -> void:
	strafe_timer = randf_range(ai.profile.strafe_interval_min, ai.profile.strafe_interval_max)
