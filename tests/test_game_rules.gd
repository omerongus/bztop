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
