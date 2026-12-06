@tool
extends McpTestSuite
## Tech requirements and armor damage.


func suite_name() -> String:
	return "tech_tree"


func test_item_without_requirement_is_available() -> void:
	assert_eq(TechTree.locked_by(null, Team.Id.BLUE, BuildableData.new()), null)


func test_item_with_requirement_is_locked_without_it() -> void:
	var tech := load("res://data/buildables/tech_center.tres") as BuildableData
	var rocket := load("res://data/buildables/rocket_tank.tres") as BuildableData
	assert_eq(rocket.requires, tech, "rocket tank needs a tech center")
	assert_eq(TechTree.locked_by(null, Team.Id.BLUE, rocket), tech)


func test_rockets_hit_armor_harder_small_arms_softer() -> void:
	var rockets := load("res://weapons/data/rockets.tres") as WeaponData
	var scout_gun := load("res://weapons/data/scout_gun.tres") as WeaponData
	var heavy := track(load("res://units/heavy_tank.tscn").instantiate()) as Unit
	var light := track(load("res://units/tank.tscn").instantiate()) as Unit
	assert_true(heavy.stats.armored and not light.stats.armored)
	assert_eq(rockets.damage_against(light), rockets.damage)
	assert_true(rockets.damage_against(heavy) > rockets.damage * 2.0)
	assert_true(scout_gun.damage_against(heavy) < scout_gun.damage)
