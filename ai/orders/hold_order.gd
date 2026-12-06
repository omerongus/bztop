class_name HoldOrder
extends Order
## Stay exactly here: turn and shoot at anything in range, never chase.


func apply(ai: UnitAIController) -> void:
	ai.order_hold()


func describe() -> String:
	return "hold"


func feedback(_ai: UnitAIController) -> Dictionary:
	return {label = "HOLD", color = Order.HOLD_COLOR, target = null}
