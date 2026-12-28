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
## A vehicle at least this fast (px/s) that hits an enemy pilot runs it over.
const RUN_OVER_SPEED := 90.0
## Online guest: how fast a copy catches up with the host's state (1/s).
const NET_SMOOTHING := 15.0
## Online guest: farther than this (px) from the host's position, a copy jumps there.
const NET_SNAP := 200.0
## The ground under a unit is looked up every this many physics frames.
const TERRAIN_FRAMES := 3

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
## Hull pivot: its rotation is the heading of the body on the ground (the
## view draws the hull from it).
@onready var hull: Node2D = $Hull
## Turret pivot; rotates toward the aim point and carries the weapons.
@onready var turret: Node2D = $Turret
## Weapon fired by fire_primary (optional).
@onready var primary: WeaponComponent = get_node_or_null("Turret/PrimaryWeapon")
## Weapon fired by fire_secondary (optional).
@onready var secondary: WeaponComponent = get_node_or_null("Turret/SecondaryWeapon")
## Path-finding agent used by AI movement (optional).
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavAgent")
## Lets the player get out and back in (optional: vehicles only; see Crew).
@onready var cockpit: Cockpit = _enabled_cockpit()

## Who drives this unit (player, AI, or null for an empty vehicle).
var controller: Controller
## Team this unit passes for, or -1: a vehicle stolen from that team keeps
## its colours, and that team's AI leaves it alone until it attacks (reveal()).
var disguise_team := -1
## Name of the Respawner that put this unit on the map ("" = none did), so that
## a mission can mean this one unit (TutorialMission.fatal).
var placed_by := ""
## Share of its value (UnitStats.scrap_value) this unit's wreck leaves, on top
## of the salvage rule; carried cargo always drops whole. ENDLESS lowers it
## for the Brood, who cost nothing (SiegeProfile.brood_salvage), and for the
## player's free respawned tank (Respawner.wreck_salvage).
var salvage_factor := 1.0
## Top speed factor from run upgrades (ENDLESS); 1.0 = none.
var speed_bonus := 1.0
## Sight radius factor from run upgrades (ENDLESS); 1.0 = none.
var vision_multiplier := 1.0
## Ground under the unit (null = open ground); updated every TERRAIN_FRAMES.
var terrain: TerrainType
## Physics frames until the ground under the unit is looked up again.
var _terrain_wait := 0
## Online guest: where the host last put this unit (INF = not yet), and its
## hull and turret turns (NetSync); the copy glides there.
var net_position := Vector2.INF
var net_hull := 0.0
var net_turret := 0.0
## Online guest: whether someone drives this vehicle on the host (copies have
## no controller; see Cockpit.is_empty).
var net_crewed := false
## Online guest: whether the host's unit takes orders (SelectionManager).
var net_commandable := false


func _ready() -> void:
	add_to_group(ALL_GROUP)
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
	WorldView.attach(self, view_kind())
	EventBus.unit_spawned.emit(self)


func _enabled_cockpit() -> Cockpit:
	var node := get_node_or_null("Cockpit") as Cockpit
	return node if node and node.enabled else null


## How the view presents this unit (WorldView.KIND_*). Override for special
## units (e.g. the Foundry).
func view_kind() -> StringName:
	return WorldView.KIND_UNIT


## Whether the unit may move now. Override for units that sometimes can't
## (e.g. a deployed Foundry).
func can_drive() -> bool:
	return true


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
		EventBus.pilot_changed.emit(self)
	if controller is PlayerController and (controller as PlayerController).is_local():
		add_to_group(PLAYER_GROUP)
		EventBus.player_unit_changed.emit(self)
	elif is_in_group(PLAYER_GROUP):
		remove_from_group(PLAYER_GROUP)


## Whether the unit has a weapon that can fire (Q selects these; the
## commander counts them as combat units unless they hold position).
func is_armed() -> bool:
	return (primary != null and primary.data != null) or (secondary != null and secondary.data != null)


## Whether the unit can move at all (structures can't).
func is_mobile() -> bool:
	return stats != null and stats.max_speed > 0.0


func is_player_controlled() -> bool:
	return controller is PlayerController


func _physics_process(delta: float) -> void:
	if NetSession.is_guest(get_tree()):
		_follow_host(delta)
		return
	var move_dir := Vector2.ZERO
	var boost := false
	var aim := turret.global_position + Vector2.RIGHT.rotated(turret.global_rotation)
	if controller:
		controller.update_intent(self, delta)
		move_dir = controller.move_dir
		boost = controller.boost
		aim = controller.aim_point
	if not can_drive():
		move_dir = Vector2.ZERO
		boost = false

	_terrain_wait -= 1
	if _terrain_wait <= 0:
		_terrain_wait = TERRAIN_FRAMES
		_apply_terrain()
	velocity = motor.step(velocity, move_dir, boost, delta) if is_mobile() else Vector2.ZERO  # structures don't drift
	var speed := velocity.length()
	move_and_slide()
	if speed >= RUN_OVER_SPEED and not stats.on_foot:
		_run_over_pilots()

	if move_dir != Vector2.ZERO:
		hull.rotation = wrapf(rotate_toward(hull.rotation, move_dir.angle(), stats.hull_turn_speed * delta), -PI, PI)
	var aim_angle := (aim - turret.global_position).angle()
	turret.rotation = wrapf(rotate_toward(turret.rotation, aim_angle, stats.turret_turn_speed * delta), -PI, PI)

	if controller:
		if controller.fire_primary and primary:
			primary.try_fire(ammo, team, self, aim)
		if controller.fire_secondary and secondary:
			secondary.try_fire(ammo, team, self, aim)


