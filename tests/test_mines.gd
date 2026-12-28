@tool
extends McpTestSuite
## Mines: when one can be laid, and what sets it off.


func suite_name() -> String:
	return "mines"


func test_lay_needs_scrap_and_room() -> void:
	assert_eq(Mine.lay_problem(Mine.COST, 0), "")
	assert_ne(Mine.lay_problem(Mine.COST - 1, 0), "", "not enough scrap")
	assert_ne(Mine.lay_problem(500, Mine.MAX_PER_TEAM), "", "limit reached")


func test_only_armed_mines_trigger_on_moving_enemies_in_reach() -> void:
	var at := Vector2(100, 100)
	var near := at + Vector2(Mine.TRIGGER_RADIUS + 10.0, 0)
	assert_true(Mine.triggers(at, Team.Id.BLUE, true, near, Team.Id.RED, 18.0, true))
	assert_false(Mine.triggers(at, Team.Id.BLUE, false, near, Team.Id.RED, 18.0, true), "not armed yet")
	assert_false(Mine.triggers(at, Team.Id.BLUE, true, near, Team.Id.BLUE, 18.0, true), "own team")
	assert_false(Mine.triggers(at, Team.Id.BLUE, true, near, Team.Id.RED, 18.0, false), "structures don't")
	assert_false(Mine.triggers(at, Team.Id.BLUE, true, at + Vector2(200, 0), Team.Id.RED, 18.0, true), "too far")


func test_mine_blast_is_a_real_threat() -> void:
	var data := load("res://weapons/data/mine.tres") as WeaponData
	assert_gt(data.damage, 50.0)
	assert_gt(data.splash_radius, Mine.TRIGGER_RADIUS)


func test_lay_with_another_price_and_limit() -> void:
	assert_eq(Mine.lay_problem(4, Mine.MAX_PER_TEAM, 4, 20), "")
	assert_ne(Mine.lay_problem(3, 0, 4, 20), "")
	assert_ne(Mine.lay_problem(100, 20, 4, 20), "")
