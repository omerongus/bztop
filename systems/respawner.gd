class_name Respawner
extends Marker2D
## Keeps one unit alive at this point: spawns it, and respawns it after a delay
## when it is destroyed. Used for the player and for test opponents.

enum ControllerKind { NONE, PLAYER, AI }

@export var unit_scene: PackedScene
@export var team: Team.Id = Team.Id.BLUE
@export var controller_kind := ControllerKind.NONE
@export var ai_profile: AIProfile
@export var respawn_delay := 3.0
@export var enabled := true

var unit: Unit


func _ready() -> void:
	if enabled:
		spawn.call_deferred()


func spawn() -> void:
	unit = UnitFactory.spawn(unit_scene, team, global_position, SpawnLayers.units(get_tree()), _make_controller())
	unit.destroyed.connect(_on_unit_destroyed)


func _make_controller() -> Controller:
	match controller_kind:
		ControllerKind.PLAYER:
			return PlayerController.new()
		ControllerKind.AI:
			return UnitAIController.create(ai_profile)
	return null


func _on_unit_destroyed(_unit: Unit) -> void:
	unit = null
	await get_tree().create_timer(respawn_delay).timeout
	spawn()
