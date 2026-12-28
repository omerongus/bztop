class_name UnitAIController
extends Controller
## AI Strategy for a single unit. A StateMachine of AIStates decides intent;
## this class provides the shared senses and motor skills they use
## (perception, target memory, pathing, aiming, firing discipline).
##
## Perception is limited: the unit sees enemies only inside its view cone
## (centred on the turret) and sight range, or very close by (awareness radius),
## and always needs line of sight. When it loses sight of its target it goes to
## the last known position and forgets the target after `memory_duration`.

## Combat state id -> script. Subclasses provide their own set via _state_scripts().
const COMBAT_STATES := {
	&"idle": preload("res://ai/states/idle_state.gd"),
	&"chase": preload("res://ai/states/chase_state.gd"),
	&"attack": preload("res://ai/states/attack_state.gd"),
	&"retreat": preload("res://ai/states/retreat_state.gd"),
	&"move": preload("res://ai/states/move_state.gd"),
}
## Seconds between navigation path recalculations while the goal stays put.
## Path queries are not free, so we don't recompute every frame.
const REPATH_INTERVAL := 0.25
## If the navigation goal moves more than this many pixels since the last path
## was computed (e.g. a moving target), recompute immediately instead of
## waiting for REPATH_INTERVAL.
const REPATH_DISTANCE := 32.0
## Seconds between re-plans of a fastest route (it also re-plans when the
## goal moves): units get pushed off it, and obstacles appear.
const ROUTE_REPLAN_INTERVAL := 1.5
## Distance (px) at which a fastest-route waypoint counts as passed.
const ROUTE_WAYPOINT_REACHED := 36.0
## A unit under way that moves less than STUCK_DISTANCE px in STUCK_SECONDS
## pushes against something that is not on the navigation mesh (a parked ally):
## it goes sideways for SIDESTEP_SECONDS, longer and to the other side each time.
const STUCK_DISTANCE := 20.0
const STUCK_SECONDS := 1.5
const SIDESTEP_SECONDS := 0.7
const MAX_SIDESTEP_TRIES := 4
## Group of buildings that AI units may target (see Foundry).
const BUILDING_GROUP := "buildings"
## Units returning to base spread randomly within this radius (px) of the
## Foundry's service point.
const RALLY_SPREAD := 50.0
## Distance (px) from the scan point used to steer the turret while sweeping.
const SCAN_AIM_DISTANCE := 200.0

## Behaviour tuning (perception, combat, movement, retreat).
@export var profile: AIProfile

## The unit this controller drives (set in attach()).
var unit: Unit
## Current enemy of interest: a unit, or a building (e.g. a Foundry) when no
## enemy unit is visible. May be out of sight: see `target_visible`.
var target: Node2D
## Whether `target` was visible at the last perception update.
var target_visible := false
## Where `target` was last seen (or last shot us from).
var last_known_position := Vector2.ZERO
## Spawn position; idle units return here.
var home := Vector2.ZERO
## Runs the AIStates (idle, chase, attack, retreat).
var machine: StateMachine
## True once this unit has retreated; it then fights to the death.
var has_retreated := false

## The last order given to this unit (null = acting on its own).
var order: Order
## Destination of the current MoveOrder.
var move_goal := Vector2.ZERO
## How the current MoveOrder is carried out (see MoveMode).
var move_mode := MoveMode.Id.RUSH
## True until the current MoveOrder's goal is reached (a SWEEP move resumes
## after each fight on the way).
var move_active := false
## Unit being escorted (FollowOrder); `home` tracks it every frame.
var leader: Node2D
## This unit's slot relative to `leader`.
var follow_offset := Vector2.ZERO
## HoldOrder: behave like a Sentry (never chase) regardless of the profile.
var hold_override := false
## AttackOrder: keep this target no matter what (no switching, leash or memory loss).
var target_locked := false

