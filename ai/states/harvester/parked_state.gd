extends AIState
## Harvester under a Hold or Follow order: not working. With a leader it keeps
## to its escort slot (ai.home follows the leader); otherwise it stays put
## until the next order. If the escorted unit dies, it goes back to work.

## Pixels from home that count as "in place".
const HOME_TOLERANCE := 80.0


func enter() -> void:
	(ai as HarvesterController).release_scrap()


func physics_update(_delta: float) -> void:
	if ai.leader == null and not ai.hold_override:
		machine.transition_to(&"seek")  # the escorted unit is gone: back to work
		return
	if ai.unit.global_position.distance_to(ai.home) > HOME_TOLERANCE:
		ai.move_dir = (ai.navigate_to(ai.home) + ai.separation()).limit_length(1.0)
