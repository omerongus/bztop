class_name NetGuestController
extends PlayerController
## On the online guest: your own body (a copy the host moves). Reads your
## input like PlayerController and sends it to the host every frame
## (NetSync.send_intent); one-off actions go to the host too.


func act(action: StringName) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.send_action(action)


func update_intent(unit: Node2D, delta: float) -> void:
	super(unit, delta)
	var sync := NetSync.of(get_tree())
	if sync:
		sync.send_intent(self)
