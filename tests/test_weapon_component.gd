@tool
extends McpTestSuite
## WeaponComponent: cooldown and ammo gating (logic only, no projectiles spawned
## because the weapon is not in the scene tree).

var weapon: WeaponComponent
var ammo: AmmoComponent
var data: WeaponData


func suite_name() -> String:
	return "weapon"


func setup() -> void:
	data = WeaponData.new()
	data.fire_interval = 0.5
	data.ammo_cost = 10.0
	weapon = track(WeaponComponent.new()) as WeaponComponent
	weapon.data = data
	ammo = track(AmmoComponent.new()) as AmmoComponent
	ammo.setup(25.0, 0.0)


func test_fires_and_consumes_ammo() -> void:
	var shots := [0]
	weapon.fired.connect(func(_w, _d): shots[0] += 1)
	assert_true(weapon.try_fire(ammo, Team.Id.BLUE, null))
	assert_eq(ammo.current, 15.0)
	assert_eq(shots[0], 1)


func test_cooldown_blocks_until_elapsed() -> void:
	weapon.try_fire(ammo, Team.Id.BLUE, null)
	assert_false(weapon.try_fire(ammo, Team.Id.BLUE, null), "blocked during cooldown")
	weapon.tick(0.3)
	assert_false(weapon.can_fire(ammo), "still cooling down")
	weapon.tick(0.25)
	assert_true(weapon.try_fire(ammo, Team.Id.BLUE, null), "ready after interval")


func test_no_ammo_blocks() -> void:
	ammo.setup(5.0, 0.0)
	assert_false(weapon.try_fire(ammo, Team.Id.BLUE, null))
	assert_eq(ammo.current, 5.0)


func test_no_data_never_fires() -> void:
	weapon.data = null
	assert_false(weapon.try_fire(ammo, Team.Id.BLUE, null))


func test_windup_delays_the_shot() -> void:
	var wound := WeaponData.new()
	wound.windup = 0.3
	wound.fire_interval = 0.5
	wound.ammo_cost = 0.0
	weapon.data = wound
	var shooter := Node2D.new()
	var shots := [0]
	weapon.fired.connect(func(_w, _d): shots[0] += 1)
	assert_true(weapon.try_fire(null, Team.Id.RED, shooter))
	assert_eq(shots[0], 0, "no shot during the wind-up")
	assert_false(weapon.can_fire(null), "blocked while winding up")
	weapon.tick(0.31)
	assert_eq(shots[0], 1, "fired once the wind-up ends")
	shooter.free()
