@tool
extends McpTestSuite
## HUD logic: weapon slot states and the UI scale steps.

class FakeUnit:
	extends Node2D
	var stats: UnitStats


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


func test_short_label() -> void:
	assert_eq(TankPanel.short_label("Machine Gun"), "MG")
	assert_eq(TankPanel.short_label("Heavy Cannon"), "HC")
	assert_eq(TankPanel.short_label("Cannon"), "CANNON")
	assert_eq(TankPanel.short_label("Rockets"), "ROCKET")
	assert_eq(TankPanel.short_label("Rifle"), "RIFLE")


func test_weapon_short_states() -> void:
	assert_eq(TankPanel.weapon_state(weapon, ammo, Vector2(200, 0)).short, "READY")
	weapon.cooldown = 1.25
	var reload: String = TankPanel.weapon_state(weapon, ammo, Vector2(200, 0)).short
	assert_true(reload.begins_with("1.") and reload.ends_with("s"))
	weapon.cooldown = 0.0
	ammo.current = 0.0
	assert_eq(TankPanel.weapon_state(weapon, ammo, Vector2(200, 0)).short, "NO AMMO")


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


## A fake unit of the type `type_stats` (freed by the suite's track()).
func _unit(type_stats: UnitStats) -> FakeUnit:
	var u := FakeUnit.new()
	u.stats = type_stats
	track(u)
	return u


func _type(display_name: String) -> UnitStats:
	var type_stats := UnitStats.new()
	type_stats.display_name = display_name
	return type_stats


func test_tiles_one_per_unit_when_they_fit() -> void:
	var light := _type("Light Tank")
	var units := [_unit(light), _unit(light), _unit(light)]
	var tiles := SelectionPanel.tiles_for(units, 5)
	assert_eq(tiles.size(), 3)
	for tile in tiles:
		assert_eq(tile.size(), 1)


func test_tiles_group_by_type_when_they_dont_fit() -> void:
	var a := _type("A")
	var b := _type("B")
	var units: Array = []
	for type_stats in [a, a, b, a, b, a]:
		units.append(_unit(type_stats))
	var tiles := SelectionPanel.tiles_for(units, 4)
	assert_eq(tiles.size(), 2)
	assert_eq(tiles[0].size(), 4)
	assert_eq(tiles[0][0].stats, a)  # first-seen type comes first
	assert_eq(tiles[1].size(), 2)
	assert_eq(tiles[1][0].stats, b)


func test_tiles_overflow_types_share_the_last_tile() -> void:
	var units: Array = []
	for label in ["A", "B", "C", "D", "E"]:
		units.append(_unit(_type(label)))
	var tiles := SelectionPanel.tiles_for(units, 3)
	assert_eq(tiles.size(), 3)
	assert_eq(tiles[2].size(), 3)


func test_columns_fit_the_width() -> void:
	assert_eq(SelectionPanel.columns_for(0.0), 1)
	assert_eq(SelectionPanel.columns_for(3 * UnitIcon.SIZE.x + 2 * SelectionPanel.TILE_GAP), 3)


func test_scale_steps_go_small() -> void:
	assert_true(Hud.SCALES.min() <= 0.6)


## Regression: the unit bar crept up the screen every time its hint line
## shrank and grew again (reset_size keeps the top edge).
func test_bottom_panel_stays_pinned() -> void:
	var root := Control.new()
	root.size = Vector2(800, 600)
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var line := Label.new()
	line.custom_minimum_size = Vector2(100, 40)
	panel.add_child(line)
	Hud.pin_bottom(panel, 8.0)
	for i in 3:
		line.custom_minimum_size.y = 20.0  # shrinks...
		panel.reset_size()
		line.custom_minimum_size.y = 40.0  # ...and grows again
		Hud.pin_bottom(panel, 8.0)
	assert_eq(panel.offset_bottom, -8.0, "the bottom edge stays at the margin")
	assert_eq(panel.offset_top, -8.0 - panel.get_combined_minimum_size().y,
		"as tall as its content")
	root.free()



func test_roster_groups_types_by_class() -> void:
	var light := load("res://data/units/light_tank.tres") as UnitStats
	var heavy := load("res://data/units/heavy_tank.tres") as UnitStats
	var sentry := load("res://data/units/sentry.tres") as UnitStats
	var harvester := load("res://data/units/harvester.tres") as UnitStats
	var foundry := load("res://data/units/foundry.tres") as UnitStats
	var sections := SelectionPanel.roster_sections(
		{harvester: 2, light: 3, foundry: 1, heavy: 1, sentry: 4})
	assert_eq(sections.map(func(s): return s.role), [UnitStats.Role.ATTACK,
		UnitStats.Role.DEFENSE, UnitStats.Role.CONSTRUCTION, UnitStats.Role.BASE])
	assert_eq(sections[0].count, 4, "3 light + 1 heavy")
	assert_eq(sections[0].types, [heavy, light], "types sorted by name")
	assert_eq(sections[1].types, [sentry])
	assert_eq(sections[2].count, 2)


func test_roster_skips_empty_classes() -> void:
	var light := load("res://data/units/light_tank.tres") as UnitStats
	var sections := SelectionPanel.roster_sections({light: 2})
	assert_eq(sections.size(), 1)
	assert_eq(sections[0].role, UnitStats.Role.ATTACK)


func test_chip_room_is_shared_between_classes() -> void:
	assert_eq(SelectionPanel.chip_quota([6, 1, 2], 4), [2, 1, 1])
	assert_eq(SelectionPanel.chip_quota([6, 1, 2], 20), [6, 1, 2], "all fit")
	assert_eq(SelectionPanel.chip_quota([3, 2], 0), [0, 0])


func test_gauge_empties_from_the_top() -> void:
	assert_eq(GaugeStack.fill_of(GaugeStack.PIECES - 1, 1.0), 1.0)
	assert_eq(GaugeStack.fill_of(GaugeStack.PIECES - 1, 0.5), 0.0)
	assert_eq(GaugeStack.fill_of(0, 0.5), 1.0)
	assert_eq(GaugeStack.fill_of(0, 0.0), 0.0)
	assert_true(is_equal_approx(GaugeStack.fill_of(2, 0.25), 0.5), "half a piece")


func test_low_warning_names_what_runs_low() -> void:
	assert_eq(TankPanel.low_warning(false, false), "")
	assert_true(TankPanel.low_warning(true, false).begins_with("HULL LOW"))
	assert_true(TankPanel.low_warning(false, true).begins_with("AMMO LOW"))
	assert_eq(TankPanel.low_warning(true, true), "HULL LOW · AMMO LOW")


func test_header_makes_room_for_its_note() -> void:
	var header := HudHeader.new("TANK")
	var bare := header.custom_minimum_size.x
	header.note = "2200/2200"
	assert_true(header.custom_minimum_size.x > bare)
	header.note = ""
	assert_eq(header.custom_minimum_size.x, bare)
	header.free()
