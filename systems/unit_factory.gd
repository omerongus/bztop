class_name UnitFactory
## Factory: the single place where units are created and configured.
## Production buildings, respawners and the AI commander all go through here.


static func spawn(scene: PackedScene, team: Team.Id, pos: Vector2, parent: Node, controller: Controller = null) -> Unit:
	var unit := scene.instantiate() as Unit
	assert(unit != null, "UnitFactory: scene root must be a Unit")
	unit.team = team
	unit.position = pos
	unit.name = "%s_%s" % [unit.name, Team.Id.keys()[team].capitalize()]
	if controller:
		unit.add_child(controller)  # Unit._ready picks it up
	parent.add_child(unit, true)  # readable unique names, e.g. Tank_Red2
	return unit
