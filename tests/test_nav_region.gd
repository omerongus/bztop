@tool
extends McpTestSuite
## NavRegion: a rebake reuses the travel costs of the ground.


func suite_name() -> String:
	return "nav_region"


func test_a_rebuilt_grid_keeps_the_costs() -> void:
	var region := NavRegion.new()
	region.bounds = Rect2(0, 0, 400, 200)
	(Engine.get_main_loop() as SceneTree).root.add_child(region)
	var poly := NavigationPolygon.new()
	poly.vertices = PackedVector2Array([Vector2.ZERO, Vector2(400, 0), Vector2(400, 200), Vector2(0, 200)])
	poly.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var first := region._build_router(poly)
	var known := region._costs.size()
	var cell := Vector2i(2, 2)
	region._costs[cell] = 7.0  # only a grid that reuses the costs shows it
	var second := region._build_router(poly)
	assert_gt(known, 0, "the costs are remembered")
	assert_eq(region._costs.size(), known, "and nothing is looked up again")
	assert_eq(first.cost(cell), 1.0, "open ground")
	assert_eq(second.cost(cell), 7.0)
	region.queue_free()
