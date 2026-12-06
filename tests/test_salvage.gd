@tool
extends McpTestSuite
## Salvage: destroyed units give back close to their build cost, so scrap is
## roughly conserved and fighting is an income source once fields run dry.

const BUILDABLES := [
	"res://data/buildables/harvester.tres",
	"res://data/buildables/light_tank.tres",
	"res://data/buildables/heavy_tank.tres",
	"res://data/buildables/sentry.tres",
]


func suite_name() -> String:
	return "salvage"


func test_wreck_value_close_to_cost() -> void:
	for path in BUILDABLES:
		var item := load(path) as BuildableData
		var unit := track(item.scene.instantiate()) as Unit
		var ratio := unit.stats.scrap_value / float(item.cost)
		assert_true(ratio >= 0.8 and ratio <= 1.0, "%s drops %d for cost %d" % [item.display_name, unit.stats.scrap_value, item.cost])
