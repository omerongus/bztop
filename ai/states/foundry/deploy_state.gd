extends AIState
## Foundry deploying where it stands. A refused deploy (bad ground) goes back
## to standby, packed, and tells the player why.


func enter() -> void:
	var foundry := (ai as FoundryController).foundry()
	if not foundry.request_deploy():
		if foundry.is_players():
			EventBus.alert_raised.emit("Foundry can't deploy here: " + foundry.deploy_error, foundry.global_position, true)
		machine.transition_to.call_deferred(&"standby")


func physics_update(_delta: float) -> void:
	if (ai as FoundryController).foundry().is_deployed():
		machine.transition_to(&"standby")
