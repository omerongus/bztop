class_name Crew
## Who sits in which vehicle. A body (Unit) is driven by its Controller
## (Strategy); getting in or out just moves the controller from one body to
## another, so the player's input, the camera and the HUD follow whatever
## body the player has now (EventBus.player_unit_changed).
##   hop(body)   in a vehicle: get out (Cockpit.eject); on foot: get into
##               the nearest empty vehicle in reach, of any team (board), or
##               call a new one when theirs is gone (Respawner.recall).
## Vehicles that can be left have a Cockpit component; pilots have
## UnitStats.on_foot.

## Extra px (beyond both bodies' radii) a pilot can be from a vehicle to board it.
const BOARD_REACH := 34.0


## Space: get out of a vehicle, or into the nearest empty one. Returns the
## body the controller ends up in (the same one if nothing happened).
static func hop(body: Unit) -> Unit:
	if body.cockpit:
		return body.cockpit.eject()
	if body.stats.on_foot:
		var vehicle := nearest_boardable(body)
		if vehicle:
			board(body, vehicle)
			return vehicle
		var respawner := Respawner.following(body)
		var left := respawner.recall_left() if respawner else INF
		if left <= 0.0:
			return respawner.recall()
		PlayerController.tell(body, "No empty vehicle in reach" + (" · a new tank in %d s" % ceili(left) if is_finite(left) else ""), body.global_position, false)
	return body


## Moves `from`'s controller into `to` (`from` is left empty) and points
## units following `from` at `to`.
static func transfer(from: Unit, to: Unit) -> void:
	var controller := from.controller
	from.set_controller(null)
	if controller:
		controller.clear_intent()
		to.set_controller(controller)
	for node in from.get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var ai := (node as Unit).controller as UnitAIController if node is Unit else null
		if ai and ai.leader == from:
			ai.leader = to


## The pilot `pilot` gets into `vehicle`: it takes over the vehicle (an
## enemy one changes sides, disguised: Unit.disguise_team) and the pilot's
## body disappears.
static func board(pilot: Unit, vehicle: Unit) -> void:
	if vehicle.team != pilot.team:  # stolen: it still looks like one of theirs
		vehicle.disguise_team = vehicle.team
		vehicle.team = pilot.team
		PlayerController.tell(pilot, "Disguised in a %s %s: they ignore you until you attack"
			% [Team.Id.keys()[vehicle.disguise_team].capitalize(), vehicle.stats.display_name], vehicle.global_position, false)
	transfer(pilot, vehicle)
	pilot.remove_from_group(Unit.ALL_GROUP)
	pilot.queue_free()


## Whether `pilot` may get into `vehicle` now (any empty vehicle, even an enemy's).
static func can_board(pilot: Unit, vehicle: Unit) -> bool:
	return vehicle != pilot and vehicle.cockpit != null and vehicle.cockpit.is_empty() \
		and not vehicle.health.is_dead \
		and in_reach(pilot.global_position, vehicle.global_position, pilot.stats.radius + vehicle.stats.radius)


static func in_reach(pilot_pos: Vector2, vehicle_pos: Vector2, radii: float) -> bool:
	return pilot_pos.distance_to(vehicle_pos) <= radii + BOARD_REACH


## The closest vehicle `pilot` can board, or null.
static func nearest_boardable(pilot: Unit) -> Unit:
	var best: Unit = null
	for node in pilot.get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var vehicle := node as Unit
		if vehicle and can_board(pilot, vehicle) and (best == null \
				or pilot.global_position.distance_squared_to(vehicle.global_position) < pilot.global_position.distance_squared_to(best.global_position)):
			best = vehicle
	return best
