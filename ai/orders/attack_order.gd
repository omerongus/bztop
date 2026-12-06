class_name AttackOrder
extends Order
## Hunt one specific enemy (unit or building) until it is destroyed, ignoring other targets
## and the usual leash. Afterwards the unit guards where it ended up.

## The enemy to destroy.
var target: Node2D


func _init(p_target: Node2D) -> void:
	target = p_target


func apply(ai: UnitAIController) -> void:
	if is_instance_valid(target):
		ai.order_attack(target)


func describe() -> String:
	return "attack"


func feedback(_ai: UnitAIController) -> Dictionary:
	return {label = "ATTACK", color = Order.ATTACK_COLOR, target = target if is_instance_valid(target) else null}
