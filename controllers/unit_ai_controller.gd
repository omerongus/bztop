class_name UnitAIController
extends Controller
## AI Strategy for a single unit. A StateMachine of AIStates decides intent;
## this class provides the shared senses and motor skills they use
## (target selection, line of sight, pathing, aiming, firing discipline).

const STATES := {
	&"idle": preload("res://ai/states/idle_state.gd"),
	&"chase": preload("res://ai/states/chase_state.gd"),
	&"attack": preload("res://ai/states/attack_state.gd"),
	&"retreat": preload("res://ai/states/retreat_state.gd"),
}
const REPATH_INTERVAL := 0.25
const REPATH_DISTANCE := 32.0

@export var profile: AIProfile

var unit: Unit
var target: Unit
var home := Vector2.ZERO
var machine: StateMachine
var has_retreated := false

var _sense_timer := 0.0
var _repath_timer := 0.0
var _nav_goal := Vector2.INF
var _aim_error := 0.0


static func create(p_profile: AIProfile) -> UnitAIController:
	var controller := UnitAIController.new()
	controller.name = "AIController"
	controller.profile = p_profile
	return controller


func attach(p_unit: Node2D) -> void:
	unit = p_unit as Unit
	home = unit.global_position
	if machine:
		machine.queue_free()
	machine = StateMachine.new()
	machine.name = "StateMachine"
	add_child(machine)
	for id in STATES:
		var state := machine.add_state(id, STATES[id].new()) as AIState
		state.ai = self
	machine.start(&"idle")
	if not unit.health.damaged.is_connected(_on_damaged):
		unit.health.damaged.connect(_on_damaged)


func update_intent(_unit: Node2D, delta: float) -> void:
	clear_intent()
	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = profile.reaction_time
		_aim_error = deg_to_rad(randf_range(-profile.aim_error_deg, profile.aim_error_deg))
		_update_target()
	if not has_target():
		target = null
	machine.physics_update(delta)


func state_id() -> StringName:
	return machine.current_id if machine else &""


# --- Senses -----------------------------------------------------------------

func has_target() -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion()


func distance_to_target() -> float:
	return unit.global_position.distance_to(target.global_position)


func is_enemy(other: Unit) -> bool:
	return other != unit and other.team != unit.team and other.team != Team.Id.NEUTRAL


func has_line_of_sight(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(unit.global_position, point, Layers.WORLD)
	return unit.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func should_retreat() -> bool:
	return not has_retreated and profile.retreat_health_ratio > 0.0 \
		and unit.health.ratio() < profile.retreat_health_ratio


func _update_target() -> void:
	# Keep a known target until it gets too far away (we chase it around cover).
	if has_target() and distance_to_target() <= profile.lose_target_range:
		var nearest := _nearest_visible_enemy()
		if nearest and nearest != target \
				and unit.global_position.distance_to(nearest.global_position) < distance_to_target() * 0.6:
			target = nearest  # switch only to a clearly closer threat
		return
	target = _nearest_visible_enemy()


func _nearest_visible_enemy() -> Unit:
	var best: Unit = null
	var best_dist := profile.sight_range
	for node in unit.get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var other := node as Unit
		if other == null or not is_enemy(other):
			continue
		var dist := unit.global_position.distance_to(other.global_position)
		if dist < best_dist and has_line_of_sight(other.global_position):
			best = other
			best_dist = dist
	return best


func _on_damaged(_amount: float, source: Node) -> void:
	# Fight back against whoever shoots us, even from outside sight range.
	var attacker := source as Unit
	if attacker and is_instance_valid(attacker) and is_enemy(attacker):
		if not has_target() or distance_to_target() > unit.global_position.distance_to(attacker.global_position):
			target = attacker


# --- Movement ---------------------------------------------------------------

## Direction toward `goal` following the navigation mesh (straight line as fallback).
func navigate_to(goal: Vector2) -> Vector2:
	var agent := unit.nav_agent
	if agent == null:
		return (goal - unit.global_position).normalized()
	_repath_timer -= get_physics_process_delta_time()
	if _repath_timer <= 0.0 or _nav_goal.distance_to(goal) > REPATH_DISTANCE:
		agent.target_position = goal
		_nav_goal = goal
		_repath_timer = REPATH_INTERVAL
	var next := agent.get_next_path_position()
	var dir := next - unit.global_position
	if dir.length() < 4.0:
		dir = goal - unit.global_position
	return dir.normalized()


## Push away from nearby allies so squads don't clump into one blob.
func separation() -> Vector2:
	var push := Vector2.ZERO
	var radius := profile.separation_radius
	for node in unit.get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var other := node as Unit
		if other == null or other == unit or other.team != unit.team:
			continue
		var offset := unit.global_position - other.global_position
		var dist := offset.length()
		if dist > 0.01 and dist < radius:
			push += offset / dist * (1.0 - dist / radius)
	return push


# --- Weapons ----------------------------------------------------------------

func aim_at_target() -> void:
	var origin := unit.turret.global_position
	var point := target.global_position
	if profile.lead_targets and unit.primary and unit.primary.data:
		point = AimMath.intercept_point(origin, point, target.velocity, unit.primary.data.projectile_speed)
	aim_point = origin + (point - origin).rotated(_aim_error)


func fire_if_aimed() -> void:
	var origin := unit.turret.global_position
	var desired := (aim_point - origin).angle()
	var error := absf(angle_difference(unit.turret.global_rotation, desired))
	if error > deg_to_rad(profile.fire_angle_tolerance_deg) or not _line_of_fire_clear():
		return
	fire_primary = true
	fire_secondary = distance_to_target() <= profile.secondary_range


## True when the first thing along the shot line is not an ally or a wall.
func _line_of_fire_clear() -> bool:
	var query := PhysicsRayQueryParameters2D.create(unit.turret.global_position, target.global_position,
		Layers.WORLD | Layers.UNITS, [unit.get_rid()])
	var hit := unit.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var other := hit.collider as Unit
	return other != null and (other == target or is_enemy(other))
