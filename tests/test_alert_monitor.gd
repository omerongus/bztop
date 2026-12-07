@tool
extends McpTestSuite
## AlertMonitor helpers: compass directions and attacker names.


func suite_name() -> String:
	return "alert_monitor"


func test_compass_names_directions_with_y_down() -> void:
	assert_eq(AlertMonitor.compass(Vector2(10, 0)), "east")
	assert_eq(AlertMonitor.compass(Vector2(0, -10)), "north")
	assert_eq(AlertMonitor.compass(Vector2(0, 10)), "south")
	assert_eq(AlertMonitor.compass(Vector2(-10, -10)), "north-west")
	assert_eq(AlertMonitor.compass(Vector2(-10, 0.5)), "west")


func test_unknown_attackers_are_enemy_fire() -> void:
	assert_eq(AlertMonitor.describe(track(Node2D.new())), "enemy fire")
