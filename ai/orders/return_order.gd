class_name ReturnOrder
extends Order
## Go back to the team's Foundry rally point (where units are repaired and
## rearmed) and guard it.

## Units spread randomly within this radius (px) around the rally point.
const SPREAD := 90.0


func apply(ai: UnitAIController) -> void:
	var foundry := Foundry.nearest(ai.unit.get_tree(), ai.unit.team, ai.unit.global_position)
	if foundry == null:
		return
	var spread := Vector2.from_angle(randf() * TAU) * randf() * SPREAD
	ai.order_move(foundry.global_position + foundry.rally_offset + spread)


func describe() -> String:
	return "return"
