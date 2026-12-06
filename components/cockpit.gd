class_name Cockpit
extends Node
## A vehicle the player can get out of (Space) and back into: the pilot
## climbs out beside it (Crew.hop), and ejects when the vehicle is destroyed
## while the player drives it. A vehicle with an empty cockpit has no
## controller: it stops and waits for a pilot, of any team: a vehicle whose
## crew was sniped (snipe()) can be stolen.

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


## Whether `weapon` hitting this vehicle now kills its crew: an AI crew
## (the player can't be sniped yet), the weapon snipes, and the hull is at or
## below its threshold (half of it for armored vehicles).
func can_be_sniped(weapon: WeaponData) -> bool:
	if weapon.snipe_below <= 0.0 or is_empty() or vehicle.is_player_controlled() or vehicle.health.is_dead:
		return false
	var threshold: float = weapon.snipe_below * (0.5 if vehicle.stats.armored else 1.0)
	return vehicle.health.ratio() <= threshold


## Kills the crew: the vehicle stops, empty, until a pilot takes it.
func snipe() -> void:
	var crew := vehicle.controller
	vehicle.set_controller(null)
	if crew:
		crew.queue_free()
	WorldView.effect(vehicle.get_tree(), WorldView.EFFECT_EXPLOSION, vehicle.global_position,
		{radius = 10.0, color = Color(1, 0.2, 0.2), duration = 0.4})
	EventBus.alert_raised.emit("Pilot sniped: the %s is empty. Get in (Space) to steal it" % vehicle.stats.display_name,
		vehicle.global_position, false)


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
