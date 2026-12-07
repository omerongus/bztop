class_name MobileBuilding
extends Unit
## A building that drives: a slow vehicle (a Unit, so it is selected and
## ordered like any other) that deploys into a production building.
##   PACKED     drives; builds nothing.
##   DEPLOYING  stopped, unfolding for `deploy_time` (clears its footprint).
##   DEPLOYED   a building: it blocks shots and paths, and its
##              ProductionQueue builds the `buildables`.
##   PACKING    folding up for `pack_time`, then PACKED.
## Orders (MobileBuildingController): Move = pack, drive, deploy on arrival;
## Hold = deploy here. Subclasses add what the building does once deployed
## (_on_mode_set): the Foundry (base: scrap, repairs, match loss) and the
## Factory (advanced units).

## Emitted when a unit rolls out of this building (after its controller is attached).
signal unit_built(unit: Unit)
## Emitted when the building changes Mode.
signal mode_changed(mode: Mode)

## Group of every MobileBuilding (see of_team()).
const GROUP := "mobile_buildings"
enum Mode { PACKED, DEPLOYING, DEPLOYED, PACKING }

## Width and height of the deployed building in px (its footprint).
@export var size := Vector2(120, 120)
## Seconds to unfold into a building.
@export var deploy_time := 5.0
## Seconds to fold back into a vehicle.
@export var pack_time := 3.0
## Start the match deployed (test scenes). Maps leave it off.
@export var start_deployed := false

## What this building can build, in menu/hotkey order.
@export var buildables: Array[BuildableData] = []
## AI profile for built units whose BuildableData has none.
@export var default_ai_profile: AIProfile
## Where finished units appear, relative to the building's centre.
@export var exit_offset := Vector2(110, 0)
## Where finished units gather afterwards (their AI "home"), relative to the centre.
@export var rally_offset := Vector2(240, 0)
## Units spread randomly within this radius (px) around the rally point.
@export var rally_spread := 90.0

## Build queue (runs only while deployed).
@onready var production: ProductionQueue = $Production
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


## Every live MobileBuilding of `team` (Foundries and Factories).
static func of_team_all(tree: SceneTree, p_team: Team.Id) -> Array[MobileBuilding]:
	var result: Array[MobileBuilding] = []
	for node in tree.get_nodes_in_group(GROUP):
		var building := node as MobileBuilding
		if building and building.team == p_team and not building.is_queued_for_deletion() and not building.health.is_dead:
			result.append(building)
	return result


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
	return WorldView.KIND_MOBILE_BUILDING


## Name shown on the building and in the HUD ("Foundry", "Factory").
func display_name() -> String:
	return stats.display_name if stats else "Building"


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


## Starts deploying where the building stands. Returns false (see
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


## Why the building can't deploy at `point` ("" = it can): its footprint must
## be on open ground, clear of walls, rocks, water and other buildings.
func deploy_problem(point: Vector2) -> String:
	return Placement.problem(self, point, _deployed_shape, [get_rid()])


## How short of its goal a moving unit stops (MoveState.ARRIVE_DISTANCE).
const ARRIVE_DISTANCE: float = preload("res://ai/states/move_state.gd").ARRIVE_DISTANCE

## The closest point to `from` (within `max_radius` px) where the building
## could deploy with `slack` px to spare on every side (it stops up to
## MoveState.ARRIVE_DISTANCE short of its goal), searched in rings starting
## beyond that distance (a closer spot counts as reached without moving);
## Vector2.INF if there is none.
func nearest_deploy_spot(from: Vector2, max_radius := 480.0, step := 40.0, slack := ARRIVE_DISTANCE + 10.0) -> Vector2:
	var radius := ARRIVE_DISTANCE + step
	while radius <= max_radius:
		var samples := maxi(8, int(TAU * radius / step))
		for i in samples:
			var point := from + Vector2.from_angle(TAU * i / samples) * radius
			if _deployable_with_slack(point, slack):
				return point
		radius += step
	return Vector2.INF


