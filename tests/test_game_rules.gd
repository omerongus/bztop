@tool
extends McpTestSuite
## GameRules: friendly fire and self-hit rules.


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