## Countdown to the next perception update (profile.reaction_time).
var _sense_timer := 0.0
## Seconds since `target` was last seen.
var _time_since_seen := 0.0
## Countdown to the next forced path recalculation (REPATH_INTERVAL).
var _repath_timer := 0.0
## Goal the current navigation path was computed for.
var _nav_goal := Vector2.INF
## Fastest route being followed by navigate_to(goal, true), its goal, the
## index of the next waypoint and the countdown to the next re-plan.
var _route := PackedVector2Array()
var _route_goal := Vector2.INF
var _route_index := 0
var _route_timer := 0.0
## Where it was last seen moving, for how long it has not moved since, and the
## physics frame of the last navigate_to().
var _moved_from := Vector2.INF
var _still_time := 0.0
var _under_way_frame := -1
## Sidestep in progress: seconds left, side (1 right, -1 left) and how many so far.
var _sidestep_left := 0.0
var _sidestep_side := 1.0
var _sidestep_tries := 0
## Current aim offset as a fraction (-1..1) of the current spread, re-rolled
## each perception update. Scaled by AimMath.aim_spread_deg() when aiming.
var _aim_error := 0.0
## Direction the idle turret sweep is pointing, in radians.
var _scan_angle := 0.0


## States this controller runs (id -> script). Override in specialised controllers.
func _state_scripts() -> Dictionary:
	return COMBAT_STATES


## State the machine starts in. Override together with _state_scripts().
func _initial_state() -> StringName:
	return &"idle"


func attach(p_unit: Node2D) -> void:
	unit = p_unit as Unit
	home = unit.global_position
	_scan_angle = unit.turret.global_rotation
	if machine:
		machine.queue_free()
	machine = StateMachine.new()
	machine.name = "StateMachine"
	add_child(machine)
	var scripts := _state_scripts()
	for id in scripts:
		var state := machine.add_state(id, scripts[id].new()) as AIState
		state.ai = self
	machine.start(_initial_state())
	if not unit.health.damaged.is_connected(_on_damaged):
		unit.health.damaged.connect(_on_damaged)


func update_intent(_unit: Node2D, delta: float) -> void:
	clear_intent()
	_time_since_seen += delta
	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = profile.reaction_time
		_aim_error = randf_range(-1.0, 1.0)
		_perceive()
	_update_order_state()
	if has_target() and not target_visible and not target_locked and _time_since_seen > profile.memory_duration:
		forget_target()
	machine.physics_update(delta)


func _update_order_state() -> void:
	if leader:
		if is_instance_valid(leader) and not leader.is_queued_for_deletion():
			home = leader.global_position + follow_offset
		else:
			leader = null  # leader died: guard where we are
			home = unit.global_position
	if target_locked and not has_target():
		target_locked = false  # ordered target destroyed: guard here
		home = unit.global_position


## True when the current target is too far from home to keep chasing.
func beyond_leash() -> bool:
	return not target_locked and home.distance_to(target_position()) > profile.leash_radius


func state_id() -> StringName:
	return machine.current_id if machine else &""


# --- Orders (see ai/orders) -------------------------------------------------

## Name of the standing order shaping the unit's behaviour ("" = none), for HUD/debug.
func order_label() -> String:
	if target_locked:
		return "attack"
	if leader:
		return "follow"
	if hold_override:
		return "hold"
	if move_active:
		return MoveMode.label(move_mode).to_lower()
	return ""


## Whether the player/commander can give this unit orders. Structures that
## can't move (Gun Towers) don't; specialised AIs may opt out too.
func accepts_orders() -> bool:
	return unit.is_mobile()


func give_order(new_order: Order) -> void:
	order = new_order
	new_order.apply(self)


## State entered when a MoveOrder arrives. Specialised AIs override it
## (e.g. Harvesters go back to work).
func after_move_state() -> StringName:
	return &"idle"


## State that carries out Follow and Hold orders (it must move the unit to
## `home` when it's away from it).
func guard_state() -> StringName:
	return &"idle"


## True when the unit must not chase: a defensive profile or a HoldOrder.
func holds_position() -> bool:
	return profile.holds_position or hold_override


func order_move(destination: Vector2, mode := MoveMode.Id.RUSH) -> void:
	_clear_order_state()
	forget_target()
	move_goal = reachable_point(destination)
	move_mode = mode if can_sweep() else MoveMode.Id.RUSH
	move_active = true
	machine.transition_to(&"move")


## The closest point to `point` on the navigation mesh (a goal inside a wall
## or a lake could never be reached), or `point` itself without a mesh.
func reachable_point(point: Vector2) -> Vector2:
	var agent := unit.nav_agent
	if agent == null:
		return point
	var map := agent.get_navigation_map()
	if not map.is_valid() or NavigationServer2D.map_get_iteration_id(map) == 0:
		return point
	return NavigationServer2D.map_get_closest_point(map, point)


