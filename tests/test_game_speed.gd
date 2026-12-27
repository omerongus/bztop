@tool
extends McpTestSuite
## GameSpeed: which speed each kind of match runs at.


func suite_name() -> String:
	return "game_speed"


func teardown() -> void:
	for setting: String in GameSpeed.DEFAULTS:
		GameSpeed.set_value(setting, GameSpeed.DEFAULTS[setting])


func test_strategy_is_slower_than_the_siege_by_default() -> void:
	assert_true(GameSpeed.speed_for(false, false) < GameSpeed.speed_for(false, true))


func test_each_mode_has_its_own_speed() -> void:
	GameSpeed.set_value(GameSpeed.STRATEGY, 0.6)
	assert_eq(GameSpeed.speed_for(false, false), 0.6)
	assert_eq(GameSpeed.speed_for(false, true), 1.0)


func test_online_ignores_the_setting() -> void:
	GameSpeed.set_value(GameSpeed.SIEGE, 1.5)
	assert_eq(GameSpeed.speed_for(true, true), 1.0)


func test_out_of_range_is_clamped() -> void:
	GameSpeed.set_value(GameSpeed.STRATEGY, 9.0)
	assert_eq(GameSpeed.value(GameSpeed.STRATEGY), GameSpeed.FASTEST)
