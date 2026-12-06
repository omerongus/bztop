@tool
extends McpTestSuite
## TerrainRouter: fastest routes around slow terrain and walls.

var router: TerrainRouter


func suite_name() -> String:
	return "terrain_router"


## 20×10 cells of 10 px over (0,0)-(200,100).
func setup() -> void:
	router = TerrainRouter.new()
	router.setup(Rect2(0, 0, 200, 100), 10.0)


## A slow band across x = 80..120 except a gap at the bottom (y = 90..100).
func _swamp_with_gap(cost: float) -> void:
	for x in range(8, 12):
		for y in range(0, 9):
			router.set_cost(Vector2i(x, y), cost)


func _max_cost_along(route: PackedVector2Array) -> float:
	var worst := 0.0
	for i in route.size() - 1:
		for s in 20:
			worst = maxf(worst, router.cost(router.cell_of(route[i].lerp(route[i + 1], s / 20.0))))
	return worst


func test_open_ground_is_a_straight_line() -> void:
	var route := router.find(Vector2(5, 50), Vector2(195, 50))
	assert_eq(route.size(), 2, "smoothed to start and goal")
	assert_eq(route[route.size() - 1], Vector2(195, 50))


func test_goes_around_very_slow_terrain() -> void:
	_swamp_with_gap(10.0)
	var route := router.find(Vector2(5, 15), Vector2(195, 15))
	assert_true(route.size() > 2, "detours")
	assert_eq(_max_cost_along(route), 1.0, "never enters the swamp")


func test_crosses_slightly_slow_terrain_when_quicker() -> void:
	_swamp_with_gap(1.1)
	var route := router.find(Vector2(5, 15), Vector2(195, 15))
	assert_true(_max_cost_along(route) > 1.0, "a long detour would be slower")


func test_avoids_blocked_cells() -> void:
	for y in range(0, 9):
		router.set_walkable(Vector2i(10, y), false)
	var route := router.find(Vector2(5, 15), Vector2(195, 15))
	assert_false(route.is_empty())
	for i in route.size() - 1:
		for s in 20:
			assert_true(router.is_walkable(router.cell_of(route[i].lerp(route[i + 1], s / 20.0))), "stays on walkable cells")


func test_no_route_when_walled_off() -> void:
	for y in range(0, 10):
		router.set_walkable(Vector2i(10, y), false)
	assert_true(router.find(Vector2(5, 15), Vector2(195, 15)).is_empty())
