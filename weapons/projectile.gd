class_name Projectile
extends Node2D
## Ray-cast projectile: each physics step casts from the previous to the next
## position, so fast shots never tunnel. Never hits its shooter; hits allies
## only when friendly fire is on (GameRules).
## Lobbed shells (WeaponData.lobbed) don't collide in flight: they land after
## `max_range` px and damage everything within the splash radius (apply_splash, shared with mines).
## Online, the guest's shots are harmless copies of the host's (NetSync).

## Max units a shot may pass through per step (shooter/allies when friendly fire is off).
const MAX_PASS_THROUGH := 4
## Impact size factors of hits on a shield and on a weak point (impact_scale()).
const SHIELDED_IMPACT := 0.5
const WEAK_POINT_IMPACT := 1.5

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
## Rise per px of a direct shot's line (set by the weapon from where it aims).
var climb := 0.0
## Height (px) a direct shot started at.
var _start_height := 0.0
## Ground px between the checks that a direct shot is still above the ground.
const GROUND_STEP := 12.0


func setup(p_data: WeaponData, p_team: Team.Id, p_shooter: Node2D, origin: Vector2, p_direction: Vector2) -> void:
	data = p_data
	team = p_team
	shooter = p_shooter
	direction = p_direction.normalized()
	global_position = origin
	rotation = direction.angle()
	max_range = data.projectile_range


func _ready() -> void:
	_start_height = Terrain.height_at(get_tree(), global_position) + Heightfield.EYE
	WorldView.attach(self, WorldView.KIND_PROJECTILE)


## Height above the ground (px) of a lobbed shell: a parabola over its flight.
## 0 for direct-fire shots. For views; positions stay on the plane.
func altitude() -> float:
	if not data.lobbed or max_range <= 0.0:
		return 0.0
	var t := clampf(traveled / max_range, 0.0, 1.0)
	return 4.0 * data.arc_height * max_range * t * (1.0 - t)


func _physics_process(delta: float) -> void:
	var step := data.projectile_speed * delta
	if data.lobbed:
		step = minf(step, max_range - traveled)
		global_position += direction * step
		traveled += step
		if traveled >= max_range - 0.01:
			_land()
		return
	var from := global_position
	var to := from + direction * step
	var hit := _cast(from, to)
	var ground := _ground_hit(from, to)
	if ground != Vector2.INF and (hit.is_empty() or from.distance_squared_to(ground) < from.distance_squared_to(hit.position)):
		_hit_ground(ground)
		return
	if not hit.is_empty():
		_on_hit(hit)
		return
	global_position = to
	traveled += step
	if traveled >= max_range:
		queue_free()


## Where between `from` and `to` the shot's line goes into the ground, or INF.
func _ground_hit(from: Vector2, to: Vector2) -> Vector2:
	var field := Terrain.heights(get_tree())
	if field == null or field.is_flat():
		return Vector2.INF
	var length := from.distance_to(to)
	for k in range(1, ceili(length / GROUND_STEP) + 1):
		var along := minf(k * GROUND_STEP, length)
		var point := from + direction * along
		if field.height_at(point) > _start_height + climb * (traveled + along):
			return point
	return Vector2.INF


## A shot that buries itself in a hillside: a small burst, no damage.
func _hit_ground(point: Vector2) -> void:
	if not NetSession.is_guest(get_tree()):
		WorldView.effect(get_tree(), WorldView.EFFECT_EXPLOSION, point,
			{radius = data.impact_radius, color = data.projectile_color, duration = 0.2})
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


## Lobbed shell landing: splash damage (apply_splash), then gone.
func _land() -> void:
	if NetSession.is_guest(get_tree()):
		queue_free()  # a copy of the host's shot: the host deals the damage and sends the effects
		return
	apply_splash(get_tree(), global_position, data, team, shooter if is_instance_valid(shooter) else null)
	queue_free()


