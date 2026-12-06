@tool
extends McpTestSuite
## Salvage: a unit's scrap value equals its build cost, so at the default
## salvage multiplier (x1) wrecks give back exactly what the unit cost.

const BUILDABLES := [
	"res://data/buildables/harvester.tres",
	"res://data/buildables/light_tank.tres",
	"res://data/buildables/heavy_tank.tres",
	"res://data/buildables/sentry.tres",
]


func suite_name() -> String:
	return "salvage"


func test_unit_value_equals_cost() -> void:
	for path in BUILDABLES:
		var item := load(path) as BuildableData
		var unit := track(item.scene.instantiate()) as Unit
		assert_eq(unit.stats.scrap_value, item.cost, "%s value matches its cost" % item.display_name)
