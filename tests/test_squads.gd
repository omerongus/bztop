@tool
extends McpTestSuite
## Squads: who stands together, numbers that stay, squads tied by the player;
## and what fits on the SquadPanel.

var squads: Squads
var units: Array


func suite_name() -> String:
	return "squads"


func setup() -> void:
	squads = Squads.new()
	units = []


func _unit(x: float) -> Node2D:
	var unit := Node2D.new()
	unit.position = Vector2(x, 0)
	track(unit)
	units.append(unit)
	return unit


## {number: units} after another search.
func _find() -> Dictionary:
	var found := {}
	for squad in squads.update(units, units):
		found[squad.number] = squad.units
	return found


func test_units_that_stand_together_are_a_squad() -> void:
	for x in [0.0, 200.0, 400.0, 2000.0]:
		_unit(x)
	var found := _find()
	assert_eq(found.size(), 2)
	assert_eq(found[1].size(), 3, "a chain of near units, the largest squad first")
	assert_eq(found[2], [units[3]])


func test_a_squad_holds_together_a_little_longer_than_it_takes_to_join() -> void:
	_unit(0.0)
	var other := _unit(Squads.JOIN + 20.0)
	assert_eq(_find().size(), 2, "too far to join")
	other.position.x = Squads.JOIN - 20.0
	assert_eq(_find().size(), 1)
	other.position.x = Squads.JOIN + 20.0
	assert_eq(_find().size(), 1, "still together")
	other.position.x = Squads.STAY + 20.0
	assert_eq(_find().size(), 2)


func test_numbers_stay_when_squads_split_and_join() -> void:
	for x in [0.0, 100.0, 200.0, 3000.0, 3100.0, 6000.0]:
		_unit(x)
	_find()
	units[5].position.x = 3200.0  # 3 joins 2
	var found := _find()
	assert_eq(found.keys(), [1, 2])
	assert_eq(found[2].size(), 3)
	units[0].position.x = 9000.0  # one leaves 1
	found = _find()
	assert_eq(found[1].size(), 2, "the larger part keeps the number")
	assert_eq(found[3], [units[0]])


func test_a_fixed_squad_stays_one_when_it_spreads_out() -> void:
	var a := _unit(0.0)
	var b := _unit(100.0)
	var c := _unit(200.0)
	squads.fix(5, [a, c])
	c.position.x = 5000.0
	var found := _find()
	assert_eq(found[5], [a, c])
	assert_eq(found[1], [b], "the others are grouped by place")
	squads.fix(2, [a])  # a moves to another fixed squad
	found = _find()
	assert_eq(found[5], [c])
	assert_eq(found[2], [a])
	squads.fix(5, [])
	_find()
	assert_false(squads.current().any(func(s): return s.fixed and s.number == 5), "untied")


func test_fixing_takes_the_number_from_a_found_squad() -> void:
	var a := _unit(0.0)
	var b := _unit(3000.0)
	var c := _unit(3100.0)
	assert_eq(_find()[1].size(), 2)
	squads.fix(1, [a])
	var found := _find()
	assert_eq(found[1], [a])
	assert_eq(found[2].size(), 2)
	assert_true(found[2].has(b) and found[2].has(c))


func test_lost_units_leave_their_squad() -> void:
	var a := _unit(0.0)
	var b := _unit(100.0)
	squads.fix(1, [a, b])
	_find()
	units.erase(b)
	b.free()
	assert_eq(squads.current()[0].units, [a], "also before the next search")
	units.erase(a)
	a.free()
	assert_true(squads.current().is_empty())
	_unit(0.0)
	assert_eq(_find().keys(), [1], "the number of a lost fixed squad is free")


func test_cards_leave_room_to_count_the_rest() -> void:
	var step := SquadPanel.CARD.x + SquadPanel.GAP
	assert_eq(SquadPanel.cards_that_fit(4, 4.0 * step), 4)
	assert_eq(SquadPanel.cards_that_fit(5, 4.0 * step), 3)
	assert_eq(SquadPanel.cards_that_fit(5, 10.0), 0)


func test_what_is_selected_has_a_card() -> void:
	var picked := func(wanted: Array) -> Array:
		return SquadPanel.shown_squads([1, 2, 3, 4, 5], 3, func(n): return wanted.has(n))
	assert_eq(picked.call([]), [1, 2, 3])
	assert_eq(picked.call([5]), [1, 2, 5])
	assert_eq(picked.call([2, 5]), [1, 2, 3], "one of them shows already")


func test_bearing() -> void:
	assert_true(SquadPanel.bearing(Vector2.ZERO, Vector2(0, -500)).begins_with("N "))
	assert_true(SquadPanel.bearing(Vector2.ZERO, Vector2(-500, 500)).begins_with("SW "))


func test_a_fight_counts_for_the_squad() -> void:
	assert_eq(SquadPanel.state_of_all(["IDLE", "IDLE", "FIGHT"]), "FIGHT")
	assert_eq(SquadPanel.state_of_all(["IDLE", "MOVE", "MOVE"]), "MOVE")
	assert_eq(SquadPanel.state_of_all([]), "")


func test_the_large_map_stays_on_the_screen() -> void:
	for scale: float in Hud.SCALES:
		var screen := Vector2(1152, 648)
		var room := Minimap.big_room(screen, scale)
		assert_true(Rect2(Vector2.ZERO, screen).encloses(room), "at scale %s" % scale)
		assert_true(room.size.x > 2.0 * Minimap.WIDTH, "larger than the small one at %s" % scale)
