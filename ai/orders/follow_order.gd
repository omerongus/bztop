class_name FollowOrder
extends Order
## Escort a unit (usually the player): keep a formation slot around it and
## fight enemies that come close, without straying far from it.

## The unit to follow.
var leader: Node2D
## This unit's slot relative to the leader.
var offset: Vector2


func _init(p_leader: Node2D, p_offset: Vector2) -> void:
	leader = p_leader
	offset = p_offset


func apply(ai: UnitAIController) -> void:
	if is_instance_valid(leader):
		ai.order_follow(leader, offset)


func describe() -> String:
	return "follow"


func feedback(_ai: UnitAIController) -> Dictionary:
	return {label = "FOLLOW", color = Order.FOLLOW_COLOR, target = leader if is_instance_valid(leader) else null,
		label_on_unit = true}  # the followers carry the order, not the leader