## Whether this unit can fight its way along a SWEEP move (armed, with the
## combat states). Others always rush.
func can_sweep() -> bool:
	return unit.is_armed() and machine.states.has(&"chase")


## Called by the combat states when a fight is over: a SWEEP move that was
## interrupted carries on toward its goal. Returns true when it does.
func resume_move() -> bool:
	if not move_active or has_target():
		return false
	machine.transition_to(&"move")
	return true


func order_attack(enemy: Node2D) -> void:
	_clear_order_state()
	_set_target(enemy, can_see(enemy))
	target_locked = true
	machine.transition_to(&"chase")


func order_follow(new_leader: Node2D, offset: Vector2) -> void:
	_clear_order_state()
	leader = new_leader
	follow_offset = offset
	home = leader.global_position + offset
	machine.transition_to(guard_state())


func order_hold() -> void:
	_clear_order_state()
	hold_override = true
	home = unit.global_position
	machine.transition_to(guard_state())


## Go next to the Foundry (inside its repair/rearm aura) and guard there.
func order_return() -> void:
	var foundry := Foundry.nearest(unit.get_tree(), unit.team, unit.global_position)
	if foundry == null:
		return
	var spread := Vector2.from_angle(randf() * TAU) * randf() * RALLY_SPREAD
	order_move(foundry.service_point() + spread)


func _clear_order_state() -> void:
	move_active = false
	leader = null
	hold_override = false
	target_locked = false


# --- Perception -------------------------------------------------------------

func has_target() -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion()


func forget_target() -> void:
	target = null
	target_visible = false


## The target's real position when visible, otherwise where it was last seen.
func target_position() -> Vector2:
	return target.global_position if target_visible else last_known_position


func distance_to_target() -> float:
	return unit.global_position.distance_to(target_position())


## True for any hostile thing with a `team` (units and buildings).
func is_enemy(other: Node2D) -> bool:
	if other == null or other == unit:
		return false
	if other is Unit and (other as Unit).passes_for(unit.team):
		return false  # a disguised (stolen) vehicle, until it attacks
	var other_team = other.get("team")
	return other_team != null and other_team != unit.team and other_team != Team.Id.NEUTRAL


## View cone + range + awareness radius + line of sight.
func can_see(other: Node2D) -> bool:
	var exclude: Array[RID] = []
	if other is CollisionObject2D:
		exclude.append((other as CollisionObject2D).get_rid())  # a building must not block sight of itself
	var above := Terrain.height_at(unit.get_tree(), unit.global_position) - Terrain.height_at(unit.get_tree(), other.global_position)
	var sight := profile.sight_range * Terrain.sight_multiplier(unit.terrain) * Terrain.sight_bonus(above)
	return Vision.in_view(unit.global_position, unit.turret.global_rotation, other.global_position,
			sight, profile.view_angle_deg, profile.awareness_radius) \
		and has_line_of_sight(other.global_position, exclude)


## True when no wall or rise of the ground blocks the straight line from the unit to `point`
## (colliders in `exclude` are ignored).
func has_line_of_sight(point: Vector2, exclude: Array[RID] = []) -> bool:
	var query := PhysicsRayQueryParameters2D.create(unit.global_position, point, Layers.WORLD, exclude)
	return unit.get_world_2d().direct_space_state.intersect_ray(query).is_empty() \
		and Terrain.line_of_sight(unit.get_tree(), unit.global_position, point)


func should_retreat() -> bool:
	return not has_retreated and profile.retreat_health_ratio > 0.0 \
		and unit.health.ratio() < profile.retreat_health_ratio


func _perceive() -> void:
	if not has_target():
		forget_target()
	if target_locked and has_target():
		target_visible = can_see(target)
		_mark_seen()  # an ordered target is always tracked
		return
	var nearest := _nearest_visible_enemy()
	if has_target():
		target_visible = can_see(target)
		if target_visible:
			_mark_seen()
		# Switch only to a visible threat that is clearly closer.
		if nearest and nearest != target and unit.global_position.distance_to(nearest.global_position) \
				< unit.global_position.distance_to(target.global_position) * 0.6:
			_set_target(nearest, true)
	elif nearest:
		_set_target(nearest, true)


