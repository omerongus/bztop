class_name Respawner
extends Marker2D
## Keeps one unit alive at this point: spawns it, and respawns it after a delay
## when it is destroyed. Used for the player and for test opponents.

## Who drives the spawned unit: nobody (target dummy), the player, or the AI.
enum ControllerKind { NONE, PLAYER, AI }

## Scene to spawn; its root must be a Unit.
@export var unit_scene: PackedScene
## Team of the spawned unit.
@export var team: Team.Id = Team.Id.BLUE
## Who drives the spawned unit.
@export var controller_kind := ControllerKind.NONE
## Behaviour profile when controller_kind is AI.
@export var ai_profile: AIProfile
## Seconds between the unit's death and its respawn.
@export var respawn_delay := 3.0
## Spawn at start. Disable to keep the marker without spawning.
@export var enabled := true

## The currently alive unit, or null while waiting to respawn.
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
