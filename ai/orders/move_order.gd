class_name MoveOrder
extends Order
## Drive to a point (shooting at enemies on the way, but not stopping for
## them), then guard that point.

## Destination in world coordinates.
var destination: Vector2


func _init(p_destination: Vector2) -> void:
	destination = p_destination


func apply(ai: UnitAIController) -> void:
	ai.order_move(destination)


func describe() -> String:
	return "move"
