extends NavigationRegion2D
## Bakes the navigation mesh at startup from the static colliders below this
## node (walls, rocks, blocking TerrainZones), so level edits never need a
## manual re-bake. Slow terrain is not part of the mesh: AI drives through it.

## Walkable area outline (world rectangle) before obstacles are cut out.
@export var bounds := Rect2(-1500, -1000, 3000, 2000)
## Clearance (px) kept from walls and rocks, so paths fit the tanks.
@export var agent_radius := 28.0


func _ready() -> void:
	var poly := NavigationPolygon.new()
	poly.agent_radius = agent_radius
	poly.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	poly.parsed_collision_mask = Layers.WORLD | Layers.WATER  # walls, rocks, mountains, lakes
	poly.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	poly.add_outline(PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y),
	]))
	navigation_polygon = poly
	bake_navigation_polygon.call_deferred(false)
