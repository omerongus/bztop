@tool
extends McpTestSuite
## Lobbed shells: range band clamping and the flight arc.

var weapon: WeaponComponent


func suite_name() -> String:
	return "artillery"


func setup() -> void:
	weapon = track(WeaponComponent.new()) as WeaponComponent
	weapon.data = load("res://weapons/data/artillery_shell.tres")


func test_shell_lands_at_the_aim_point_within_its_band() -> void:
	var data := weapon.data
	assert_true(data.lobbed)
	assert_eq(weapon.lob_distance(Vector2(600, 0)), 600.0, "inside the band: lands where aimed")
	assert_eq(weapon.lob_distance(Vector2(50, 0)), data.min_range, "too close: shortest throw")
	assert_eq(weapon.lob_distance(Vector2(5000, 0)), data.projectile_range, "too far: longest throw")
	weapon.range_multiplier = 1.2  # high ground
	assert_eq(weapon.lob_distance(Vector2(5000, 0)), data.projectile_range * 1.2)


func test_arc_peaks_midway_and_lands_at_zero() -> void:
	var shell := track(Projectile.new()) as Projectile
	shell.data = weapon.data
	shell.max_range = 800.0
	shell.traveled = 0.0
	assert_eq(shell.altitude(), 0.0)
	shell.traveled = 400.0
	assert_true(absf(shell.altitude() - weapon.data.arc_height * 800.0) < 0.01, "peak = arc_height x distance")
	shell.traveled = 800.0
	assert_eq(shell.altitude(), 0.0)


func test_direct_fire_shots_stay_on_the_ground() -> void:
	var shot := track(Projectile.new()) as Projectile
	shot.data = load("res://weapons/data/cannon.tres")
	shot.max_range = 800.0
	shot.traveled = 300.0
	assert_eq(shot.altitude(), 0.0)
