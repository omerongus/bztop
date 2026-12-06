@tool
extends McpTestSuite
## SelectionManager: radius/rect/click selection, control groups, pruning.


class FakeUnit:
	extends Node2D
	var team := Team.Id.BLUE


var selection: SelectionManager
var units: Array


func suite_name() -> String:
	return "selection_manager"


func _unit(pos: Vector2, team := Team.Id.BLUE) -> FakeUnit:
	var u := FakeUnit.new()
	u.position = pos
	u.team = team
	track(u)
	units.append(u)
	return u


func setup() -> void:
	units = []
	selection = track(SelectionManager.new()) as SelectionManager
	selection.candidate_source = func(): return units
	selection.commandable = func(n): return n.team == Team.Id.BLUE


func test_select_near_uses_radius_and_team() -> void:
	var near := _unit(Vector2(100, 0))
	_unit(Vector2(900, 0))
	_unit(Vector2(50, 0), Team.Id.RED)
	selection.select_near(Vector2.ZERO, 300.0)
	assert_eq(selection.get_selected(), [near])


func test_select_near_infinite_selects_all_own() -> void:
	var a := _unit(Vector2(100, 0))
	var b := _unit(Vector2(5000, 0))
	selection.select_near(Vector2.ZERO, INF)
	assert_eq(selection.get_selected().size(), 2)
	assert_true(selection.get_selected().has(a) and selection.get_selected().has(b))


func test_select_in_rect_any_drag_direction() -> void:
	var inside := _unit(Vector2(50, 50))
	_unit(Vector2(500, 500))
	selection.select_in_rect(Rect2(Vector2(100, 100), Vector2(-200, -200)))
	assert_eq(selection.get_selected(), [inside])


func test_click_select_and_additive_toggle() -> void:
	var a := _unit(Vector2.ZERO)
	var b := _unit(Vector2(10, 0))
	selection.click_select(a)
	selection.click_select(b, true)
	assert_eq(selection.get_selected(), [a, b])
	selection.click_select(a, true)
	assert_eq(selection.get_selected(), [b], "shift-click removes")
	selection.click_select(null)
	assert_eq(selection.get_selected().size(), 0, "clicking empty ground clears")


func test_enemy_cannot_be_selected() -> void:
	var enemy := _unit(Vector2.ZERO, Team.Id.RED)
	selection.click_select(enemy)
	assert_eq(selection.get_selected().size(), 0)


func test_groups_assign_and_recall() -> void:
	var a := _unit(Vector2.ZERO)
	var b := _unit(Vector2(10, 0))
	selection.click_select(a)
	selection.assign_group(1)
	selection.click_select(b)
	assert_true(selection.recall_group(1))
	assert_eq(selection.get_selected(), [a])
	assert_false(selection.recall_group(2), "empty group")
	assert_eq(selection.get_selected(), [a], "recalling an empty group keeps the selection")


func test_destroyed_units_are_pruned() -> void:
	var a := _unit(Vector2.ZERO)
	var b := _unit(Vector2(10, 0))
	selection.select_near(Vector2.ZERO, INF)
	selection.assign_group(3)
	units.erase(b)
	b.free()
	assert_eq(selection.get_selected(), [a])
	assert_eq(selection.get_group(3), [a])


func test_select_near_with_include_filter() -> void:
	var a := _unit(Vector2(10, 0))
	var b := _unit(Vector2(20, 0))
	selection.select_near(Vector2.ZERO, 100.0, false, func(n): return n == a)
	assert_eq(selection.get_selected(), [a], "filter excludes b")
	assert_true(b != null)


func test_select_where_and_commandable_units() -> void:
	var a := _unit(Vector2(10, 0))
	var b := _unit(Vector2(5000, 0))
	assert_eq(selection.commandable_units().size(), 2)
	selection.select_where(func(n): return n.global_position.x > 100.0)
	assert_eq(selection.get_selected(), [b], "far away units are selectable too")
	selection.select_where(func(n): return n == a, true)
	assert_eq(selection.get_selected().size(), 2, "additive")
