class_name NavRegion
extends NavigationRegion2D
## Bakes the navigation mesh at startup from the static colliders below this
## node (walls, rocks, blocking TerrainZones), so level edits never need a
## manual re-bake. Slow terrain is not part of the mesh: the shortest route
## goes straight through it. A TerrainRouter built from the same mesh gives
## the fastest route instead, around slow terrain (RUSH moves, see MoveMode).
## Things that become obstacles during the match (a deployed Foundry, a built
## structure) join OBSTACLE_GROUP with a `nav_outline()` and call
## NavRegion.request_rebake(); the mesh is rebuilt in the background.

## Group of nodes with `nav_outline() -> PackedVector2Array` cut out of the mesh.
const OBSTACLE_GROUP := "nav_obstacles"
## Group of every NavRegion.
const GROUP := "nav_region"

## Walkable area outline (world rectangle) before obstacles are cut out.
@export var bounds := Rect2(-1500, -1000, 3000, 2000)
## Clearance (px) kept from walls and rocks, so paths fit the tanks.
@export var agent_radius := 28.0

## Cell size (px) of the fastest-route grid.
@export var route_cell_size := 40.0

var _baking := false
var _pending := false
## Fastest-route grid, rebuilt after every bake (null until the first one).
var _router: TerrainRouter
## Travel cost of the route cells (Vector2i -> float), filled as they are first
## needed. The ground never changes, and looking it up is most of the work.
var _costs := {}


## Rebuilds the mesh of every NavRegion (coalesced; runs in the background).
static func request_rebake(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		(node as NavRegion)._schedule()


## Fastest route (around slow terrain) from `from` to `to`, as world points;
## empty when there is no NavRegion or no route.
static func fast_route(tree: SceneTree, from: Vector2, to: Vector2) -> PackedVector2Array:
	var region := tree.get_first_node_in_group(GROUP) as NavRegion if tree else null
	if region == null or region._router == null:
		return PackedVector2Array()
	return region._router.find(from, to)


func _ready() -> void:
	add_to_group(GROUP)
	_schedule()


func _schedule() -> void:
	if _pending:
		return
	_pending = true
	_bake.call_deferred()


func _bake() -> void:
	if _baking:
		return  # _on_baked starts the next one
	_pending = false
	_baking = true
	var poly := NavigationPolygon.new()
	poly.agent_radius = agent_radius
	poly.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	poly.parsed_collision_mask = Layers.WORLD | Layers.WATER  # walls, rocks, mountains, lakes
	poly.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	poly.add_outline(PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y),
	]))
	var source := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(poly, source, self)
	for node in get_tree().get_nodes_in_group(OBSTACLE_GROUP):
		source.add_obstruction_outline(node.nav_outline())
	var field := Terrain.heights(get_tree())
	if field:
		for polygon in field.cliff_polygons():
			source.add_obstruction_outline(polygon)
	NavigationServer2D.bake_from_source_geometry_data_async(poly, source, _on_baked.bind(poly))


func _on_baked(poly: NavigationPolygon) -> void:
	navigation_polygon = poly
	_router = _build_router(poly)
	_baking = false
	if _pending:
		_bake()


## Grid cells whose centre lies on the mesh are walkable (so clearance and
## obstacles match the mesh); each costs 1 / the terrain's speed multiplier.
func _build_router(poly: NavigationPolygon) -> TerrainRouter:
	var router := TerrainRouter.new()
	router.setup(bounds, route_cell_size)
	var grid := router.size()
	var walkable := {}
	var vertices := poly.get_vertices()
	for i in poly.get_polygon_count():
		var shape := PackedVector2Array()
		for index in poly.get_polygon(i):
			shape.append(to_global(vertices[index]))
		var box := Rect2(shape[0], Vector2.ZERO)
		for p in shape:
			box = box.expand(p)
		var first := router.cell_of(box.position).clamp(Vector2i.ZERO, grid - Vector2i.ONE)
		var last := router.cell_of(box.end).clamp(Vector2i.ZERO, grid - Vector2i.ONE)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				var cell := Vector2i(x, y)
				if not walkable.has(cell) and Geometry2D.is_point_in_polygon(router.center_of(cell), shape):
					walkable[cell] = true
	for x in grid.x:
		for y in grid.y:
			var cell := Vector2i(x, y)
			router.set_walkable(cell, walkable.has(cell))
			if walkable.has(cell):
				if not _costs.has(cell):
					_costs[cell] = _cost_at(router.center_of(cell))
				router.set_cost(cell, _costs[cell])
	return router


## Travel cost at `point`: 1 / the speed there, as if climbing straight up the
## slope, so fast routes go round steep ground.
func _cost_at(point: Vector2) -> float:
	var speed := Terrain.speed_multiplier(Terrain.at(get_tree(), point))
	var field := Terrain.heights(get_tree())
	var slope := field.gradient_at(point).length() if field and not field.is_flat() else 0.0
	return 1.0 / (maxf(speed, 0.1) * Terrain.grade_speed(slope))
