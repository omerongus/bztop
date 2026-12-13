class_name SectorLayout
extends RefCounted
## One sector of an endless run (ENDLESS mode), generated from a seed: its
## size, where the player enters and where the exit is, the relief
## (HeightFeature specs), surface terrain, scrap fields, Brood pits and the
## markers the siege uses (Maws where waves come in, Expand* where new pits
## grow). Pure data and deterministic: the same seed and depth always give
## the same sector, so online both games build the same ground.
## Straight corridors from the entry to the exit, every Maw and every pit
## stay drivable, and the ground round every key point stays open: steep
## landforms and lakes are kept off them, and the real Heightfield is
## checked (see _repair()). Heightfield blocks every pocket cut off from the
## main open ground, so open key points are also connected ones.

## Half the playable size (px): the sector spans ±HALF_SIZE.
const HALF_SIZE := Vector2(1800, 1200)
## Distance (px) of the entry and the exit from their map edge.
const EDGE_INSET := 260.0
## Distance (px) of the Maws (where waves come in) from their map edge.
const MAW_INSET := 140.0
## Radius (px) of the open ground kept at the entry (the Foundry deploys
## there) and at the exit.
const CLEAR_RADIUS := 340.0
## Half width (px) of the drivable corridors from the entry to the key points.
const PATH_HALF_WIDTH := 110.0
## Scrap pieces in the whole sector (5 scrap each, ScrapField.piece_value):
## about one side's share of The Crossing, so scrap stays scarce.
const SCRAP_PIECES := 60
## Pieces of the field near the entry.
const HOME_FIELD_PIECES := 12
## Scrap fields, the home field included.
const FIELD_COUNT := 5
## Spawning Pits at the start.
const PIT_COUNT := 2
## Maws: two on the edge across from the entry (the front), one flank.
const MAW_COUNT := 3
## Markers where new pits may grow (BroodExpansion).
const EXPAND_COUNT := 4
## Landforms tried (some find no room and are skipped).
const FEATURE_COUNT := 14
## Radius (px) of the open ground kept round fields, pits and Expand markers.
const KEY_CLEAR_RADIUS := 120.0
## Rubble or swamp patches tried.
const SOFT_ZONE_COUNT := 4
## Lakes tried.
const LAKE_COUNT := 2
## Least distance (px) from the entry to a pit, a Maw, an Expand marker.
const MIN_PIT_DISTANCE := 1300.0
const MIN_MAW_DISTANCE := 1500.0
## Least distance (px) from a Maw to the exit, and between two Maws.
const MIN_MAW_EXIT_DISTANCE := 500.0
const MAW_SPACING := 600.0
const MIN_EXPAND_DISTANCE := 1000.0
## Least distance (px) between two pits, and between Expand markers and pits.
const PIT_SPACING := 600.0
const EXPAND_SPACING := 400.0
## Distance (px) of the home field from the entry: from x to y.
const HOME_FIELD_DISTANCE := Vector2(450, 650)
## Least distance (px) from the entry to the other fields, and between fields.
const MIN_FIELD_DISTANCE := 700.0
const FIELD_SPACING := 450.0
## Least distance (px) from a field to a Maw (Harvesters are not fed to waves).
const MIN_FIELD_MAW_DISTANCE := 500.0
## A hill is steep (kept off the corridors) above this height / radius.
const STEEP_RATIO := 0.35
## Random points tried for one placement.
const PLACE_TRIES := 40
## Landforms dropped at most to open blocked corridors (then the sector is
## made flat, which is always valid).
const MAX_REPAIRS := 12
## Spacing (px) of the checked points along corridors and in the clear discs.
const SAMPLE_STEP := 48.0

