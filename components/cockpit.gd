class_name Cockpit
extends Node
## A vehicle the player can get out of (Space) and back into: the pilot
## climbs out beside it (Crew.hop), and ejects when the vehicle is destroyed
## while the player drives it. A vehicle with an empty cockpit has no
## controller: it stops and waits for a pilot of its team.

## The body the pilot gets out as (a Unit with UnitStats.on_foot).
@export var pilot_scene: PackedScene = preload("res://units/pilot.tscn")
## Speed (px/s) the pilot is thrown at when the vehicle blows up.
@export var eject_speed := 320.0
## Seconds an ejected pilot can't be hurt (time to run from the wreck).
@export var eject_grace := 1.5
## Off for units that inherit a tank scene but are not crewed vehicles
## (structures, Constructors): Unit.cockpit is then null.
@export var enabled := true

## Vehicle this cockpit belongs to.
var vehicle: Unit


func _ready() -> void:
	vehicle = get_parent() as Unit


## No one drives the vehicle.
func is_empty() -> bool:
	return vehicle.controller == null


## The player gets out: spawns the pilot beside the vehicle and hands it the
## player's controller. Only the player gets out (AI crews stay in). Returns
## the pilot, or the vehicle when nobody got out.
func eject(destroyed := false) -> Unit:
	if not vehicle.is_player_controlled():
		return vehicle
	var side := Vector2.from_angle(vehicle.hull.rotation).orthogonal()
	var pos := exit_point(vehicle.global_position, side, vehicle.stats.radius)
	var pilot := UnitFactory.spawn(pilot_scene, vehicle.team, pos, vehicle.get_parent())
	Crew.transfer(vehicle, pilot)
	if destroyed:
		pilot.velocity = side * eject_speed
		pilot.health.protect(eject_grace)
		EventBus.alert_raised.emit("%s destroyed: you ejected! Get into an empty vehicle (Space) or get back to base"
			% vehicle.stats.display_name, pos, true)
	return pilot


## Where the pilot appears: next to the vehicle on side `side`, on ground
## units can reach (the navigation mesh), falling back to the other side.
func exit_point(center: Vector2, side: Vector2, radius: float) -> Vector2:
	var offset := side * (radius + 14.0)
	var map := vehicle.get_world_2d().navigation_map
	if not map.is_valid() or NavigationServer2D.map_get_iteration_id(map) == 0:
		return center + offset
	var best := NavigationServer2D.map_get_closest_point(map, center + offset)
	var other := NavigationServer2D.map_get_closest_point(map, center - offset)
	if other.distance_to(center - offset) < best.distance_to(center + offset):
		best = other
	return best
