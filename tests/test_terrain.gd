@tool
extends McpTestSuite
## Terrain: zone containment, effect summary, motor speed multiplier.

var swamp: TerrainType


func suite_name() -> String:
	return "terrain"


func setup() -> void:
	swamp = TerrainType.new()
	swamp.display_name = "Swamp"
	swamp.speed_multiplier = 0.5
	swamp.spread_penalty_deg = 7.0


func _zone(pos: Vector2) -> TerrainZone:
	var zone := track(TerrainZone.new()) as TerrainZone
	zone.position = pos
	zone.type = swamp
	zone.polygon = PackedVector2Array([Vector2(-50, -50), Vector2(50, -50), Vector2(50, 50), Vector2(-50, 50)])
	return zone


func test_zone_contains_uses_position() -> void:
	var zone := _zone(Vector2(1000, 0))
	assert_true(zone.contains(Vector2(1020, 10)))
	assert_false(zone.contains(Vector2(0, 0)), "outside")
	assert_false(zone.contains(Vector2(1060, 0)), "just outside the edge")


func test_describe_lists_effects() -> void:
	assert_eq(swamp.describe(), "speed 50% · spread +7°")
	assert_eq(TerrainType.new().describe(), "", "neutral terrain has no effects")


func test_blocks_movement() -> void:
	assert_false(swamp.blocks_movement())
	var lake := TerrainType.new()
	lake.passability = TerrainType.Passability.BLOCKS_MOVEMENT
	assert_true(lake.blocks_movement())


func test_open_ground_defaults() -> void:
	assert_eq(Terrain.speed_multiplier(null), 1.0)
	assert_eq(Terrain.spread_penalty_deg(null), 0.0)
	assert_eq(Terrain.range_multiplier(null), 1.0)


func test_motor_speed_multiplier_caps_top_speed() -> void:
	var motor := track(HoverMotor.new()) as HoverMotor
	motor.stats = UnitStats.new()
	motor.stats.max_speed = 200.0
	motor.stats.acceleration = 100000.0
	motor.speed_multiplier = 0.5
	var v := motor.step(Vector2.ZERO, Vector2.RIGHT, false, 1.0)
	assert_eq(v, Vector2(100, 0), "half speed in swamp")
