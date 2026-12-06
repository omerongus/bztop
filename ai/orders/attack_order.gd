class_name AttackOrder
extends Order
## Hunt one specific enemy until it is destroyed, ignoring other targets
## and the usual leash. Afterwards the unit guards where it ended up.

## The enemy to destroy.
var target: Unit


func _init(p_target: Unit) -> void:
	target = p_target


func apply(ai: UnitAIController) -> void:
	if is_instance_valid(target):
		ai.order_attack(target)


func describe() -> String:
	return "attack"