## Splash damage of `data` at `at` (falling to half at the edge of
## data.splash_radius), credited to `shooter` of `team`; plays the explosion,
## shakes the camera and sets off nearby enemy mines. Shared by shells and mines.
static func apply_splash(tree: SceneTree, at: Vector2, data: WeaponData, team: Team.Id, shooter: Node2D) -> void:
	splash_damage(tree, at, data, team, shooter)
	WorldView.effect(tree, WorldView.EFFECT_EXPLOSION, at,
		{radius = data.splash_radius, color = data.projectile_color, duration = 0.45})
	EventBus.camera_shake_requested.emit(5.0, at)
	Mine.detonate_near(tree, at, data.splash_radius, team)


## The damage part of apply_splash(). `spared` takes none: the target of a
## direct hit, which already took the whole damage.
static func splash_damage(tree: SceneTree, at: Vector2, data: WeaponData, team: Team.Id, shooter: Node2D, spared: Node = null) -> void:
	var friendly_fire := GameRules.friendly_fire()
	var hit := {}
	if spared != null:
		hit[spared] = true
	for group in [Unit.ALL_GROUP, UnitAIController.BUILDING_GROUP]:
		for node in tree.get_nodes_in_group(group):
			var target := node as Node2D
			if target == null or hit.has(target) or target.is_queued_for_deletion():
				continue
			hit[target] = true
			var target_team = target.get("team")
			var is_shooter := shooter != null and target == shooter
			if target_team != null and not GameRules.can_hit(team, target_team, is_shooter, friendly_fire):
				continue
			var distance := maxf(at.distance_to(target.global_position) - _body_radius(target), 0.0)
			if distance > data.splash_radius:
				continue
			var health := HealthComponent.of(target)
			if health:
				var falloff := 1.0 - 0.5 * distance / maxf(data.splash_radius, 1.0)
				health.take_damage(damage_to(tree, data, team, target) * falloff, shooter)


## Damage a shot of `data` fired by `team` deals to `target`, flying along
## `direction` (zero: an explosion), with the run's upgrades (ENDLESS).
static func damage_to(tree: SceneTree, data: WeaponData, team: Team.Id, target: Node, direction := Vector2.ZERO) -> float:
	var damage := data.damage_against(target, direction)
	var unit := target as Unit
	if unit == null:
		return damage
	if unit.stats.armored:
		damage *= RunState.team_factor(tree, RunUpgrade.Stat.PIERCE, team)
	if UnitStats.side_hit(unit.hull.global_rotation, direction) == UnitStats.HullSide.REAR:
		damage *= RunState.team_factor(tree, RunUpgrade.Stat.REAR_HITS, team)
	return damage


## Impact size factor that shows how well a direct hit went: a small spark on
## a shield, a big burst on a weak point.
static func impact_scale(target: Node, direction: Vector2) -> float:
	var unit := target as Unit
	if unit == null:
		return 1.0
	var factor := unit.stats.facing_multiplier(unit.hull.global_rotation, direction)
	if factor == 1.0:
		return 1.0
	return SHIELDED_IMPACT if factor < 1.0 else WEAK_POINT_IMPACT


## Rough size of what a splash may catch (units: body radius; deployed building: half its block).
static func _body_radius(target: Node2D) -> float:
	if target is MobileBuilding and (target as MobileBuilding).is_deployed():
		return (target as MobileBuilding).size.x * 0.5
	if target is Unit:
		return (target as Unit).stats.radius
	return 0.0


func _on_hit(hit: Dictionary) -> void:
	if NetSession.is_guest(get_tree()):
		queue_free()  # a copy of the host's shot: the host deals the damage and sends the effects
		return
	var health := HealthComponent.of(hit.collider as Node)
	if health:
		health.take_damage(damage_to(get_tree(), data, team, hit.collider as Node, direction), shooter if is_instance_valid(shooter) else null)
	var cockpit: Cockpit = (hit.collider as Unit).cockpit if hit.collider is Unit else null
	if cockpit and cockpit.can_be_sniped(data, hit.position, direction):
		cockpit.snipe()
	if data.splash_radius > 0.0:
		splash_damage(get_tree(), hit.position, data, team, shooter if is_instance_valid(shooter) else null, hit.collider as Node)
	WorldView.effect(get_tree(), WorldView.EFFECT_EXPLOSION, hit.position,
		{radius = maxf(data.impact_radius * impact_scale(hit.collider as Node, direction), data.splash_radius), color = data.projectile_color, duration = 0.2})
	queue_free()
