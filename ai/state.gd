@tool
class_name State
extends Node
## One state of a StateMachine. Override the hooks you need.

## The StateMachine this state belongs to (set by add_state).
var machine: StateMachine


func enter() -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> void:
	pass
