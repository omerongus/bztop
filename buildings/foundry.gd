class_name Foundry
extends Unit
## A team's mobile base. It is a slow vehicle (a Unit, so it is selected and
## ordered like any other) that deploys into a base building:
##   PACKED     drives; builds, repairs and takes scrap: nothing.
##   DEPLOYING  stopped, unfolding for `deploy_time` (clears its footprint).
##   DEPLOYED   a building: scrap is unloaded here (DropOff), it builds units
##              from scrap (ProductionQueue) and repairs/rearms nearby allies
##              (ServiceAura).
##   PACKING    folding up for `pack_time`, then PACKED.
## Maps start it PACKED (see `start_deployed`): picking where to deploy is the
## opening decision. Orders (FoundryController): Move = pack, drive, deploy on
## arrival; Hold = deploy here. Losing the last Foundry loses the match.

## Emitted when a unit rolls out of this Foundry (after its controller is attached).
signal unit_built(unit: Unit)
## Emitted when the Foundry changes Mode.
signal mode_changed(mode: Mode)

## Group of every Foundry (see Foundry.nearest()).
const GROUP := "foundry"
enum Mode { PACKED, DEPLOYING, DEPLOYED, PACKING }

## Width and height of the deployed building in px (its footprint).
@export var size := Vector2(120, 120)
## Seconds to unfold into a building.
@export var deploy_time := 5.0
## Seconds to fold back into a vehicle.
@export var pack_time := 3.0
## Start the match deployed (test scenes). Maps leave it off.
@export var start_deployed := false

## What this Foundry can build, in menu/hotkey order.
@export var buildables: Array[BuildableData] = []
## AI profile for built units whose BuildableData has none.
@export var default_ai_profile: AIProfile
## Where finished units appear, relative to the Foundry's centre.
@export var exit_offset := Vector2(110, 0)
## Where finished units gather afterwards (their AI "home"), relative to the centre.
@export var rally_offset := Vector2(240, 0)
## Units spread randomly within this radius (px) around the rally point.
@export var rally_spread := 90.0

## Build queue for this Foundry (runs only while deployed).
@onready var production: ProductionQueue = $Production
## Repair/rearm ring (active only while deployed).
@onready var aura: ServiceAura = $ServiceAura
## Scrap unloading point (active only while deployed).
@onready var drop_off: DropOff = $DropOff
@onready var _body: CollisionShape2D = $CollisionShape2D

## Current Mode.
var mode := Mode.PACKED
## Progress 0..1 of DEPLOYING or PACKING.
var mode_progress := 0.0
## Why the last deploy request was refused ("" = it wasn't).
var deploy_error := ""
## True while a finished deploy waits for units to leave the footprint.
var clearing_site := false

var _packed_shape: Shape2D
var _deployed_shape: RectangleShape2D


## The closest Foundry of `team` to `pos`, or null if the team has none.
static func nearest(tree: SceneTree, team: Team.Id, pos: Vector2) -> Foundry:
	var best: Foundry = null
	for node in tree.get_nodes_in_group(GROUP):
		var foundry := node as Foundry
		if foundry and foundry.team == team and not foundry.health.is_dead \
				and (best == null or pos.distance_to(foundry.global_position) < pos.distance_to(best.global_position)):
			best = foundry
	return best


## The Foundry of `team`, or null.
static func of_team(tree: SceneTree, team: Team.Id) -> Foundry:
	for node in tree.get_nodes_in_group(GROUP):
		if (node as Foundry).team == team and not node.is_queued_for_deletion():
			return node
	return null


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(UnitAIController.BUILDING_GROUP)  # AI units target it after the units around it
	_packed_shape = _body.shape
	_deployed_shape = RectangleShape2D.new()
	_deployed_shape.size = size
	super()
	production.team = team
	production.item_finished.connect(_on_item_built)
	_set_mode(Mode.DEPLOYED if start_deployed else Mode.PACKED)


func view_kind() -> StringName:
	return WorldView.KIND_FOUNDRY


func can_drive() -> bool:
	return mode == Mode.PACKED


func is_deployed() -> bool:
	return mode == Mode.DEPLOYED


## 0 = packed vehicle, 1 = deployed building (in between while (un)folding).
func deploy_ratio() -> float:
	match mode:
		Mode.DEPLOYED:
			return 1.0
		Mode.DEPLOYING:
			return mode_progress
		Mode.PACKING:
			return 1.0 - mode_progress
	return 0.0


## Starts deploying where the Foundry stands. Returns false (see
## `deploy_error`) when the ground there doesn't allow it.
func request_deploy() -> bool:
	if mode == Mode.DEPLOYING or mode == Mode.DEPLOYED:
		return true
	deploy_error = deploy_problem(global_position)
	if deploy_error != "":
		return false
	velocity = Vector2.ZERO
	_set_mode(Mode.DEPLOYING)
	return true


