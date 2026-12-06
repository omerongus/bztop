extends AIState
## Circle-strafe around a visible target at a preferred distance, leading shots.
## A vehicle attacking a pilot on foot drives straight over it instead.

## Below this speed (px/s) while touching a wall, the unit counts as blocked
## and flips its strafing direction early.
const STUCK_SPEED := 60.0
## Tolerance (px) around profile.preferred_distance before moving in or out.
const RANGE_BAND := 60.0

## +1 or -1: which way the unit is circling the target.
var strafe_sign := 1.0
## Countdown until the next strafing direction flip.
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
	var distance := ai.distance_to_target()
	if not ai.target_visible or distance > ai.profile.attack_range * 1.2:
		machine.transition_to(&"chase")
		return

	if ai.holds_position():
		ai.aim_at_target()
		ai.fire_if_aimed()
		return

	if _can_run_over():
		ai.move_dir = (ai.target_position() - ai.unit.global_position).normalized()
		ai.boost = true
		ai.aim_at_target()
		ai.fire_if_aimed()
		return
	ai.boost = false
	strafe_timer -= delta
	var blocked := ai.unit.get_slide_collision_count() > 0 and ai.unit.velocity.length() < STUCK_SPEED
	if strafe_timer <= 0.0 or (blocked and strafe_timer < ai.profile.strafe_interval_min * 0.5):
		strafe_sign = -strafe_sign
		_reset_strafe_timer()

	var to_target := (ai.target_position() - ai.unit.global_position).normalized()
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


func exit() -> void:
	ai.boost = false


func _can_run_over() -> bool:
	var pilot := ai.target as Unit
	return pilot != null and pilot.stats.on_foot and ai.unit.is_mobile() and not ai.unit.stats.on_foot


func _reset_strafe_timer() -> void:
	strafe_timer = randf_range(ai.profile.strafe_interval_min, ai.profile.strafe_interval_max)
