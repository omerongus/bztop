class_name Unit
extends CharacterBody2D
## Base for every mobile unit. Behaviour is composed from child components
## (HoverMotor, Health, Ammo, Weapons) and driven by a Controller (Strategy),
## so the same scene works for the player and for the AI.

## Emitted once when the unit dies, just before it is freed.
signal destroyed(unit: Unit)

## Group containing the unit the player currently controls.
const PLAYER_GROUP := "player_unit"
## Scrap per piece a wreck drops (the last piece holds the remainder).
const WRECK_PIECE_VALUE := 5
## Group containing every live unit (used by AI perception).
const ALL_GROUP := "units"

## Tuning for this unit type (speed, health, ammo...).
@export var stats: UnitStats
## Owning team; decides color, enemies and friendly fire.
@export var team: Team.Id = Team.Id.BLUE
## Controller script used when this unit is AI-driven (must extend UnitAIController).
## Empty = the generic combat AI.
@export var ai_controller_script: Script

## Turns movement intent into velocity.
@onready var motor: HoverMotor = $HoverMotor
## Hit points; the unit dies when they reach 0.
@onready var health: HealthComponent = $Health
## Shared ammo pool for all weapons (optional: unarmed units have none).
@onready var ammo: AmmoComponent = get_node_or_null("Ammo")
## Scrap collection (optional): tanks bank it directly, Harvesters carry it.
@onready var cargo: CargoComponent = get_node_or_null("Cargo")
## Hull visual; rotates toward the movement direction.
@onready var hull: Node2D = $Hull
## Turret pivot; rotates toward the aim point and carries the weapons.
@onready var turret: Node2D = $Turret
## Weapon fired by fire_primary (optional).
@onready var primary: WeaponComponent = get_node_or_null("Turret/PrimaryWeapon")
## Weapon fired by fire_secondary (optional).
@onready var secondary: WeaponComponent = get_node_or_null("Turret/SecondaryWeapon")
## Path-finding agent used by AI movement (optional).
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavAgent")

## Who drives this unit (player, AI, or null for an empty vehicle).
var controller: Controller
## Ground under the unit (null = open ground); updated every physics frame.
var terrain: TerrainType
## Running hit-flash animation, killed when a new hit arrives.
var _flash_tween: Tween


func _ready() -> void:
	add_to_group(ALL_GROUP)
	z_index = 1  # above buildings (e.g. a harvester unloading at the Foundry)
	collision_mask |= Layers.WATER  # units can't drive into lakes
	motor.stats = stats
	health.setup(stats.max_health)
	if ammo:
		ammo.setup(stats.max_ammo, stats.ammo_regen)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	for weapon in [primary, secondary]:
		if weapon:
			weapon.fired.connect(_on_weapon_fired)
	for child in get_children():
		if child is Controller:
			set_controller(child)
			break
	EventBus.unit_spawned.emit(self)


## Swap who drives this unit (player, AI, or null for an empty vehicle).
func set_controller(new_controller: Controller) -> void:
	controller = new_controller
	if controller and controller.get_parent() != self:
		if controller.get_parent():
			controller.reparent(self)
		else:
			add_child(controller)
	if controller:
		controller.attach(self)
	if is_player_controlled():
		add_to_group(PLAYER_GROUP)
		EventBus.player_unit_changed.emit(self)
	elif is_in_group(PLAYER_GROUP):
		remove_from_group(PLAYER_GROUP)


func is_player_controlled() -> bool:
	return controller is PlayerController


func _physics_process(delta: float) -> void:
	var move_dir := Vector2.ZERO
	var boost := false
	var aim := turret.global_position + Vector2.RIGHT.rotated(turret.global_rotation)
	if controller:
		controller.update_intent(self, delta)
		move_dir = controller.move_dir
		boost = controller.boost
		aim = controller.aim_point

	_apply_terrain()
	velocity = motor.step(velocity, move_dir, boost, delta)
	move_and_slide()

	if move_dir != Vector2.ZERO:
		hull.rotation = wrapf(rotate_toward(hull.rotation, move_dir.angle(), stats.hull_turn_speed * delta), -PI, PI)
	var aim_angle := (aim - turret.global_position).angle()
	turret.rotation = wrapf(rotate_toward(turret.rotation, aim_angle, stats.turret_turn_speed * delta), -PI, PI)

	if controller:
		if controller.fire_primary and primary:
			primary.try_fire(ammo, team, self)
		if controller.fire_secondary and secondary:
			secondary.try_fire(ammo, team, self)


## Applies the ground under the unit to its speed and weapons.
func _apply_terrain() -> void:
	terrain = Terrain.at(get_tree(), global_position)
	motor.speed_multiplier = Terrain.speed_multiplier(terrain)
	for weapon in [primary, secondary]:
		if weapon:
			weapon.extra_spread_deg = Terrain.spread_penalty_deg(terrain)
			weapon.range_multiplier = Terrain.range_multiplier(terrain)


func _on_weapon_fired(weapon: WeaponComponent, direction: Vector2) -> void:
	velocity -= direction * weapon.data.recoil
	if is_player_controlled() and weapon.data.fire_shake > 0.0:
		EventBus.camera_shake_requested.emit(weapon.data.fire_shake, global_position)


func _on_damaged(_amount: float, _source: Node) -> void:
	if _flash_tween:
		_flash_tween.kill()
	modulate = Color(3, 3, 3)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, 0.12)
	if is_player_controlled():
		EventBus.camera_shake_requested.emit(6.0, global_position)


func _on_died() -> void:
	_drop_wreck_scrap()
	Explosion.spawn(get_tree(), global_position, stats.radius * 3.0, Team.color_of(team).lightened(0.4), 0.6)
	EventBus.camera_shake_requested.emit(14.0, global_position)
	destroyed.emit(self)
	EventBus.unit_destroyed.emit(self)
	queue_free()


## Leaves scrap where the unit died: its value times the salvage rule, plus
## any carried cargo, in pieces of up to WRECK_PIECE_VALUE.
func _drop_wreck_scrap() -> void:
	var total := GameRules.wreck_scrap(stats.scrap_value, GameRules.salvage_multiplier(), cargo.unload() if cargo else 0)
	while total > 0:
		var piece := mini(total, WRECK_PIECE_VALUE)
		total -= piece
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(0.0, stats.radius * 2.0)
		ScrapPickup.spawn(get_tree(), global_position + offset, piece)
