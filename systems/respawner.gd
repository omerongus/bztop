class_name Respawner
extends Marker2D
## Keeps one unit alive at this point: spawns it, and respawns it after a delay
## when it is destroyed. Used for the player and for target dummies.

@export var unit_scene: PackedScene
@export var team: Team.Id = Team.Id.BLUE
@export var player_controlled := false
@export var respawn_delay := 3.0

var unit: Unit


func _ready() -> void:
	spawn.call_deferred()


func spawn() -> void:
	var controller: Controller = PlayerController.new() if player_controlled else null
	unit = UnitFactory.spawn(unit_scene, team, global_position, SpawnLayers.units(get_tree()), controller)
	unit.destroyed.connect(_on_unit_destroyed)


func _on_unit_destroyed(_unit: Unit) -> void:
	unit = null
	await get_tree().create_timer(respawn_delay).timeout
	spawn()
