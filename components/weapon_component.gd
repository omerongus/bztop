@tool
class_name WeaponComponent
extends Node2D
## A weapon mounted on a turret. Place it at the muzzle; it fires along its
## global +X. Handles cooldown, ammo cost, spread and spawning projectiles.

## Emitted after each shot, with the firing direction (used for recoil and camera shake).
signal fired(weapon: WeaponComponent, direction: Vector2)

## Scene instantiated for every shot.
const PROJECTILE_SCENE := preload("res://weapons/projectile.tscn")

## What this weapon fires and how often (damage, speed, ammo cost...).
@export var data: WeaponData
## Other weapons this mount can switch to (cycle()); the player's tank swaps
## its secondary between the machine gun and the mortar.
@export var alternatives: Array[WeaponData] = []
## The weapon `data` held before the first cycle() (the mount's default).
var _default: WeaponData
## Seconds until the weapon can fire again.
var cooldown := 0.0
## Degrees added to the weapon's spread (terrain the unit stands on; may be negative).
var extra_spread_deg := 0.0
## Range multiplier for shots (terrain the unit stands on).
var range_multiplier := 1.0


func can_fire(ammo: AmmoComponent) -> bool:
	return data != null and cooldown <= 0.0 and (ammo == null or ammo.has(data.ammo_cost))


## Fires if possible. Returns true when a shot was fired. `target_point` is
## where lobbed shells land (clamped to the weapon's range band).
func try_fire(ammo: AmmoComponent, team: Team.Id, shooter: Node2D, target_point := Vector2.INF) -> bool:
	if not can_fire(ammo):
		return false
	if ammo:
		ammo.try_consume(data.ammo_cost)
	cooldown = data.fire_interval
	var spread_deg := maxf(data.spread_deg + extra_spread_deg, 0.0)
	var spread := deg_to_rad(randf_range(-spread_deg, spread_deg))
	var direction := Vector2.RIGHT.rotated(global_rotation + spread)
	_spawn_projectile(direction, team, shooter, target_point)
	fired.emit(self, direction)
	return true


func tick(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	tick(delta)


## Distance a lobbed shell aimed at `target_point` flies.
func lob_distance(target_point: Vector2) -> float:
	var max_range := data.projectile_range * range_multiplier
	if target_point == Vector2.INF:
		return max_range
	return clampf(global_position.distance_to(target_point), data.min_range, max_range)


func _spawn_projectile(direction: Vector2, team: Team.Id, shooter: Node2D, target_point: Vector2) -> void:
	if not is_inside_tree():
		return  # e.g. unit tests: logic only
	var layer := SpawnLayers.projectiles(get_tree())
	if layer == null:
		return
	var projectile := PROJECTILE_SCENE.instantiate() as Projectile
	projectile.setup(data, team, shooter, global_position, direction)
	var field := Terrain.heights(get_tree())
	var high := 1.0
	if field and not field.is_flat():
		var aim := target_point if target_point != Vector2.INF else global_position + direction * data.projectile_range
		var rise := field.height_at(aim) - field.height_at(global_position)
		high = Terrain.range_bonus(-rise)  # shooting down reaches farther
		projectile.climb = clampf(rise / maxf(global_position.distance_to(aim), 60.0), -1.2, 1.2)
	projectile.max_range = lob_distance(target_point) if data.lobbed else data.projectile_range * range_multiplier * high
	layer.add_child(projectile)
	var sync := NetSync.of(get_tree())
	if sync:
		sync.forward_shot(self, projectile)  # online: the guest sees the shot too


## Switches to the next weapon of [default] + alternatives (wraps around) and
## resets the reload. Returns the new weapon, or null when there is nothing
## to switch to (no data or no alternatives).
func cycle() -> WeaponData:
	if data == null or alternatives.is_empty():
		return null
	if _default == null:
		_default = data
	var options: Array[WeaponData] = [_default]
	options.append_array(alternatives)
	var index := options.find(data)
	data = options[(index + 1) % options.size()]
	cooldown = data.fire_interval * 0.5
	return data
