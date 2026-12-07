class_name UnitFactory
## Factory: the single place where units are created and configured.
## Production buildings, respawners and the AI commander all go through here.

## Who drives a newly created unit (REMOTE: the online guest, see NetPlayerController).
enum ControllerKind { NONE, PLAYER, AI, REMOTE }


## Creates `scene` for `team` at `pos` under `parent`, driven by `kind`.
## AI units get the controller named by the unit's `ai_controller_script`
## (generic combat AI if empty), tuned by `ai_profile`.
static func spawn(scene: PackedScene, team: Team.Id, pos: Vector2, parent: Node,
		kind := ControllerKind.NONE, ai_profile: AIProfile = null) -> Unit:
	var unit := scene.instantiate() as Unit
	assert(unit != null, "UnitFactory: scene root must be a Unit")
	unit.team = team
	unit.position = pos
	unit.name = "%s_%s" % [unit.name, Team.Id.keys()[team].capitalize()]
	var controller := _make_controller(unit, kind, ai_profile)
	if controller:
		unit.add_child(controller)  # Unit._ready picks it up
	parent.add_child(unit, true)  # readable unique names, e.g. Tank_Red2
	return unit


static func _make_controller(unit: Unit, kind: ControllerKind, ai_profile: AIProfile) -> Controller:
	match kind:
		ControllerKind.PLAYER:
			return PlayerController.new()
		ControllerKind.REMOTE:
			return NetPlayerController.new()
		ControllerKind.AI:
			var script: Script = unit.ai_controller_script if unit.ai_controller_script else UnitAIController
			var controller := script.new() as UnitAIController
			controller.name = "AIController"
			controller.profile = ai_profile
			return controller
	return null
