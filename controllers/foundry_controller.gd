class_name FoundryController
extends UnitAIController
## Drives a Foundry (mobile base). It has no weapons and no will of its own:
## it waits for orders.
##   Move   = pack up, drive there, deploy on arrival (if the ground allows).
##   Hold   = deploy where it stands.
##   Follow = pack up and follow the leader (deploy with Hold).
##   Attack / Return: ignored.
## A refused deploy is reported to the player as an alert.

const FOUNDRY_STATES := {
	&"standby": preload("res://ai/states/standby_state.gd"),
	&"deploy": preload("res://ai/states/foundry/deploy_state.gd"),
	&"move": preload("res://ai/states/move_state.gd"),
}


func _state_scripts() -> Dictionary:
	return FOUNDRY_STATES


func _initial_state() -> StringName:
	return &"standby"


func foundry() -> Foundry:
	return unit as Foundry


func after_move_state() -> StringName:
	return &"deploy"


func guard_state() -> StringName:
	return &"standby"


func order_move(destination: Vector2, mode := MoveMode.Id.RUSH) -> void:
	foundry().request_pack()
	super(destination, mode)


func order_hold() -> void:
	_clear_order_state()
	home = unit.global_position
	machine.transition_to(&"deploy")


func order_follow(new_leader: Node2D, offset: Vector2) -> void:
	foundry().request_pack()
	super(new_leader, offset)


func order_attack(_enemy: Node2D) -> void:
	pass  # unarmed


func order_return() -> void:
	pass  # it *is* the base


func order_label() -> String:
	match foundry().mode:
		Foundry.Mode.DEPLOYING:
			return "deploying"
		Foundry.Mode.PACKING:
			return "packing"
	return super()


func _perceive() -> void:
	pass  # nothing to shoot at
