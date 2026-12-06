@tool
extends McpTestSuite
## Formation: grid and escort slots.


func suite_name() -> String:
	return "formation"


func test_grid_count_and_centre() -> void:
	var slots := Formation.grid(Vector2(100, 50), 4, 60.0)
	assert_eq(slots.size(), 4)
	var sum := Vector2.ZERO
	for p in slots:
		sum += p
	assert_true((sum / 4.0).is_equal_approx(Vector2(100, 50)), "2x2 grid is centred")


func test_grid_spacing() -> void:
	var slots := Formation.grid(Vector2.ZERO, 2, 60.0)
	assert_true(is_equal_approx(slots[0].distance_to(slots[1]), 60.0))


func test_grid_single_and_empty() -> void:
	assert_eq(Formation.grid(Vector2(5, 5), 1, 60.0), [Vector2(5, 5)])
	assert_eq(Formation.grid(Vector2.ZERO, 0, 60.0).size(), 0)


func test_escort_leaves_leader_spot_free() -> void:
	var slots := Formation.escort(Vector2.ZERO, 3, 80.0)
	assert_eq(slots.size(), 3)
	for p in slots:
		assert_gt(p.length(), 1.0, "no escort slot on top of the leader")
