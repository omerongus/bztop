@tool
extends McpTestSuite
## HealthComponent: damage, clamping, death emitted once, healing.

var health: HealthComponent


func suite_name() -> String:
	return "health"


func setup() -> void:
	health = track(HealthComponent.new()) as HealthComponent
	health.setup(100.0)


func test_damage_reduces_health() -> void:
	var applied := health.take_damage(30.0)
	assert_eq(applied, 30.0)
	assert_eq(health.current, 70.0)


func test_no_overkill_and_died_once() -> void:
	var deaths := [0]
	health.died.connect(func(): deaths[0] += 1)
	assert_eq(health.take_damage(250.0), 100.0, "applied damage capped at remaining hp")
	assert_eq(health.current, 0.0)
	assert_true(health.is_dead)
	health.take_damage(10.0)
	assert_eq(deaths[0], 1, "died emitted exactly once")


func test_ignores_non_positive_damage() -> void:
	assert_eq(health.take_damage(0.0), 0.0)
	assert_eq(health.take_damage(-5.0), 0.0)
	assert_eq(health.current, 100.0)


func test_damaged_signal_reports_source() -> void:
	var got: Array = []
	var source := track(Node.new()) as Node
	health.damaged.connect(func(amount, src): got.append([amount, src]))
	health.take_damage(12.0, source)
	assert_eq(got.size(), 1)
	assert_eq(got[0][0], 12.0)
	assert_eq(got[0][1], source)


func test_heal_clamped_and_not_when_dead() -> void:
	health.take_damage(40.0)
	assert_eq(health.heal(100.0), 40.0, "heal capped at max")
	assert_eq(health.current, 100.0)
	health.take_damage(100.0)
	assert_eq(health.heal(50.0), 0.0, "dead units do not heal")


func test_ratio() -> void:
	health.take_damage(25.0)
	assert_true(is_equal_approx(health.ratio(), 0.75))