func _set_target(new_target: Node2D, visible: bool) -> void:
	target = new_target
	target_visible = visible
	_mark_seen()


func _mark_seen() -> void:
	last_known_position = target.global_position
	_time_since_seen = 0.0


## Nearest visible enemy unit; if there is none, the nearest visible enemy
## building (so units at an enemy base attack it once its defenders are gone).
## A Foundry is both a unit and a building: it counts as a building here.
func _nearest_visible_enemy() -> Node2D:
	var best := _nearest_visible_in(Unit.ALL_GROUP, BUILDING_GROUP)
	return best if best else _nearest_visible_in(BUILDING_GROUP)


## Nearest visible enemy in `group`, skipping members of `skip_group`.
func _nearest_visible_in(group: String, skip_group := "") -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for node in unit.get_tree().get_nodes_in_group(group):
		var other := node as Node2D
		if other == null or not is_enemy(other) or other.is_queued_for_deletion() \
				or (skip_group != "" and other.is_in_group(skip_group)):
			continue
		var dist := unit.global_position.distance_to(other.global_position)
		if dist < best_dist and can_see(other):
			best = other
			best_dist = dist
	return best


## Being shot reveals the attacker's position, even from outside the view cone.
func _on_damaged(_amount: float, source: Node) -> void:
	var attacker := source as Unit
	if attacker == null or not is_instance_valid(attacker) or not is_enemy(attacker):
		return
	if not has_target() or not target_visible or attacker == target:
		target = attacker
		target_visible = can_see(attacker)
		_mark_seen()


# --- Movement ---------------------------------------------------------------

## Direction toward `goal`: along the shortest route (navigation mesh,
## straight through slow terrain), or with `fastest` along the quickest route
## around slow terrain (NavRegion.fast_route). Straight line as a fallback.
## Sideways for a moment when something on the way holds the unit.
func navigate_to(goal: Vector2, fastest := false) -> Vector2:
	return _around_blocker(_direction_to(goal, fastest), get_physics_process_delta_time())


## `dir`, or a sidestep when the unit has been under way without moving.
func _around_blocker(dir: Vector2, delta: float) -> Vector2:
	var pos := unit.global_position
	var frame := Engine.get_physics_frames()
	if frame > _under_way_frame + 1:  # it was standing on purpose
		_sidestep_left = 0.0
		_sidestep_tries = 0
		_moved_from = Vector2.INF
	_under_way_frame = frame
	if _sidestep_left > 0.0:
		_sidestep_left -= delta
		_moved_from = Vector2.INF
		return dir.rotated(_sidestep_side * PI / 2.0)
	if pos.distance_to(_moved_from) > STUCK_DISTANCE:
		if _moved_from.is_finite():
			_sidestep_tries = 0  # free again
		_moved_from = pos
		_still_time = 0.0
	_still_time += delta
	if _still_time >= STUCK_SECONDS:
		# First to the side the allies around push it to.
		_sidestep_side = -_sidestep_side if _sidestep_tries > 0 else (1.0 if dir.cross(separation()) >= 0.0 else -1.0)
		_sidestep_tries = mini(_sidestep_tries + 1, MAX_SIDESTEP_TRIES)
		_sidestep_left = SIDESTEP_SECONDS * _sidestep_tries
	return dir


func _direction_to(goal: Vector2, fastest: bool) -> Vector2:
	if fastest:
		var dir := _follow_route(goal)
		if dir != Vector2.ZERO:
			return dir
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


## The fastest route currently followed (empty when none), from the next waypoint on.
func current_route() -> PackedVector2Array:
	if _route.is_empty() or _route_index >= _route.size():
		return PackedVector2Array()
	return _route.slice(_route_index)


## Direction to the next waypoint of the fastest route to `goal`
## (re-planned when the goal moves or every ROUTE_REPLAN_INTERVAL).
## ZERO when there is no route (the caller falls back to the mesh).
func _follow_route(goal: Vector2) -> Vector2:
	_route_timer -= get_physics_process_delta_time()
	if _route_timer <= 0.0 or _route_goal.distance_to(goal) > REPATH_DISTANCE:
		_route = NavRegion.fast_route(unit.get_tree(), unit.global_position, goal)
		_route_goal = goal
		_route_index = 1
		_route_timer = ROUTE_REPLAN_INTERVAL
	var pos := unit.global_position
	while _route_index < _route.size() - 1 and pos.distance_to(_route[_route_index]) < ROUTE_WAYPOINT_REACHED:
		_route_index += 1
	if _route_index >= _route.size() or pos.distance_to(_route[_route_index]) < ROUTE_WAYPOINT_REACHED:
		return Vector2.ZERO  # route done (it may end short of an unreachable goal): use the mesh
	return (_route[_route_index] - pos).normalized()


