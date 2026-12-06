extends AIState
## A MobileBuilding deploying where it stands. A refused deploy (bad ground)
## goes back to standby, packed, and tells the player why.


func enter() -> void:
	var building := (ai as MobileBuildingController).building()
	if not building.request_deploy():
		if building.is_players():
			EventBus.alert_raised.emit("%s can't deploy here: %s" % [building.display_name(), building.deploy_error],
				building.global_position, true)
		machine.transition_to.call_deferred(&"standby")


func physics_update(_delta: float) -> void:
	if (ai as MobileBuildingController).building().is_deployed():
		machine.transition_to(&"standby")
