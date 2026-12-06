extends AIState
## Waiting for orders (Foundry, Constructor, structures). Mobile units drive
## back to `home` (their Move / Hold / Follow point); a Foundry only moves
## when following (Move orders deploy it on arrival).

const HOME_TOLERANCE := 120.0


func physics_update(_delta: float) -> void:
	if ai.unit.is_mobile() and ai.unit.global_position.distance_to(ai.home) > HOME_TOLERANCE \
			and (ai.leader or not ai.unit is MobileBuilding):
		ai.move_dir = (ai.navigate_to(ai.home) + ai.separation() * 0.5).limit_length(1.0)
