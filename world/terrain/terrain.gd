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


## The map's height field, or null without a Ground.
static func heights(tree: SceneTree) -> Heightfield:
	var ground := tree.get_first_node_in_group(Ground.GROUP) as Ground if tree else null
	return ground.heights() if ground else null


## Height difference (px) that earns the full high-ground bonuses.
const HIGH_FULL := 100.0
## Extra shot range and sight at that height above what you shoot or look at.
const RANGE_BONUS := 0.2
const SIGHT_BONUS := 0.25
## Speed lost (gained) per unit of gentle slope when climbing (descending).
const SLOPE_DRAG := 0.4
## Speed factor at the steepest climb (Heightfield.CLIFF_SLOPE), and the most
## gained going down.
const CLIMB_MIN := 0.3
const DESCENT_MAX := 1.15


## Altitude (px) at the point; 0 on flat maps.
static func height_at(tree: SceneTree, point: Vector2) -> float:
	var field := heights(tree)
	return field.height_at(point) if field else 0.0


## Whether no rise hides `to` from `from` (both at eye height).
static func line_of_sight(tree: SceneTree, from: Vector2, to: Vector2) -> bool:
	var field := heights(tree)
	if field == null or field.is_flat():
		return true
	return field.line_clear(from, field.height_at(from) + Heightfield.EYE, to, field.height_at(to) + Heightfield.EYE)


## Speed factor of the slope at `point` for something moving along `direction`.
static func slope_speed(field: Heightfield, point: Vector2, direction: Vector2) -> float:
	if field == null or field.is_flat() or direction == Vector2.ZERO:
		return 1.0
	return grade_speed(field.gradient_at(point).dot(direction.normalized()))


## Speed factor for a rise of `grade` px per px (negative = downhill): a mild
## effect on gentle ground, then a steep loss up to the cliff limit.
static func grade_speed(grade: float) -> float:
	if grade <= Heightfield.CLIMB_SLOPE:
		return minf(1.0 - grade * SLOPE_DRAG, DESCENT_MAX)
	var hard := clampf((grade - Heightfield.CLIMB_SLOPE) / (Heightfield.CLIFF_SLOPE - Heightfield.CLIMB_SLOPE), 0.0, 1.0)
	return lerpf(1.0 - Heightfield.CLIMB_SLOPE * SLOPE_DRAG, CLIMB_MIN, hard)


## `point`, or the nearest spot to it that a vehicle can reach: off cliffs and
## out of lakes and mountains. For things dropped or thrown onto the ground.
static func open_spot(tree: SceneTree, point: Vector2) -> Vector2:
	for ring in 12:
		var count := 1 if ring == 0 else 12
		for k in count:
			var spot := point + Vector2.from_angle(TAU * k / count) * ring * Heightfield.CELL
			if is_open(tree, spot):
				return spot
	return point


## Whether the ground at `point`, with a little room round it, can be driven on.
static func is_open(tree: SceneTree, point: Vector2) -> bool:
	var field := heights(tree)
	for offset: Vector2 in [Vector2.ZERO, Vector2(18, 0), Vector2(-18, 0), Vector2(0, 18), Vector2(0, -18)]:
		if field and field.is_blocked(point + offset):
			return false
	var type := at(tree, point)
	return type == null or not type.blocks_movement()


## Shot range factor for firing from `above` px higher than the target.
static func range_bonus(above: float) -> float:
	return 1.0 + RANGE_BONUS * clampf(above / HIGH_FULL, 0.0, 1.0)


## Sight factor for looking from `above` px higher.
static func sight_bonus(above: float) -> float:
	return 1.0 + SIGHT_BONUS * clampf(above / HIGH_FULL, 0.0, 1.0)


static func speed_multiplier(type: TerrainType) -> float:
	return type.speed_multiplier if type else 1.0


static func spread_penalty_deg(type: TerrainType) -> float:
	return type.spread_penalty_deg if type else 0.0


static func range_multiplier(type: TerrainType) -> float:
	return type.range_multiplier if type else 1.0


static func sight_multiplier(type: TerrainType) -> float:
	return type.sight_multiplier if type else 1.0
