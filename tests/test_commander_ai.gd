@tool
extends McpTestSuite
## CommanderAI decisions: build priorities and wave sizes.

var p: CommanderProfile


func suite_name() -> String:
	return "commander_ai"


func setup() -> void:
	p = CommanderProfile.new()
	for field in ["harvester_item", "light_item", "heavy_item", "sentry_item"]:
		var b := BuildableData.new()
		b.display_name = field
		p.set(field, b)


func test_harvesters_first_while_scrap_remains() -> void:
	assert_eq(CommanderAI.choose_build(p, 0, 0, 10, 0), p.harvester_item)
	assert_eq(CommanderAI.choose_build(p, 1, 0, 10, 0), p.harvester_item)


func test_no_harvesters_when_map_is_empty() -> void:
	assert_eq(CommanderAI.choose_build(p, 0, 0, 0, 0), p.sentry_item, "no scrap left: skip harvesters")


func test_then_sentries() -> void:
	assert_eq(CommanderAI.choose_build(p, 2, 1, 10, 0), p.sentry_item)


func test_then_tanks_with_heavy_rhythm() -> void:
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 0), p.light_item)
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 1), p.light_item)
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 2), p.heavy_item, "every 3rd combat unit is heavy")
	p.heavy_every = 0
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 2), p.light_item, "0 = never heavy")


func test_artillery_every_nth_unless_heavy() -> void:
	var artillery := BuildableData.new()
	p.artillery_item = artillery
	p.heavy_every = 3
	p.artillery_every = 5
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 4), artillery, "5th combat unit is artillery")
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 14), p.heavy_item, "a heavy's turn wins")
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 3), p.light_item)


func test_tech_units_follow_their_rhythm_when_buildable() -> void:
	var rocket := BuildableData.new()
	var assault := BuildableData.new()
	p.rocket_item = rocket
	p.rocket_every = 4
	p.assault_item = assault
	p.assault_every = 7
	p.heavy_every = 3
	var everything := func(_item): return true
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 3, everything), rocket, "4th combat unit is a rocket tank")
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 6, everything), assault, "7th: assault beats every other turn")
	var no_tech := func(item): return item != rocket and item != assault
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 3, no_tech), p.light_item, "locked: a light tank instead")
	assert_eq(CommanderAI.choose_build(p, 2, 2, 10, 20, no_tech), p.heavy_item, "the heavy's turn still counts")


func test_starved_map_sends_smaller_waves() -> void:
	assert_eq(CommanderAI.needed_wave_size(p, 0, 50), 3, "fields full: normal wave")
	assert_eq(CommanderAI.needed_wave_size(p, 0, p.starved_scrap_pieces), p.starved_wave_size, "fields empty: fight for wrecks")
	assert_eq(CommanderAI.needed_wave_size(p, 0, 0), 2)


func test_wave_sizes_grow_and_cap() -> void:
	assert_eq(CommanderAI.wave_size(p, 0), 3)
	assert_eq(CommanderAI.wave_size(p, 2), 5)
	assert_eq(CommanderAI.wave_size(p, 50), 8)


func test_fraction_near() -> void:
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(10, 0), Vector2(500, 0), Vector2(20, 0)]
	assert_eq(CommanderAI.fraction_near(points, Vector2.ZERO, 50.0), 0.75)
	var none: Array[Vector2] = []
	assert_eq(CommanderAI.fraction_near(none, Vector2.ZERO, 50.0), 0.0)


func test_raid_point_skips_scrap_next_to_the_base() -> void:
	var scrap: Array[Vector2] = [Vector2(100, 0), Vector2(600, 0), Vector2(900, 0)]
	assert_eq(CommanderAI.pick_raid_point(scrap, Vector2.ZERO, 450.0), Vector2(600, 0))
	assert_eq(CommanderAI.pick_raid_point(scrap, Vector2.ZERO, 5000.0), null, "nothing far enough")


func test_squad_strength() -> void:
	var members: Array[Unit] = []
	var squad := Squad.new(Squad.Kind.RAID, members, Vector2.ZERO)
	assert_eq(squad.strength(), 0.0, "empty squad")
	squad.size_at_start = 4
	assert_eq(squad.strength(), 0.0)
	squad.set_phase(Squad.Phase.ENGAGE)
	assert_eq(squad.phase_time, 0.0)
	assert_eq(squad.describe(), "RAID 0/4 ENGAGE")


func _levels() -> Array[CommanderProfile]:
	var base := load("res://data/ai/commander_normal.tres") as CommanderProfile
	var result: Array[CommanderProfile] = []
	for path in CommanderDifficulty.LEVELS:
		result.append((load(path) as CommanderDifficulty).apply(base))
	return result


func test_normal_difficulty_leaves_the_profile_unchanged() -> void:
	var base := load("res://data/ai/commander_normal.tres") as CommanderProfile
	var normal := (load(CommanderDifficulty.LEVELS[1]) as CommanderDifficulty).apply(base)
	for key in ["first_wave_delay", "first_wave_size", "max_wave_size", "raid_interval", "raid_size", "desired_harvesters", "think_interval"]:
		assert_eq(normal.get(key), base.get(key), key)
	assert_ne(normal, base, "apply() returns a copy")


func test_harder_levels_attack_sooner_bigger_and_react_faster() -> void:
	var levels := _levels()
	for i in range(1, levels.size()):
		var easier := levels[i - 1]
		var harder := levels[i]
		assert_gt(easier.first_wave_delay, harder.first_wave_delay)
		assert_gt(harder.max_wave_size, easier.max_wave_size)
		assert_gt(easier.raid_interval, harder.raid_interval)
		assert_gt(easier.think_interval, harder.think_interval)
		assert_true(harder.desired_harvesters >= easier.desired_harvesters)
		assert_true(harder.first_wave_size <= harder.max_wave_size)


func test_difficulty_never_touches_income() -> void:
	var base := load("res://data/ai/commander_normal.tres") as CommanderProfile
	for level in _levels():
		assert_eq(level.starved_scrap_pieces, base.starved_scrap_pieces)
		assert_eq(level.harvester_item, base.harvester_item)


func test_damaged_units_go_to_the_nearest_repair_point() -> void:
	var foundry := Vector2(-3000, 0)
	var depot := Vector2(-2100, 0)
	var points: Array[Vector2] = [foundry, depot]
	assert_eq(CommanderAI.nearest_service_point(Vector2(-1500, 100), points), depot)
	assert_eq(CommanderAI.nearest_service_point(Vector2(-2900, 0), points), foundry)


func test_normal_commander_builds_a_depot() -> void:
	var profile := load("res://data/ai/commander_normal.tres") as CommanderProfile
	assert_true(profile.depot_item != null)
	assert_eq(profile.depot_item.display_name, "Repair Depot")
	assert_true(profile.desired_depots >= 1)