## Seed of this sector (also the Heightfield noise seed).
var sector_seed := 0
## Sectors already crossed in the run before this one.
var depth := 0
## Playable rectangle.
var area := Rect2()
## Where the player arrives (the Foundry starts here, packed).
var entry := Vector2.ZERO
## Where the exit (Lift Point) is, on the opposite edge.
var exit := Vector2.ZERO
## Where Brood waves come in.
var maws: Array[Vector2] = []
## Spawning Pits at the start.
var pits: Array[Vector2] = []
## Where new pits may grow.
var expands: Array[Vector2] = []
## Scrap fields: {position: Vector2, pieces: int, radius: float}.
var fields: Array[Dictionary] = []
## Landforms: {form: HeightFeature.Form, position: Vector2, radius: float,
## height: float, to: Vector2}.
var features: Array[Dictionary] = []
## Surface terrain: {type: String ("rubble", "swamp", "lake", the file name
## in data/terrain/), position: Vector2, polygon: PackedVector2Array}.
var zones: Array[Dictionary] = []


## The sector of `p_seed` at run depth `p_depth`.
static func generate(p_seed: int, p_depth := 0) -> SectorLayout:
	var layout := SectorLayout.new()
	layout.sector_seed = p_seed
	layout.depth = p_depth
	layout.area = Rect2(-HALF_SIZE, HALF_SIZE * 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var side := rng.randi_range(0, 3)
	layout.entry = edge_point(side, rng.randf_range(-0.5, 0.5), EDGE_INSET)
	layout.exit = edge_point(opposite(side), rng.randf_range(-0.5, 0.5), EDGE_INSET)
	layout._place_maws(rng, side)
	layout._place_pits(rng)
	layout._place_fields(rng)
	layout._place_expands(rng)
	layout._place_features(rng)
	layout._place_zones(rng)
	layout._repair()
	return layout


## A point `inset` px inside edge `side` (0 west, 1 east, 2 north, 3 south),
## at `t` (-1..1) along it.
static func edge_point(side: int, t: float, inset: float) -> Vector2:
	match side:
		0:
			return Vector2(-HALF_SIZE.x + inset, t * (HALF_SIZE.y - inset))
		1:
			return Vector2(HALF_SIZE.x - inset, t * (HALF_SIZE.y - inset))
		2:
			return Vector2(t * (HALF_SIZE.x - inset), -HALF_SIZE.y + inset)
	return Vector2(t * (HALF_SIZE.x - inset), HALF_SIZE.y - inset)


## The edge across from `side`.
static func opposite(side: int) -> int:
	return [1, 0, 3, 2][side]


## Segments [from, to] that must stay drivable: from the entry to the exit,
## every Maw and every pit.
func corridors() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = [PackedVector2Array([entry, exit])]
	for point: Vector2 in maws + pits:
		result.append(PackedVector2Array([entry, point]))
	return result


## Points whose surroundings (KEY_CLEAR_RADIUS) must stay open: the fields,
## pits and Expand markers.
func key_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for field: Dictionary in fields:
		result.append(field.position)
	result.append_array(pits)
	result.append_array(expands)
	return result


## New HeightFeature nodes for `features`, not in the tree: the caller adds
## or frees them.
func height_features() -> Array[HeightFeature]:
	var result: Array[HeightFeature] = []
	for spec: Dictionary in features:
		var feature := HeightFeature.new()
		feature.form = spec.form
		feature.position = spec.position
		feature.radius = spec.radius
		feature.height = spec.height
		feature.to = spec.to
		result.append(feature)
	return result


## The sector's height field, built like Ground builds it (same noise seed).
func heightfield() -> Heightfield:
	var nodes := height_features()
	var field := Heightfield.build(area, nodes, sector_seed)
	for node in nodes:
		node.free()
	return field


## Checked points that `field` blocks: along every corridor (its centre line
## and half way to each side), in the clear discs at the entry and exit, and
## round every key point. Empty when the sector is sound.
func blocked_points(field: Heightfield) -> PackedVector2Array:
	var bad := PackedVector2Array()
	for segment in corridors():
		var from := segment[0]
		var to := segment[1]
		var steps := maxi(1, ceili(from.distance_to(to) / SAMPLE_STEP))
		var side := (to - from).orthogonal().normalized() * PATH_HALF_WIDTH * 0.5
		for i in steps + 1:
			var point := from.lerp(to, float(i) / steps)
			for sample: Vector2 in [point, point + side, point - side]:
				if field.is_blocked(sample):
					bad.append(sample)
	for centre: Vector2 in [entry, exit]:
		for sample in disc_points(centre, CLEAR_RADIUS):
			if field.is_blocked(sample):
				bad.append(sample)
	for centre in key_points():
		for sample in disc_points(centre, KEY_CLEAR_RADIUS):
			if field.is_blocked(sample):
				bad.append(sample)
	return bad


## Grid points (SAMPLE_STEP apart) within `radius` of `centre`.
static func disc_points(centre: Vector2, radius: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var steps := ceili(radius / SAMPLE_STEP)
	for x in range(-steps, steps + 1):
		for y in range(-steps, steps + 1):
			var offset := Vector2(x, y) * SAMPLE_STEP
			if offset.length() <= radius:
				result.append(centre + offset)
	return result


## Total scrap pieces of the fields.
func scrap_pieces() -> int:
	var total := 0
	for field: Dictionary in fields:
		total += int(field.pieces)
	return total


## How far (px) the edge of landform `spec`'s footprint is from `point`
## (negative inside it).
static func feature_distance(spec: Dictionary, point: Vector2) -> float:
	var centre: Vector2 = spec.position
	if spec.form == HeightFeature.Form.RIDGE:
		centre = Geometry2D.get_closest_point_to_segment(point, spec.position, spec.position + spec.to)
	return point.distance_to(centre) - spec.radius * 1.3


## Whether landform `spec` can make cliffs (then it stays off the corridors).
static func is_steep(spec: Dictionary) -> bool:
	if spec.form == HeightFeature.Form.RIDGE:
		return true
	return spec.form == HeightFeature.Form.HILL and spec.height / spec.radius > STEEP_RATIO


## Distance (px) from `point` to the nearest corridor's centre line.
func corridor_distance(point: Vector2) -> float:
	var best := INF
	for segment in corridors():
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		best = minf(best, point.distance_to(closest))
	return best


## A random point at least `inset` px inside the area.
func _random_inside(rng: RandomNumberGenerator, inset: float) -> Vector2:
	return Vector2(rng.randf_range(-HALF_SIZE.x + inset, HALF_SIZE.x - inset),
		rng.randf_range(-HALF_SIZE.y + inset, HALF_SIZE.y - inset))


## The first of PLACE_TRIES random points (at least `inset` px inside) for
## which `rule` holds; when none does, the last one tried if `fallback`, else
## Vector2.INF.
func _pick(rng: RandomNumberGenerator, inset: float, rule: Callable, fallback := true) -> Vector2:
	var point := Vector2.INF
	for i in PLACE_TRIES:
		point = _random_inside(rng, inset)
		if rule.call(point):
			return point
	return point if fallback else Vector2.INF


## Two Maws on the edge across from the entry and a flank Maw on one of the
## side edges, all far from the entry, the exit and each other.
func _place_maws(rng: RandomNumberGenerator, entry_side: int) -> void:
	var front := opposite(entry_side)
	var sides := [0, 1, 2, 3].filter(func(s: int) -> bool: return s != entry_side and s != front)
	var flank: int = sides[rng.randi_range(0, sides.size() - 1)]
	# The two front Maws are chosen together (one alone can leave no room for the other).
	var best_pair: Array[Vector2] = []
	var best_slack := -INF
	for i in PLACE_TRIES * 2:
		var a := edge_point(front, rng.randf_range(-0.9, 0.9), MAW_INSET)
		var b := edge_point(front, rng.randf_range(-0.9, 0.9), MAW_INSET)
		var slack := minf(minf(_maw_slack(a), _maw_slack(b)), a.distance_to(b) - MAW_SPACING)
		if slack > best_slack:
			best_pair = [a, b]
			best_slack = slack
		if slack >= 0.0:
			break
	maws.append_array(best_pair)
	var best := Vector2.ZERO
	best_slack = -INF
	for i in PLACE_TRIES:
		var point := edge_point(flank, rng.randf_range(-0.9, 0.9), MAW_INSET)
		var slack := _maw_slack(point)
		if slack > best_slack:
			best = point
			best_slack = slack
		if slack >= 0.0:
			break
	maws.append(best)


## How far (px) a Maw at `point` is beyond its nearest limit (entry, exit,
## other Maws); negative when it breaks one.
func _maw_slack(point: Vector2) -> float:
	var slack := minf(point.distance_to(entry) - MIN_MAW_DISTANCE, point.distance_to(exit) - MIN_MAW_EXIT_DISTANCE)
	for maw in maws:
		slack = minf(slack, point.distance_to(maw) - MAW_SPACING)
	return slack


func _place_pits(rng: RandomNumberGenerator) -> void:
	for i in PIT_COUNT:
		var rule := func(p: Vector2) -> bool:
			for q: Vector2 in pits:
				if p.distance_to(q) < PIT_SPACING:
					return false
			return p.distance_to(entry) >= MIN_PIT_DISTANCE and p.distance_to(exit) >= CLEAR_RADIUS + 150.0
		pits.append(_pick(rng, 300.0, rule))


func _place_fields(rng: RandomNumberGenerator) -> void:
	var near_entry := func(p: Vector2) -> bool:
		var d := p.distance_to(entry)
		return d >= HOME_FIELD_DISTANCE.x and d <= HOME_FIELD_DISTANCE.y and _far_from_maws(p)
	var home := _pick(rng, 250.0, near_entry)
	fields.append({position = home, pieces = HOME_FIELD_PIECES, radius = _field_radius(HOME_FIELD_PIECES)})
	var rest := SCRAP_PIECES - HOME_FIELD_PIECES
	var others := FIELD_COUNT - 1
	for i in others:
		var pieces := rest / others + (1 if i < rest % others else 0)
		var rule := func(p: Vector2) -> bool:
			for f: Dictionary in fields:
				if p.distance_to(f.position) < FIELD_SPACING:
					return false
			for q: Vector2 in pits:
				if p.distance_to(q) < 300.0:
					return false
			return p.distance_to(entry) >= MIN_FIELD_DISTANCE and p.distance_to(exit) >= CLEAR_RADIUS \
				and _far_from_maws(p)
		var point := _pick(rng, 250.0, rule)
		fields.append({position = point, pieces = pieces, radius = _field_radius(pieces)})


## Whether `point` is at least MIN_FIELD_MAW_DISTANCE from every Maw.
func _far_from_maws(point: Vector2) -> bool:
	for maw in maws:
		if point.distance_to(maw) < MIN_FIELD_MAW_DISTANCE:
			return false
	return true


## Scatter radius (px) of a field of `pieces`.
static func _field_radius(pieces: int) -> float:
	return 70.0 + pieces * 4.0


func _place_expands(rng: RandomNumberGenerator) -> void:
	for i in EXPAND_COUNT:
		var rule := func(p: Vector2) -> bool:
			for q: Vector2 in pits + expands:
				if p.distance_to(q) < EXPAND_SPACING:
					return false
			return p.distance_to(entry) >= MIN_EXPAND_DISTANCE and p.distance_to(exit) >= CLEAR_RADIUS
		expands.append(_pick(rng, 250.0, rule))


func _place_features(rng: RandomNumberGenerator) -> void:
	for i in FEATURE_COUNT:
		var spec := {form = HeightFeature.Form.HILL, position = Vector2.ZERO, radius = 0.0, height = 0.0, to = Vector2.ZERO}
		var roll := rng.randf()
		if roll < 0.45:
			spec.radius = rng.randf_range(200.0, 420.0)
			spec.height = spec.radius * rng.randf_range(0.15, 0.6)
		elif roll < 0.75:
			spec.form = HeightFeature.Form.RIDGE
			spec.radius = rng.randf_range(110.0, 160.0)
			spec.height = rng.randf_range(120.0, 260.0)
			spec.to = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(300.0, 800.0)
		else:
			spec.form = HeightFeature.Form.CRATER
			spec.radius = rng.randf_range(200.0, 320.0)
			spec.height = rng.randf_range(30.0, 60.0)
		var steep := is_steep(spec)
		var rule := func(p: Vector2) -> bool:
			var placed := spec.duplicate()
			placed.position = p
			if feature_distance(placed, entry) < CLEAR_RADIUS or feature_distance(placed, exit) < CLEAR_RADIUS:
				return false
			if not steep:
				return true
			for q in key_points():
				if feature_distance(placed, q) < KEY_CLEAR_RADIUS:
					return false
			return _clear_of_corridors(placed)
		var point := _pick(rng, 200.0, rule, false)
		if point.is_finite():
			spec.position = point
			features.append(spec)


## Whether the footprint of landform `spec` stays off every corridor.
func _clear_of_corridors(spec: Dictionary) -> bool:
	for segment in corridors():
		var ends := [segment[0], segment[1]]
		if spec.form == HeightFeature.Form.RIDGE:
			var a: Vector2 = spec.position
			var b: Vector2 = spec.position + spec.to
			if Geometry2D.segment_intersects_segment(a, b, ends[0], ends[1]) != null:
				return false
			for p: Vector2 in [a, b]:
				var c := Geometry2D.get_closest_point_to_segment(p, ends[0], ends[1])
				if p.distance_to(c) < spec.radius * 1.3 + PATH_HALF_WIDTH:
					return false
			for p: Vector2 in ends:
				var c := Geometry2D.get_closest_point_to_segment(p, a, b)
				if p.distance_to(c) < spec.radius * 1.3 + PATH_HALF_WIDTH:
					return false
		else:
			var c := Geometry2D.get_closest_point_to_segment(spec.position, ends[0], ends[1])
			if spec.position.distance_to(c) < spec.radius * 1.3 + PATH_HALF_WIDTH:
				return false
	return true


func _place_zones(rng: RandomNumberGenerator) -> void:
	for i in SOFT_ZONE_COUNT:
		var type := "swamp" if rng.randf() < 0.5 else "rubble"
		var radius := rng.randf_range(120.0, 240.0)
		var squash := rng.randf_range(0.6, 1.0) if type == "swamp" else 1.0
		var soft_rule := func(p: Vector2) -> bool:
			return p.distance_to(entry) >= CLEAR_RADIUS + radius and p.distance_to(exit) >= CLEAR_RADIUS + radius
		var point := _pick(rng, 200.0, soft_rule, false)
		if point.is_finite():
			zones.append({type = type, position = point, polygon = _blob(rng, radius, squash)})
	for i in LAKE_COUNT:
		var radius := rng.randf_range(150.0, 230.0)
		var lake_rule := func(p: Vector2) -> bool:
			if p.distance_to(entry) < CLEAR_RADIUS + radius or p.distance_to(exit) < CLEAR_RADIUS + radius:
				return false
			if corridor_distance(p) < radius * 1.15 + PATH_HALF_WIDTH:
				return false
			for q: Vector2 in pits + expands:
				if p.distance_to(q) < radius + 150.0:
					return false
			for f: Dictionary in fields:
				if p.distance_to(f.position) < radius + f.radius:
					return false
			return true
		var point := _pick(rng, 250.0, lake_rule, false)
		if point.is_finite():
			zones.append({type = "lake", position = point, polygon = _blob(rng, radius, 1.0)})


## An irregular round outline of radius about `radius` (relative to its centre).
static func _blob(rng: RandomNumberGenerator, radius: float, squash: float, corners := 11) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in corners:
		var angle := TAU * i / corners
		var k := rng.randf_range(0.78, 1.12)
		points.append(Vector2(cos(angle) * radius * k, sin(angle) * radius * k * squash).round())
	return points


## Drops the landform nearest a blocked point until no checked point is
## blocked; after MAX_REPAIRS the sector is made flat.
func _repair() -> void:
	for attempt in MAX_REPAIRS + 1:
		var bad := blocked_points(heightfield())
		if bad.is_empty():
			return
		if attempt == MAX_REPAIRS or features.is_empty():
			break
		features.remove_at(_nearest_feature(bad[0]))
	features.clear()


## Index of the landform whose footprint is nearest `point`.
func _nearest_feature(point: Vector2) -> int:
	var best := 0
	for i in features.size():
		if feature_distance(features[i], point) < feature_distance(features[best], point):
			best = i
	return best
