class_name Placement
## Where things may be put down on the ground plane: a deploying Foundry or a
## structure built by a Constructor. Pure queries, no side effects.

## Lowest terrain speed multiplier allowed by default (open and high ground
## yes; rubble and swamp no).
const MIN_GROUND_SPEED := 0.8
## Most the height may vary (px) under something put down.
const MAX_UNEVEN := 28.0


## Why `shape` can't be placed at `point` ("" = it can). Checks the ground
## (water, mountains, soft ground) at the shape's corners and centre, walls
## and rocks, and, with `check_units`, units in the way (except `exclude`).
static func problem(node: Node2D, point: Vector2, shape: Shape2D, exclude: Array[RID] = [], check_units := false) -> String:
	var tree := node.get_tree()
	var extent := shape.get_rect().size * 0.5
	var lowest := INF
	var highest := -INF
	for x in 3:
		for y in 3:
			var height := Terrain.height_at(tree, point + Vector2(x - 1, y - 1) * extent)
			lowest = minf(lowest, height)
			highest = maxf(highest, height)
			var type := Terrain.at(tree, point + Vector2(x - 1, y - 1) * extent)
			if type and type.passability != TerrainType.Passability.OPEN:
				return "water or mountains in the way"
			if Terrain.speed_multiplier(type) < MIN_GROUND_SPEED:
				return "needs firm ground (not %s)" % type.display_name.to_lower()
	if highest - lowest > MAX_UNEVEN:
		return "needs flat ground"
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, point)
	query.collision_mask = Layers.WORLD | Layers.WATER | (Layers.UNITS if check_units else 0)
	query.exclude = exclude
	var space := node.get_world_2d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return "blocked" if check_units else "too close to rocks or buildings"
	return ""
