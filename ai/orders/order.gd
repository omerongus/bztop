class_name Order
extends RefCounted

## Feedback colours per order kind (move orders use MoveMode.color).
const ATTACK_COLOR := Color(1.0, 0.35, 0.3)
const FOLLOW_COLOR := Color(0.45, 0.85, 1.0)
const HOLD_COLOR := Color(0.85, 0.6, 1.0)
const RETURN_COLOR := Color(0.45, 1.0, 0.6)
const BUILD_COLOR := Color(0.95, 0.8, 0.3)
## Command pattern: a request given to an AI unit (by the player's command
## input or, later, by the Commander AI). Each order only tells the unit's
## UnitAIController what to do; the controller's states carry it out.


## Carries out the order on `ai`. Override in each order type.
func apply(_ai: UnitAIController) -> void:
	pass


## Short human-readable name for HUD/debug.
func describe() -> String:
	return "order"


## How the view acknowledges this order on `ai`'s unit, read right after
## apply(): {label: String, color: Color, target: Node2D or Vector2 (what
## the unit was told to go to / follow / shoot; null = no line), optional
## label_on_unit: bool (name the order over the unit, not over its target)}.
func feedback(_ai: UnitAIController) -> Dictionary:
	return {label = describe().to_upper(), color = Color(0.5, 1.0, 0.6), target = null}
