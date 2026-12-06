class_name MoveOrder
extends Order
## Drive to a point, then guard it. RUSH (default): as fast as possible,
## around slow terrain, shooting on the way but never stopping. SWEEP: the
## shortest way, stopping to destroy enemies met on the way (see MoveMode).

## Destination in world coordinates.
var destination: Vector2
## How to get there.
var mode: MoveMode.Id


func _init(p_destination: Vector2, p_mode := MoveMode.Id.RUSH) -> void:
	destination = p_destination
	mode = p_mode


func apply(ai: UnitAIController) -> void:
	ai.order_move(destination, mode)


func describe() -> String:
	return MoveMode.label(mode).to_lower()


func feedback(ai: UnitAIController) -> Dictionary:
	return {label = describe().to_upper(), color = MoveMode.color(ai.move_mode), target = ai.move_goal}
