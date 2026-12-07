@tool
extends McpTestSuite
## HUD logic: weapon slot states and the UI scale steps.

var weapon: WeaponComponent
var ammo: AmmoComponent


func suite_name() -> String:
	return "hud"


func setup() -> void:
	weapon = WeaponComponent.new()
	weapon.data = WeaponData.new()
	weapon.data.ammo_cost = 10.0
	weapon.data.projectile_range = 500.0
	ammo = AmmoComponent.new()
	ammo.current = 100.0


func teardown() -> void:
	weapon.free()
	ammo.free()


func test_ready_when_loaded_and_in_range() -> void:
	var state := TankPanel.weapon_state(weapon, ammo, Vector2(200, 0))
	assert_eq(state.text, "READY")
	assert_eq(state.level, TankPanel.Level.READY)


func test_reloading_blocks() -> void:
	weapon.cooldown = 0.4
	var state := TankPanel.weapon_state(weapon, ammo, Vector2(200, 0))
	assert_eq(state.level, TankPanel.Level.BLOCKED)
	assert_true(state.text.begins_with("RELOAD"))


func test_no_ammo_beats_reloading() -> void:
	ammo.current = 5.0
	weapon.cooldown = 0.4
	assert_eq(TankPanel.weapon_state(weapon, ammo, Vector2(200, 0)).text, "NO AMMO")


func test_out_of_range_is_a_caution() -> void:
	var state := TankPanel.weapon_state(weapon, ammo, Vector2(800, 0))
	assert_eq(state.text, "OUT OF RANGE")
	assert_eq(state.level, TankPanel.Level.CAUTION)


func test_lobbed_too_close() -> void:
	weapon.data.lobbed = true
	weapon.data.min_range = 150.0
	assert_eq(TankPanel.weapon_state(weapon, ammo, Vector2(50, 0)).text, "TOO CLOSE")


func test_no_aim_point_means_ready() -> void:
	assert_eq(TankPanel.weapon_state(weapon, null, Vector2.INF).text, "READY")


func test_centred_panel_moves_clear_of_neighbours() -> void:
	assert_eq(Hud.centred_x(200.0, 1000.0, 0.0, 1000.0), 400.0)  # room: centred
	assert_eq(Hud.centred_x(200.0, 1000.0, 450.0, 1000.0), 450.0)  # pushed right of a panel
	assert_eq(Hud.centred_x(200.0, 1000.0, 0.0, 550.0), 350.0)  # pushed left of a panel


func test_alert_log_entry_names_time_direction_and_distance() -> void:
	var entry := {text = "Harvester lost", position = Vector2(1000, -1000), urgent = true, time = 83.0}
	assert_eq(AlertLogPanel.entry_text(entry, Vector2.ZERO), "1:23  Harvester lost  ·  NE 141 m")
	assert_eq(AlertLogPanel.entry_text(entry, Vector2.INF), "1:23  Harvester lost")


func test_alert_history_keeps_the_newest_first() -> void:
	var history := AlertHistory.new()
	for i in AlertHistory.CAPACITY + 5:
		history.entries.append({text = str(i), position = Vector2.ZERO, urgent = false, time = float(i)})
	history.entries = history.entries.slice(-AlertHistory.CAPACITY)
	assert_eq(history.latest(2)[0].text, str(AlertHistory.CAPACITY + 4))
	assert_eq(history.latest(2).size(), 2)
	history.free()
