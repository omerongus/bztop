extends AIState
## A MobileBuilding deploying where it stands. A refused deploy (bad ground)
## drives to the nearest clear spot and deploys there (once); if there is
## none it goes back to standby, packed. The player is told either way.


func enter() -> void:
	var controller := ai as MobileBuildingController
	var building := controller.building()
	if building.request_deploy():
		controller.relocating = false
		return
	var reason := building.deploy_error
	var spot := controller.relocate_to_deploy()
	if building.is_players():
		var text := "%s can't deploy here (%s): moving to the nearest clear spot" % [building.display_name(), reason] \
			if spot != Vector2.INF else "%s can't deploy here: %s. Move it to open ground (E)" % [building.display_name(), reason]
		EventBus.alert_raised.emit(text, building.global_position, spot == Vector2.INF)
	if spot == Vector2.INF:
		machine.transition_to.call_deferred(&"standby")


func physics_update(_delta: float) -> void:
	if (ai as MobileBuildingController).building().is_deployed():
		machine.transition_to(&"standby")
