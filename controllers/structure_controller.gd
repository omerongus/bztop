class_name StructureController
extends UnitAIController
## For unarmed structures (Scrap Silo): they don't move, look or take orders.

const STRUCTURE_STATES := {&"standby": preload("res://ai/states/standby_state.gd")}


func _state_scripts() -> Dictionary:
	return STRUCTURE_STATES


func _initial_state() -> StringName:
	return &"standby"


func accepts_orders() -> bool:
	return false


func _perceive() -> void:
	pass
