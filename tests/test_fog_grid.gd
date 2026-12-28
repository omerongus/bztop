@tool
extends McpTestSuite
## FogGrid: sight radius, memory of explored ground, blockers.

var grid: FogGrid


func suite_name() -> String:
	return "fog_grid"


func setup() -> void:
	grid = FogGrid.new(Rect2(0, 0, 1000, 1000), 50.0)


func test_reveal_marks_cells_within_radius() -> void:
	grid.reveal(Vector2(500, 500), 200.0)
	grid.commit()
	assert_true(grid.is_visible(Vector2(500, 500)), "own position")
	assert_true(grid.is_visible(Vector2(680, 500)), "inside the radius")
	assert_false(grid.is_visible(Vector2(800, 500)), "outside the radius")
	assert_false(grid.is_explored(Vector2(50, 50)), "far away: never seen")


func test_seen_ground_stays_explored() -> void:
	grid.reveal(Vector2(500, 500), 200.0)
	grid.commit()
	grid.reveal(Vector2(100, 100), 100.0)
	grid.commit()
	assert_false(grid.is_visible(Vector2(500, 500)), "not seen now")
	assert_true(grid.is_explored(Vector2(500, 500)), "but remembered")
	assert_eq(grid.state_at(Vector2(500, 500)), FogGrid.State.EXPLORED)


func test_blockers_stop_sight() -> void:
	for y in range(0, 1000, 50):
		grid.set_blocker(Vector2(625, y + 25))  # a wall at x 600..650
	grid.reveal(Vector2(500, 500), 400.0)
	grid.commit()
	assert_true(grid.is_visible(Vector2(625, 500)), "the wall's near face is seen")
	assert_false(grid.is_visible(Vector2(750, 500)), "behind the wall is hidden")


func test_outside_grid_is_unseen() -> void:
	assert_eq(grid.state_at(Vector2(-100, -100)), FogGrid.State.UNSEEN)
	grid.reveal(Vector2(-500, -500), 100.0)  # source off the grid: no-op
	grid.commit()
	assert_false(grid.is_explored(Vector2(0, 0)))


func test_a_pass_shows_only_when_it_is_complete() -> void:
	grid.reveal(Vector2(500, 500), 200.0)
	assert_false(grid.is_visible(Vector2(500, 500)), "the pass is not over")
	grid.commit()
	assert_true(grid.is_visible(Vector2(500, 500)))


func test_a_remembered_view_follows_new_blockers() -> void:
	grid.reveal(Vector2(500, 500), 400.0)
	grid.commit()
	assert_true(grid.is_visible(Vector2(750, 500)))
	grid.set_blocker(Vector2(625, 525))
	grid.reveal(Vector2(500, 500), 400.0)
	grid.commit()
	assert_false(grid.is_visible(Vector2(750, 525)), "the rock hides it now")
