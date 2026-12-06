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


func test_wave_sizes_grow_and_cap() -> void:
	assert_eq(CommanderAI.wave_size(p, 0), 3)
	assert_eq(CommanderAI.wave_size(p, 2), 5)
	assert_eq(CommanderAI.wave_size(p, 50), 8)
