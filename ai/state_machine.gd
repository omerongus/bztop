@tool
class_name StateMachine
extends Node
## Minimal finite state machine. States are child nodes keyed by id.
## The owner drives it by calling physics_update() each frame.

## Emitted after every transition, with the previous and the new state id.
signal state_changed(from: StringName, to: StringName)

## All registered states: StringName id -> State node.
var states := {}  # StringName -> State
## The active state, or null before start().
var current: State
## Id of the active state (&"" before start()).
var current_id: StringName = &""


func add_state(id: StringName, state: State) -> State:
	state.name = String(id)
	state.machine = self
	states[id] = state
	add_child(state)
	return state


func start(id: StringName) -> void:
	current_id = id
	current = states[id]
	current.enter()


func transition_to(id: StringName) -> void:
	if not states.has(id):
		push_error("StateMachine: unknown state '%s'" % id)
		return
	if id == current_id:
		return
	var previous := current_id
	if current:
		current.exit()
	current_id = id
	current = states[id]
	current.enter()
	state_changed.emit(previous, id)


func physics_update(delta: float) -> void:
	if current:
		current.physics_update(delta)
