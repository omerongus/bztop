class_name Order
extends RefCounted
## Command pattern: a request given to an AI unit (by the player's command
## input or, later, by the Commander AI). Each order only tells the unit's
## UnitAIController what to do; the controller's states carry it out.


## Carries out the order on `ai`. Override in each order type.
func apply(_ai: UnitAIController) -> void:
	pass


## Short human-readable name for HUD/debug.
func describe() -> String:
	return "order"
