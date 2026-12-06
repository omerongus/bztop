@tool
extends McpTestSuite
## StateMachine: start, transitions, enter/exit order, signals.


class RecordingState:
	extends State
	var log: Array
	var id: String

	func _init(p_log: Array, p_id: String) -> void:
		log = p_log
		id = p_id

	func enter() -> void:
		log.append("enter " + id)

	func exit() -> void:
		log.append("exit " + id)

	func physics_update(_delta: float) -> void:
		log.append("update " + id)


var machine: StateMachine
var log: Array


func suite_name() -> String:
	return "state_machine"


func setup() -> void:
	log = []
	machine = track(StateMachine.new()) as StateMachine
	machine.add_state(&"a", RecordingState.new(log, "a"))
	machine.add_state(&"b", RecordingState.new(log, "b"))


func test_start_enters_state() -> void:
	machine.start(&"a")
	assert_eq(machine.current_id, &"a")
	assert_eq(log, ["enter a"])


func test_transition_order_and_signal() -> void:
	var changes: Array = []
	machine.state_changed.connect(func(from, to): changes.append([from, to]))
	machine.start(&"a")
	machine.physics_update(0.016)
	machine.transition_to(&"b")
	machine.physics_update(0.016)
	assert_eq(log, ["enter a", "update a", "exit a", "enter b", "update b"])
	assert_eq(changes, [[&"a", &"b"]])


func test_transition_to_same_state_is_noop() -> void:
	machine.start(&"a")
	machine.transition_to(&"a")
	assert_eq(log, ["enter a"])


func test_unknown_state_keeps_current() -> void:
	machine.start(&"a")
	expect_script_error_containing("unknown state")
	machine.transition_to(&"zzz")
	assert_eq(machine.current_id, &"a")
