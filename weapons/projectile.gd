class_name Projectile
extends Node2D
## Ray-cast projectile: each physics step casts from the previous to the next
## position, so fast shots never tunnel. Never hits its shooter; hits allies
## only when friendly fire is on (GameRules).

## Max units a shot may pass through per step (shooter/allies when friendly fire is off).
const MAX_PASS_THROUGH := 4

## Weapon that fired this shot (damage, speed, range, looks).
var data: WeaponData
## Team of the shooter.
var team: Team.Id
## Unit that fired (credited for damage; never hit by its own shot). May be freed mid-flight.
var shooter: Node2D
## Normalized flight direction.
var direction := Vector2.RIGHT
## Distance flown so far, in px; the shot expires at max_range.
var traveled := 0.0
## Distance (px) the shot flies (the weapon's range, adjusted by terrain).
var max_range := 0.0


func setup(p_data: WeaponData, p_team: Team.Id, p_shooter: Node2D, origin: Vector2, p_direction: Vector2) -> void:
	data = p_data
	team = p_team
	shooter = p_shooter
	direction = p_direction.normalized()
	global_position = origin
	rotation = direction.angle()
	max_range = data.projectile_range
	z_index = 2  # over units (z 1) and buildings


func _physics_process(delta: float) -> void:
	var step := data.projectile_speed * delta
	var from := global_position
	var to := from + direction * step
	var hit := _cast(from, to)
	if not hit.is_empty():
		_on_hit(hit)
		return
	global_position = to
	traveled += step
	if traveled >= max_range:
		queue_free()


func _cast(from: Vector2, to: Vector2) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from, to, Layers.WORLD | Layers.UNITS)
	var exclude: Array[RID] = []
	var friendly_fire := GameRules.friendly_fire()
	for i in MAX_PASS_THROUGH:
		query.exclude = exclude
		var result := space.intersect_ray(query)
		if result.is_empty():
			return {}
		var collider: Object = result.collider
		var target_team = collider.get("team")  # units and buildings both have one
		if target_team != null:
			var is_shooter := is_instance_valid(shooter) and collider == shooter
			if not GameRules.can_hit(team, target_team, is_shooter, friendly_fire):
				exclude.append(result.rid)
				continue
		return result
	return {}


func _on_hit(hit: Dictionary) -> void:
	var health := HealthComponent.of(hit.collider as Node)
	if health:
		health.take_damage(data.damage, shooter if is_instance_valid(shooter) else null)
	Explosion.spawn(get_tree(), hit.position, data.impact_radius, data.projectile_color, 0.2)
	queue_free()


func _draw() -> void:
	var length := clampf(data.projectile_speed * 0.02, 8.0, 40.0)
	# Tinted toward the shooter's team colour: tells who's firing and keeps
	# tracers apart from (yellow) scrap.
	var color := data.projectile_color.lerp(Team.color_of(team).lightened(0.3), 0.7)
	draw_line(Vector2(-length, 0), Vector2.ZERO, color, data.projectile_width)
