class_name Builder
extends Node
## What a Constructor can build in the field. Structures are BuildableData
## whose scene is a Unit that can't move (Gun Tower, Scrap Silo); they need
## `footprint_radius` px of clear, firm ground.

## Structures, in menu/hotkey order.
@export var structures: Array[BuildableData] = []


## The Builder of `unit`, or null.
static func of(unit: Node) -> Builder:
	return unit.get_node_or_null("Builder") as Builder if unit else null


## Why `item` can't be built at `site` ("" = it can). `node` gives the
## physics world; `exclude` (e.g. the constructor) is ignored; units in the
## way count with `check_units`.
static func site_problem(node: Node2D, item: BuildableData, site: Vector2, exclude: Array[RID] = [], check_units := false) -> String:
	var shape := CircleShape2D.new()
	shape.radius = item.footprint_radius
	var problem := Placement.problem(node, site, shape, exclude, check_units)
	if problem != "":
		return problem
	for node2 in node.get_tree().get_nodes_in_group(Foundry.GROUP):
		var foundry := node2 as Foundry
		if foundry.mode != Foundry.Mode.PACKED and Rect2(foundry.global_position - foundry.size * 0.5, foundry.size) \
				.grow(item.footprint_radius).has_point(site):
			return "on a Foundry"
	return ""
