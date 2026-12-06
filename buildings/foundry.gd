class_name Foundry
extends StaticBody2D
## A team's main base building: Harvesters unload scrap here, it builds units
## from scrap (ProductionQueue) and repairs/rearms nearby allies (ServiceAura).
## Losing it will lose the match (iteration 7).

## Emitted when a unit rolls out of this Foundry (after its controller is attached).
signal unit_built(unit: Unit)

## Group of every Foundry (see Foundry.nearest()).
const GROUP := "foundry"

## Owning team.
@export var team: Team.Id = Team.Id.BLUE
## Health when fully repaired.
@export var max_health := 1500.0
## Width and height of the building in px.
@export var size := Vector2(120, 120)
## Harvesters closer than this (px, from the centre) can unload.
@export var deposit_radius := 110.0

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

## Hit points; the Foundry is destroyed at 0.
@onready var health: HealthComponent = $Health
## Build queue for this Foundry.
@onready var production: ProductionQueue = $Production


## The closest Foundry of `team` to `pos`, or null if the team has none.
static func nearest(tree: SceneTree, team: Team.Id, pos: Vector2) -> Foundry:
	var best: Foundry = null
	for node in tree.get_nodes_in_group(GROUP):
		var foundry := node as Foundry
		if foundry and foundry.team == team and not foundry.health.is_dead \
				and (best == null or pos.distance_to(foundry.global_position) < pos.distance_to(best.global_position)):
			best = foundry
	return best


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(UnitAIController.BUILDING_GROUP)  # AI units may target it
	collision_layer = Layers.WORLD
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	add_child(shape)
	health.setup(max_health)
	health.died.connect(_on_died)
	production.team = team
	production.item_finished.connect(_on_item_built)


## Queues buildables[index]. Returns false when the index is invalid, the
## queue is full or the team can't afford it (see production.last_error).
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


## Credits the cargo of a unit standing next to the Foundry. Returns the amount unloaded.
func accept_cargo(cargo: CargoComponent) -> int:
	var economy := Economy.of(get_tree())
	if economy == null:
		return 0
	var amount := cargo.unload()
	economy.deposit(team, amount)
	return amount


func _on_died() -> void:
	Explosion.spawn(get_tree(), global_position, size.x, Team.color_of(team).lightened(0.4), 1.0)
	EventBus.camera_shake_requested.emit(20.0, global_position)
	EventBus.building_destroyed.emit(self)
	queue_free()


## Whether `point` is on the building (used to click it as an attack target).
func contains_point(point: Vector2) -> bool:
	return Rect2(global_position - size * 0.5, size).has_point(point)


func _draw() -> void:
	var color := Team.color_of(team)
	var r := Rect2(-size * 0.5, size)
	draw_rect(r, color.darkened(0.55))
	draw_rect(r, color, false, 3.0)
	draw_rect(r.grow(-size.x * 0.3), color.darkened(0.2))
	draw_arc(Vector2.ZERO, deposit_radius, 0.0, TAU, 48, Color(color, 0.2), 1.0)