## Starts folding up (or cancels a deploy in progress).
func request_pack() -> void:
	if mode == Mode.DEPLOYED:
		_set_mode(Mode.PACKING)
	elif mode == Mode.DEPLOYING:
		_set_mode(Mode.PACKED)


## Why the Foundry can't deploy at `point` ("" = it can): its footprint must
## be on open ground, clear of walls, rocks, water and other buildings.
func deploy_problem(point: Vector2) -> String:
	return Placement.problem(self, point, _deployed_shape, [get_rid()])


## Ground outline the navigation mesh avoids while deployed (NavRegion).
func nav_outline() -> PackedVector2Array:
	var r := Rect2(global_position - size * 0.5, size)
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _physics_process(delta: float) -> void:
	super(delta)
	match mode:
		Mode.DEPLOYING:
			mode_progress = minf(mode_progress + delta / deploy_time, 1.0)
			_clear_site()
			if mode_progress >= 1.0:
				clearing_site = _units_on_site().size() > 0
				if not clearing_site:
					_set_mode(Mode.DEPLOYED)
		Mode.PACKING:
			mode_progress += delta / pack_time
			if mode_progress >= 1.0:
				_set_mode(Mode.PACKED)


func _set_mode(new_mode: Mode) -> void:
	var was_deployed := mode == Mode.DEPLOYED
	mode = new_mode
	mode_progress = 0.0
	clearing_site = false
	var deployed := mode == Mode.DEPLOYED
	production.paused = not deployed
	aura.enabled = deployed
	drop_off.enabled = deployed
	_body.set_deferred(&"shape", _deployed_shape if deployed else _packed_shape)
	if deployed:
		collision_layer = Layers.UNITS | Layers.WORLD  # blocks shots and sight like a building
		add_to_group(NavRegion.OBSTACLE_GROUP)
	else:
		collision_layer = Layers.UNITS
		remove_from_group(NavRegion.OBSTACLE_GROUP)
	if deployed != was_deployed and is_inside_tree():
		NavRegion.request_rebake(get_tree())
	mode_changed.emit(mode)


## Units (other than this Foundry) overlapping the deployed footprint.
func _units_on_site() -> Array[Unit]:
	var result: Array[Unit] = []
	var rect := Rect2(global_position - size * 0.5, size)
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit != self and rect.grow(unit.stats.radius).has_point(unit.global_position):
			result.append(unit)
	return result


## Asks allied AI units standing on the footprint to drive off it.
func _clear_site() -> void:
	for unit in _units_on_site():
		var ai := unit.controller as UnitAIController
		if unit.team != team or ai == null or not ai.accepts_orders() or ai.state_id() == &"move":
			continue
		var away := (unit.global_position - global_position)
		if away.length() < 1.0:
			away = Vector2.RIGHT
		ai.give_order(MoveOrder.new(global_position + away.normalized() * (size.length() * 0.5 + unit.stats.radius + 30.0)))


## Where units go to be repaired and rearmed: inside the ServiceAura, on the exit side.
func service_point() -> Vector2:
	return global_position + exit_offset.normalized() * aura.radius * 0.6


## Moves the rally point (where new units gather) to `point` (global).
func set_rally_point(point: Vector2) -> void:
	rally_offset = point - global_position


## Queues buildables[index]. Returns false when the index is invalid, the
## queue is full or the team can't afford it (see production.last_error).
## Orders can be queued while packed; they are built once deployed.
func build(index: int) -> bool:
	if index < 0 or index >= buildables.size():
		return false
	return production.enqueue(buildables[index])


## Queues `item` if this Foundry offers it. Returns false otherwise or when
## the queue refuses it (see production.last_error).
func build_item(item: BuildableData) -> bool:
	return buildables.has(item) and production.enqueue(item)


func _on_item_built(item: BuildableData) -> void:
	var profile := item.ai_profile if item.ai_profile else default_ai_profile
	var unit := UnitFactory.spawn(item.scene, team, global_position + exit_offset,
		SpawnLayers.units(get_tree()), UnitFactory.ControllerKind.AI, profile)
	var ai := unit.controller as UnitAIController
	if ai:
		var spread := Vector2.from_angle(randf() * TAU) * randf() * rally_spread
		ai.home = global_position + rally_offset + spread
	unit_built.emit(unit)


func _on_died() -> void:
	if mode == Mode.DEPLOYED:
		remove_from_group(NavRegion.OBSTACLE_GROUP)
		NavRegion.request_rebake(get_tree())
	EventBus.building_destroyed.emit(self)
	super()


## Whether `point` is on the Foundry (used to click it as an attack target).
func contains_point(point: Vector2) -> bool:
	if mode == Mode.PACKED:
		return point.distance_to(global_position) <= stats.radius
	return Rect2(global_position - size * 0.5, size).has_point(point)


## Whether this Foundry belongs to the human player.
func is_players() -> bool:
	var match_controller := MatchController.of(get_tree()) if is_inside_tree() else null
	return match_controller == null or match_controller.player_team == team
