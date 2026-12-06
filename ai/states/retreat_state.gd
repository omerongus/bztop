extends AIState
## Low health: boost away from the target (toward home when that helps) while
## still shooting back. Happens at most once per life.

## Seconds left before the retreat ends.
var timer := 0.0


func enter() -> void:
	timer = ai.profile.retreat_duration
	ai.has_retreated = true


func physics_update(delta: float) -> void:
	timer -= delta
	if timer <= 0.0 or not ai.has_target():
		machine.transition_to(&"idle")
		return
	var pos := ai.unit.global_position
	var threat := ai.target_position()
	var away := (pos - threat).normalized()
	var home_is_safer := ai.home.distance_to(threat) > pos.distance_to(threat)
	var dir := ai.navigate_to(ai.home) if home_is_safer else away
	ai.move_dir = (dir + ai.separation()).limit_length(1.0)
	ai.boost = true
	ai.aim_at_target()
	ai.fire_if_aimed()
