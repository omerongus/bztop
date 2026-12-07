@tool
extends McpTestSuite
## GameRules: friendly fire, self-hit and salvage rules.


func suite_name() -> String:
	return "game_rules"


func test_enemies_always_hittable() -> void:
	assert_true(GameRules.can_hit(Team.Id.BLUE, Team.Id.RED, false, false))
	assert_true(GameRules.can_hit(Team.Id.BLUE, Team.Id.RED, false, true))


func test_allies_only_with_friendly_fire() -> void:
	assert_false(GameRules.can_hit(Team.Id.BLUE, Team.Id.BLUE, false, false))
	assert_true(GameRules.can_hit(Team.Id.BLUE, Team.Id.BLUE, false, true))


func test_never_hit_self() -> void:
	assert_false(GameRules.can_hit(Team.Id.BLUE, Team.Id.BLUE, true, true))
	assert_false(GameRules.can_hit(Team.Id.BLUE, Team.Id.BLUE, true, false))


func test_default_is_on() -> void:
	assert_true(GameRules.friendly_fire(), "friendly fire defaults to on")


func test_salvage_defaults_to_conserving_scrap() -> void:
	assert_eq(GameRules.salvage_multiplier(), 1.0, "wrecks drop their full cost by default")
	assert_eq(GameRules.wreck_scrap(50, 1.0, 0), 50)


func test_wreck_scrap_scales_and_adds_cargo() -> void:
	assert_eq(GameRules.wreck_scrap(50, 0.5, 10), 35)
	assert_eq(GameRules.wreck_scrap(90, 0.0, 15), 15, "x0: only the cargo survives")
	assert_eq(GameRules.wreck_scrap(35, 1.5, 0), 53)
	assert_eq(GameRules.wreck_scrap(40, -1.0, 0), 0, "negative is treated as 0")


func test_salvage_steps_cycle() -> void:
	assert_eq(GameRules.next_salvage_step(1.0), 1.25)
	assert_eq(GameRules.next_salvage_step(2.0), 0.0, "wraps around")


func test_map_catalog_cycles_and_starts_with_the_main_scene() -> void:
	assert_eq(MapCatalog.MAPS[0].path, ProjectSettings.get_setting("application/run/main_scene"))
	assert_eq(MapCatalog.next_after(MapCatalog.MAPS[0].path).path, MapCatalog.MAPS[1].path)
	assert_eq(MapCatalog.next_after(MapCatalog.MAPS[-1].path).path, MapCatalog.MAPS[0].path)
	assert_eq(MapCatalog.index_of("res://nowhere.tscn"), 0)
	for map: Dictionary in MapCatalog.MAPS:
		assert_true(ResourceLoader.exists(map.path), map.path)


## {position -> max_pieces} of the scrap fields in a map scene (read from the
## scene data, without instancing it).
func _fields(path: String) -> Dictionary:
	var state := (load(path) as PackedScene).get_state()
	var fields := {}
	for i in state.get_node_count():
		if not str(state.get_node_path(i)).begins_with("./Scrap/"):
			continue
		var props := {}
		for j in state.get_node_property_count(i):
			props[state.get_node_property_name(i, j)] = state.get_node_property_value(i, j)
		if props.has("max_pieces"):
			fields[props.get("position", Vector2.ZERO)] = props.max_pieces
	return fields


func test_large_map_is_fair_and_scrap_stays_scarce() -> void:
	var big := _fields("res://world/map_02.tscn")
	var small := _fields("res://world/map_01.tscn")
	assert_gt(big.size(), small.size())
	for at: Vector2 in big:
		assert_true(big.has(-at), "field at %s has a mirror for the other side" % at)
		assert_eq(big.get(-at), big[at])
	var big_total := 0
	for pieces: int in big.values():
		big_total += pieces
	var small_total := 0
	for pieces: int in small.values():
		small_total += pieces
	assert_gt(small_total * 1.4, float(big_total), "more ground, not much more scrap")
