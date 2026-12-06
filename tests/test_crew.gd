@tool
extends McpTestSuite
## Crew and the pilot's grace: getting into vehicles and surviving an ejection.


func suite_name() -> String:
	return "crew"


func test_reach_counts_both_bodies() -> void:
	assert_true(Crew.in_reach(Vector2.ZERO, Vector2(25 + Crew.BOARD_REACH, 0), 25.0))
	assert_false(Crew.in_reach(Vector2.ZERO, Vector2(26 + Crew.BOARD_REACH, 0), 25.0))


func test_invulnerable_health_ignores_damage() -> void:
	var health := track(HealthComponent.new()) as HealthComponent
	health.setup(40.0)
	health.invulnerable = true
	assert_eq(health.take_damage(100.0), 0.0)
	assert_false(health.is_dead)
	health.invulnerable = false
	assert_eq(health.take_damage(10.0), 10.0)


func test_rifle_is_weak_against_armor() -> void:
	var rifle := load("res://weapons/data/rifle.tres") as WeaponData
	assert_true(rifle.armor_multiplier < 0.5)
