class_name MobileBuildingController
extends UnitAIController
## Drives a MobileBuilding (Foundry, Factory). It has no weapons and no will
## of its own: it waits for orders.
##   Move   = pack up, drive there, deploy on arrival (if the ground allows).
##   Hold   = deploy where it stands.
##   Follow = pack up and follow the leader (deploy with Hold).
##   Attack / Return: ignored.
## A refused deploy drives once to the nearest clear spot and deploys there
## (MobileBuilding.nearest_deploy_spot); the player is told why.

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


## True while driving to a spot found after a refused deploy (so a second
## refusal there gives up instead of searching again).
var relocating := false


func order_move(destination: Vector2, mode := MoveMode.Id.RUSH) -> void:
	building().request_pack()
	super(destination, mode)


## After a refused deploy: drive to the nearest clear spot and deploy there.
## Returns the spot, or Vector2.INF when there is none (or this was already the retry).
func relocate_to_deploy() -> Vector2:
	if relocating:
		relocating = false
		return Vector2.INF
	var spot := building().nearest_deploy_spot(unit.global_position)
	if spot == Vector2.INF:
		return spot
	order_move.call_deferred(spot, MoveMode.Id.RUSH)  # not from inside the deploy state's enter()
	relocating = true
	return spot


func order_hold() -> void:
	relocating = false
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
