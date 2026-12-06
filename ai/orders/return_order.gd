class_name ReturnOrder
extends Order
## Go back to base: combat units park next to the Foundry (inside its
## repair/rearm aura); Harvesters go unload and resume work.
## Each controller decides how (UnitAIController.order_return()).


func apply(ai: UnitAIController) -> void:
	ai.order_return()


func describe() -> String:
	return "return"