func _deployable_with_slack(point: Vector2, slack: float) -> bool:
	for offset in [Vector2.ZERO, Vector2(slack, 0), Vector2(-slack, 0), Vector2(0, slack), Vector2(0, -slack)]:
		if deploy_problem(point + offset) != "":
			return false
	return true


## The deployed footprint as a world rectangle.
func footprint() -> Rect2:
	return Rect2(global_position - size * 0.5, size)


## Ground outline the navigation mesh avoids while deployed (NavRegion).
func nav_outline() -> PackedVector2Array:
	var r := footprint()
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _physics_process(delta: float) -> void:
	super(delta)
	if NetSession.is_guest(get_tree()):
		return  # a copy: the host deploys and packs it (net_set_mode)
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
	_on_mode_set(deployed)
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


## Hook: turn the deployed-only parts on or off.
func _on_mode_set(_deployed: bool) -> void:
	pass


## Units (other than this building) overlapping the deployed footprint.
func _units_on_site() -> Array[Unit]:
	var result: Array[Unit] = []
	var rect := footprint()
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


## Moves the rally point (where new units gather) to `point` (global).
func set_rally_point(point: Vector2) -> void:
	rally_offset = point - global_position
	if NetSession.is_guest(get_tree()):  # the host's building has the real rally point
		var sync := NetSync.of(get_tree())
		if sync:
			sync.send_base(self, &"rally", point)


## Queues buildables[index]. Returns false when the index is invalid, the
## queue is full, the item is locked or the team can't afford it (see
## production.last_error). Orders can be queued while packed; they are built
## once deployed.
func build(index: int) -> bool:
	if index < 0 or index >= buildables.size():
		return false
	if NetSession.is_guest(get_tree()):
		return _ask_host_to_build(buildables[index], index)
	return production.enqueue(buildables[index])


## Online guest: checks what it can (sets production.last_error like enqueue)
## and asks the host's building to queue item `index`.
func _ask_host_to_build(item: BuildableData, index: int) -> bool:
	production.last_error = ""
	var economy := Economy.of(get_tree())
	if TechTree.locked_by(get_tree(), team, item) != null:
		production.last_error = "locked"
	elif production.items.size() >= production.max_size:
		production.last_error = "full"
	elif economy == null or not economy.can_afford(team, item.cost):
		production.last_error = "scrap"
	if production.last_error != "":
		return false
	var sync := NetSync.of(get_tree())
	if sync:
		sync.send_base(self, &"build", index)
	return true


## Queues `item` if this building offers it. Returns false otherwise or when
## the queue refuses it (see production.last_error).
func build_item(item: BuildableData) -> bool:
	if NetSession.is_guest(get_tree()):
		return false  # online guest: the base can't be run from here yet
	return buildables.has(item) and production.enqueue(item)


## Cancels queued item `index` (-1: the last one) and refunds it. Returns it,
## or null. Online guest: asks the host (the queue updates from it).
func cancel_build(index := -1) -> BuildableData:
	var i := production.items.size() - 1 if index < 0 else index
	if i < 0 or i >= production.items.size():
		return null
	if NetSession.is_guest(get_tree()):
		var sync := NetSync.of(get_tree())
		if sync:
			sync.send_base(self, &"cancel", i)
		return production.items[i]
	return production.cancel_at(i)


## Online guest: takes the host's mode and its progress (NetSync).
func net_set_mode(new_mode: Mode, progress: float) -> void:
	if new_mode != mode:
		_set_mode(new_mode)
	mode_progress = progress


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


## Whether `point` is on the building (used to click it as an attack target).
func contains_point(point: Vector2) -> bool:
	if mode == Mode.PACKED:
		return point.distance_to(global_position) <= stats.radius
	return footprint().has_point(point)


## Whether this building belongs to the human player.
func is_players() -> bool:
	var match_controller := MatchController.of(get_tree()) if is_inside_tree() else null
	return match_controller == null or match_controller.player_team == team
