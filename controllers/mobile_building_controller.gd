class_name MobileBuildingController
extends UnitAIController
## Drives a MobileBuilding (Foundry, Factory). It has no weapons and no will
## of its own: it waits for orders.
##   Move   = pack up, drive there, deploy on arrival (if the ground allows).
##   Hold   = deploy where it stands.
##   Follow = pack up and follow the leader (deploy with Hold).
##   Attack / Return: ignored.
## A refused deploy is reported to the player as an alert.

const BUILDING_STATES := {
	&"standby": preload("res://ai/states/standby_state.gd"),
	&"deploy": preload("res://ai/states/building/deploy_state.gd"),
	&"move": preload("res://ai/states/move_state.gd"),
}


func _state_scripts() -> Dictionary:
	return BUILDING_STATES


func _initial_state() -> StringName:
	return &"standby"


func building() -> MobileBuilding:
	return unit as MobileBuilding


func after_move_state() -> StringName:
	return &"deploy"


func guard_state() -> StringName:
	return &"standby"


func order_move(destination: Vector2, mode := MoveMode.Id.RUSH) -> void:
	building().request_pack()
	super(destination, mode)


func order_hold() -> void:
	_clear_order_state()
	home = unit.global_position
	machine.transition_to(&"deploy")


func order_follow(new_leader: Node2D, offset: Vector2) -> void:
	building().request_pack()
	super(new_leader, offset)


func order_attack(_enemy: Node2D) -> void:
	pass  # unarmed


func order_return() -> void:
	pass  # it is a base


func order_label() -> String:
	match building().mode:
		MobileBuilding.Mode.DEPLOYING:
			return "deploying"
		MobileBuilding.Mode.PACKING:
			return "packing"
	return super()


func _perceive() -> void:
	pass  # nothing to shoot at