## Online guest: the copy glides to the host's state. Your own body aims its
## turret right away (and its controller sends your input to the host).
func _follow_host(delta: float) -> void:
	if net_position == Vector2.INF:
		return
	var k := 1.0 - exp(-NET_SMOOTHING * delta)
	if global_position.distance_to(net_position) > NET_SNAP:
		global_position = net_position
	else:
		global_position = global_position.lerp(net_position, k)
	hull.rotation = lerp_angle(hull.rotation, net_hull, k)
	if controller:
		controller.update_intent(self, delta)
		var aim_angle := (controller.aim_point - turret.global_position).angle()
		turret.rotation = wrapf(rotate_toward(turret.rotation, aim_angle, stats.turret_turn_speed * delta), -PI, PI)
	else:
		turret.rotation = lerp_angle(turret.rotation, net_turret, k)


## Kills the enemy pilots this vehicle just drove into.
func _run_over_pilots() -> void:
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider() as Unit
		if other and other.stats.on_foot and other.team != team:
			other.health.take_damage(other.health.max_health * 10.0, self)


## Applies the ground under the unit to its speed and weapons.
func _apply_terrain() -> void:
	terrain = Terrain.at(get_tree(), global_position)
	motor.speed_multiplier = Terrain.speed_multiplier(terrain) \
		* Terrain.slope_speed(Terrain.heights(get_tree()), global_position, velocity) \
		* speed_bonus
	for weapon in [primary, secondary]:
		if weapon:
			weapon.extra_spread_deg = Terrain.spread_penalty_deg(terrain)
			weapon.range_multiplier = Terrain.range_multiplier(terrain)


func _on_weapon_fired(weapon: WeaponComponent, direction: Vector2) -> void:
	if not NetSession.is_guest(get_tree()):
		velocity -= direction * weapon.data.recoil
	if controller is PlayerController and (controller as PlayerController).is_local() and weapon.data.fire_shake > 0.0:
		EventBus.camera_shake_requested.emit(weapon.data.fire_shake, global_position)


func _on_damaged(_amount: float, source: Node) -> void:
	# Hit feedback is drawn by the view (see the unit's visual). Damage from a
	# disguised vehicle of another team blows its cover.
	var attacker := source as Unit
	if attacker and is_instance_valid(attacker) and attacker.disguise_team >= 0 and attacker.team != team:
		attacker.reveal()


## Team whose colours this unit shows (its disguise, or its own).
func look_team() -> Team.Id:
	return disguise_team as Team.Id if disguise_team >= 0 else team


## Whether units of `other_team` take this unit for one of their own.
func passes_for(other_team: Team.Id) -> bool:
	return disguise_team >= 0 and disguise_team == other_team


## Drops the disguise: the team it fooled treats it as an enemy again.
func reveal() -> void:
	if disguise_team < 0:
		return
	var fooled := disguise_team
	disguise_team = -1
	if is_player_controlled():
		PlayerController.tell(self, "Cover blown! %s units attack you now" % Team.Id.keys()[fooled].capitalize(), global_position, true)


func _on_died() -> void:
	_drop_wreck_scrap()
	WorldView.effect(get_tree(), WorldView.EFFECT_EXPLOSION, global_position,
		{radius = stats.radius * 3.0, color = Team.color_of(team).lightened(0.4), duration = 0.6})
	EventBus.camera_shake_requested.emit(14.0, global_position)
	if cockpit:
		cockpit.eject(true)  # the player bails out of a destroyed vehicle
	destroyed.emit(self)
	EventBus.unit_destroyed.emit(self)
	queue_free()


## Leaves scrap where the unit died: its value times the salvage rule, plus
## any carried cargo, in pieces of up to WRECK_PIECE_VALUE.
func _drop_wreck_scrap() -> void:
	var total := GameRules.wreck_scrap(stats.scrap_value, GameRules.salvage_multiplier() * salvage_factor, cargo.unload() if cargo else 0)
	while total > 0:
		var piece := mini(total, WRECK_PIECE_VALUE)
		total -= piece
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(0.0, stats.radius * 2.0)
		ScrapPickup.spawn(get_tree(), global_position + offset, piece)
