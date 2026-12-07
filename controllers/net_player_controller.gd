class_name NetPlayerController
extends PlayerController
## On the host: drives the online guest's body. Its intent comes from the
## guest's input (NetSync.receive_intent), not from this machine's keyboard;
## its one-off actions too (NetSync.receive_action -> act()).


func is_local() -> bool:
	return false


func _unhandled_input(_event: InputEvent) -> void:
	pass  # this machine's keys drive the host's own body


func update_intent(_unit: Node2D, _delta: float) -> void:
	pass  # set by NetSync from the guest's messages
