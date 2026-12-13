@tool
extends McpTestSuite
## The Brood: their scenes and profiles load, spawners cap their waves, and
## their units cost what they drop.


func suite_name() -> String:
	return "brood"


func test_every_scene_loads_as_a_unit() -> void:
	for key: String in Brood.SCENES:
		var packed := Brood.scene(key)
		assert_true(packed != null, key)
		var unit := packed.instantiate() as Unit
		assert_true(unit != null, "%s is a Unit" % key)
		assert_true(unit.stats != null, "%s has stats" % key)
		assert_eq(SpriteCatalog.key_of(unit), key, "%s: the stats file is named like the art" % key)
		unit.free()


func test_fighters_have_profiles() -> void:
	for key: String in ["skitter", "stalker", "brute"]:
		assert_true(Brood.profile(key) != null, key)
	assert_true(Brood.profile("spawning_pit") != null, "buildings get the default profile")
	assert_true(Brood.scene("nothing") == null, "unknown key")


func test_wave_count_respects_the_cap() -> void:
	assert_eq(BroodSpawner.wave_count(0, 8, 3), 3)
	assert_eq(BroodSpawner.wave_count(6, 8, 3), 2)
	assert_eq(BroodSpawner.wave_count(8, 8, 3), 0)
	assert_eq(BroodSpawner.wave_count(10, 8, 3), 0)


func test_buildings_have_a_spawner() -> void:
	for key: String in ["spawning_pit", "hive_core"]:
		var unit := Brood.scene(key).instantiate()
		assert_true(unit.get_node_or_null("BroodSpawner") is BroodSpawner, key)
		unit.free()


func test_pit_is_a_drop_off() -> void:
	var pit: Node = load("res://units/brood/spawning_pit.tscn").instantiate()
	assert_true(pit.get_node_or_null("DropOff") is DropOff, "the pit takes in the scrap Gorgers unload")
	pit.free()


func test_drop_off_signals_accepted() -> void:
	var drop := DropOff.new()
	assert_true(drop.has_signal("accepted"), "a DropOff reports the scrap it takes in")
	drop.free()


func test_spawner_feeds() -> void:
	var spawner := BroodSpawner.new()
	assert_eq(spawner.scrap_per_skitter, 60, "scrap per Skitter born")
	assert_eq(spawner.fed_cap, 6, "most fed Skitters alive at once")
	assert_eq(spawner.gestation, 4.0, "seconds a fed Skitter gestates")
	assert_eq(BroodSpawner.FOOD_MAX, 180, "most scrap a pit stores")
	assert_true(spawner.has_method("hatch"), "a fed spawner hatches Skitters")
	spawner.free()


## Pruning drops freed units. Regression note: the lambdas were typed
## `u: Unit`, which logs "Cannot convert argument 1 from Object to Object"
## on a freed unit (seen in ENDLESS runs). Godot only logs that error, so
## this test checks the result; the logged error shows in the editor log.
func test_prune_drops_freed_units() -> void:
	var spawner := BroodSpawner.new()
	var unit := Brood.scene("skitter").instantiate() as Unit
	spawner.spawned.append(unit)
	unit.free()
	spawner._prune()
	assert_eq(spawner.spawned.size(), 0, "a freed unit is dropped without an error")
	spawner.free()
