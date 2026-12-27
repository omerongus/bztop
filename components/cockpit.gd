class_name Cockpit
extends Node
## A vehicle the player can get out of (Space) and back into: the pilot
## climbs out beside it (Crew.hop), and ejects when the vehicle is destroyed
## while the player drives it. A vehicle with an empty cockpit has no
## controller: it stops and waits for a pilot, of any team: a vehicle whose
## crew was sniped through its hatch (snipe()) can be stolen.

## The body the pilot gets out as (a Unit with UnitStats.on_foot).
@export var pilot_scene: PackedScene = preload("res://units/pilot.tscn")
## Speed (px/s) the pilot is thrown at when the vehicle blows up.
@export var eject_speed := 320.0
## Seconds an ejected pilot can't be hurt (time to run from the wreck).
@export var eject_grace := 1.5
## Where the crew sits: the hatch at the front of the hull (the cockpit),
## relative to the hull (x = forward), in
## fractions of the body radius. A sniping shot must go through it.
@export var hatch_offset := Vector2(0.72, 0.0)
## Radius of the hatch in px.
@export var hatch_radius := 4.0
## Off for units that inherit a tank scene but are not crewed vehicles
## (structures, Constructors): Unit.cockpit is then null.
@export var enabled := true

## Vehicle this cockpit belongs to.
var vehicle: Unit


func _ready() -> void:
	vehicle = get_parent() as Unit


## No one drives the vehicle.
func is_empty() -> bool:
	if NetSession.is_guest(vehicle.get_tree()):
		return not vehicle.net_crewed  # a copy: the host says whether someone drives it
	return vehicle.controller == null


## The player gets out: spawns the pilot beside the vehicle and hands it the
## player's controller. Only the player gets out (AI crews stay in). Returns
## the pilot, or the vehicle when nobody got out.
func eject(destroyed := false) -> Unit:
	if not vehicle.is_player_controlled():
		return vehicle
	var side := Vector2.from_angle(vehicle.hull.rotation).orthogonal()
	var pos := Terrain.open_spot(vehicle.get_tree(), exit_point(vehicle.global_position, side, vehicle.stats.radius))
	var pilot := UnitFactory.spawn(pilot_scene, vehicle.team, pos, vehicle.get_parent())
	Crew.transfer(vehicle, pilot)
	if destroyed:
		pilot.velocity = side * eject_speed
		pilot.health.protect(eject_grace)  # AlertMonitor tells the player
	return pilot


## The hatch in ground coordinates.
func hatch_position() -> Vector2:
	return vehicle.global_position + (hatch_offset * vehicle.stats.radius).rotated(vehicle.hull.global_rotation)


## Whether a shot from `weapon` that hit the vehicle at `point`, flying along
## `direction`, kills the crew: a sniping weapon, an AI crew (the player
## can't be sniped yet) and a shot through the hatch. Health doesn't matter.
func can_be_sniped(weapon: WeaponData, point: Vector2, direction: Vector2) -> bool:
	if not weapon.snipes or is_empty() or vehicle.is_player_controlled() or vehicle.health.is_dead:
		return false
	return passes_through(hatch_position(), hatch_radius, point, direction)


## Whether a shot entering at `point` along `direction` crosses the circle
## (`center`, `radius`) on its way through the body.
static func passes_through(center: Vector2, radius: float, point: Vector2, direction: Vector2) -> bool:
	var dir := direction.normalized()
	var to_center := center - point
	if to_center.dot(dir) < -radius:
		return false  # the hatch is behind where the shot came in
	return absf(to_center.cross(dir)) <= radius


## Kills the crew: the vehicle stops, empty, until a pilot takes it.
func snipe() -> void:
	var crew := vehicle.controller
	vehicle.set_controller(null)
	if crew:
		crew.queue_free()
	WorldView.effect(vehicle.get_tree(), WorldView.EFFECT_EXPLOSION, vehicle.global_position,
		{radius = 10.0, color = Color(1, 0.2, 0.2), duration = 0.4})
	EventBus.alert_raised.emit("Pilot sniped: the %s is empty. Get in ({hop_out}) to steal it" % vehicle.stats.display_name,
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
