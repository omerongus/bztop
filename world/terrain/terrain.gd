class_name Terrain
## Terrain lookups. The ground is "open" (null) unless a TerrainZone covers it.


## The terrain at the global `point`: the highest-priority zone containing it,
## or null for open ground.
static func at(tree: SceneTree, point: Vector2) -> TerrainType:
	if tree == null:
		return null
	var best: TerrainType = null
	for node in tree.get_nodes_in_group(TerrainZone.GROUP):
		var zone := node as TerrainZone
		if zone and zone.type and (best == null or zone.type.priority > best.priority) and zone.contains(point):
			best = zone.type
	return best


static func speed_multiplier(type: TerrainType) -> float:
	return type.speed_multiplier if type else 1.0


static func spread_penalty_deg(type: TerrainType) -> float:
	return type.spread_penalty_deg if type else 0.0


static func range_multiplier(type: TerrainType) -> float:
	return type.range_multiplier if type else 1.0


static func sight_multiplier(type: TerrainType) -> float:
	return type.sight_multiplier if type else 1.0
