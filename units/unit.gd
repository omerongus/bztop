class_name Unit
extends CharacterBody2D
## Base for every mobile unit. Behaviour is composed from child components
## (HoverMotor, later Health/Weapon...) and driven by a Controller (Strategy),
## so the same scene works for the player and for the AI.

@export var stats: UnitStats
@export var team: Team.Id = Team.Id.BLUE

@onready var motor: HoverMotor = $HoverMotor
@onready var hull: Node2D = $Hull
@onready var turret: Node2D = $Turret

var controller: Controller


func _ready() -> void:
	motor.stats = stats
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
		hull.rotation = rotate_toward(hull.rotation, move_dir.angle(), stats.hull_turn_speed * delta)
	var aim_angle := (aim - turret.global_position).angle()
	turret.rotation = rotate_toward(turret.rotation, aim_angle, stats.turret_turn_speed * delta)
