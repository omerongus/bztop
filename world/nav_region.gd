class_name NavRegion
extends NavigationRegion2D
## Bakes the navigation mesh at startup from the static colliders below this
## node (walls, rocks, blocking TerrainZones), so level edits never need a
## manual re-bake. Slow terrain is not part of the mesh: AI drives through it.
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

var _baking := false
var _pending := false


## Rebuilds the mesh of every NavRegion (coalesced; runs in the background).
static func request_rebake(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		(node as NavRegion)._schedule()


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
	NavigationServer2D.bake_from_source_geometry_data_async(poly, source, _on_baked.bind(poly))


func _on_baked(poly: NavigationPolygon) -> void:
	navigation_polygon = poly
	_baking = false
	if _pending:
		_bake()