## Positions of the units of each team (Team.Id -> PackedVector2Array) in
## physics frame _positions_frame: every unit needs them every frame.
static var _positions := {}
static var _positions_frame := -1


static func _ally_positions(tree: SceneTree, team: Team.Id) -> PackedVector2Array:
	if _positions_frame != Engine.get_physics_frames():
		_positions_frame = Engine.get_physics_frames()
		_positions.clear()
		for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
			var other := node as Unit
			if other:
				if not _positions.has(other.team):
					_positions[other.team] = []
				_positions[other.team].append(other.global_position)
		for key in _positions:
			_positions[key] = PackedVector2Array(_positions[key])
	return _positions.get(team, PackedVector2Array())


## Push away from nearby allies so squads don't clump into one blob.
func separation() -> Vector2:
	var push := Vector2.ZERO
	var radius := profile.separation_radius
	var here := unit.global_position
	for ally in _ally_positions(unit.get_tree(), unit.team):
		var offset := here - ally
		if absf(offset.x) >= radius or absf(offset.y) >= radius:
			continue
		var dist := offset.length()  # 0: this unit itself
		if dist > 0.01 and dist < radius:
			push += offset / dist * (1.0 - dist / radius)
	return push


## Sweep the turret (and with it the view cone) around while looking for enemies.
func scan(delta: float) -> void:
	_scan_angle = wrapf(_scan_angle + profile.idle_scan_speed * delta, -PI, PI)
	aim_point = unit.turret.global_position + Vector2.from_angle(_scan_angle) * SCAN_AIM_DISTANCE


# --- Weapons ----------------------------------------------------------------

## Aims at the target with imperfect leading and an error that grows with the
## target's speed (see AIProfile: aim_error_deg, moving_target_error_deg, lead_accuracy).
func aim_at_target() -> void:
	var origin := unit.turret.global_position
	var point := target_position()
	var spread := profile.aim_error_deg
	if target_visible:
		spread = AimMath.aim_spread_deg(profile.aim_error_deg, profile.moving_target_error_deg,
			_target_velocity().length(), profile.moving_target_reference_speed)
		if profile.lead_targets and unit.primary and unit.primary.data:
			var ideal := AimMath.intercept_point(origin, point, _target_velocity(), unit.primary.data.projectile_speed)
			point = AimMath.partial_lead(point, ideal, profile.lead_accuracy)
	aim_point = origin + (point - origin).rotated(deg_to_rad(spread) * _aim_error)
	_scan_angle = unit.turret.global_rotation  # resume sweeping from here later


## The target's velocity (buildings don't move).
func _target_velocity() -> Vector2:
	var velocity = target.get("velocity")
	return velocity if velocity is Vector2 else Vector2.ZERO


## Sets the fire intents when the turret is on target and nothing friendly is in the way.
func fire_if_aimed() -> void:
	if not target_visible:
		return
	var origin := unit.turret.global_position
	var desired := (aim_point - origin).angle()
	var error := absf(angle_difference(unit.turret.global_rotation, desired))
	if error > deg_to_rad(profile.fire_angle_tolerance_deg) or not _line_of_fire_clear():
		return
	fire_primary = true
	fire_secondary = distance_to_target() <= profile.secondary_range


## True when the first thing along the shot line is the target or another
## enemy (unit or building), i.e. not an ally or a wall.
func _line_of_fire_clear() -> bool:
	if not Terrain.line_of_sight(unit.get_tree(), unit.turret.global_position, target.global_position):
		return false  # don't empty the magazine into a hillside
	var query := PhysicsRayQueryParameters2D.create(unit.turret.global_position, target.global_position,
		Layers.WORLD | Layers.UNITS, [unit.get_rid()])
	var hit := unit.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var other := hit.collider as Node2D
	return other != null and (other == target or is_enemy(other))
