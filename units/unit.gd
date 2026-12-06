class_name Unit
extends CharacterBody2D
## Base for every mobile unit. Behaviour is composed from child components
## (HoverMotor, Health, Ammo, Weapons) and driven by a Controller (Strategy),
## so the same scene works for the player and for the AI.

signal destroyed(unit: Unit)

const PLAYER_GROUP := "player_unit"
const ALL_GROUP := "units"

@export var stats: UnitStats
@export var team: Team.Id = Team.Id.BLUE

@onready var motor: HoverMotor = $HoverMotor
@onready var health: HealthComponent = $Health
@onready var ammo: AmmoComponent = $Ammo
@onready var hull: Node2D = $Hull
@onready var turret: Node2D = $Turret
@onready var primary: WeaponComponent = get_node_or_null("Turret/PrimaryWeapon")
@onready var secondary: WeaponComponent = get_node_or_null("Turret/SecondaryWeapon")
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavAgent")

var controller: Controller
var _flash_tween: Tween


func _ready() -> void:
	add_to_group(ALL_GROUP)
	motor.stats = stats
	health.setup(stats.max_health)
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
	Explosion.spawn(get_tree(), global_position, stats.radius * 3.0, Team.color_of(team).lightened(0.4), 0.6)
	EventBus.camera_shake_requested.emit(14.0, global_position)
	destroyed.emit(self)
	EventBus.unit_destroyed.emit(self)
	queue_free()
