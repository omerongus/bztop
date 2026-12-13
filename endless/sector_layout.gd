class_name SectorLayout
extends RefCounted
## One sector of an endless run (ENDLESS mode), generated from a seed: its
## size, where the player enters and where the exit is, the relief
## (HeightFeature specs), surface terrain, scrap fields, Brood pits and the
## markers the siege uses (Maws where waves come in, Expand* where new pits
## grow). Pure data and deterministic: the same seed and depth always give
## the same sector, so online both games build the same ground.
## A wall of ridge pieces (cliffs) crosses the map at wall_depth with one or
## two gaps. The front (Maws, exit, pits) is reached through the gaps only;
## the base side holds the entry, the fields and a flank Maw. Corridors stay
## drivable, and steep landforms and lakes are kept off them and off the
## gaps' throats. The real Heightfield is checked (see _repair()). Heightfield
## blocks every pocket cut off from the main open ground, so open key points
## are also connected ones.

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
## Maws: two on the edge across from the entry (the front), one flank on the
## base side of the wall.
const MAW_COUNT := 3
## Markers where new pits may grow (BroodExpansion).
const EXPAND_COUNT := 4
## Landforms tried (some find no room and are skipped), besides the wall.
const FEATURE_COUNT := 14
## Radius (px) of the open ground kept round fields, pits and Expand markers.
const KEY_CLEAR_RADIUS := 120.0
## Rubble or swamp patches tried.
const SOFT_ZONE_COUNT := 4
## Lakes tried.
const LAKE_COUNT := 2
## Least distance (px) from the entry to a pit or a front Maw.
const MIN_PIT_DISTANCE := 1300.0
const MIN_MAW_DISTANCE := 1500.0
## Least distance (px) from the entry to the flank Maw (it sits on the base
## side, nearer than the front).
const MIN_FLANK_DISTANCE := 1200.0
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
## Random points tried for a placement with a thin band of room: the pits,
## the Expand markers (beyond the wall) and the home field (near the entry,
## behind the wall).
const SCARCE_TRIES := 200
## Landforms dropped at most to open blocked corridors (then the sector is
## made flat, which is always valid).
const MAX_REPAIRS := 12
## Spacing (px) of the checked points along corridors and in the clear discs.
const SAMPLE_STEP := 48.0
## Footprint of a landform: its radius times this (see feature_distance()).
const FOOTPRINT := 1.3
## Share of the entry-to-far-Maw distance (along the axis) at which the wall
## stands: its depth is this share, drawn in range.
const WALL_FRACTION := Vector2(0.5, 0.6)
## Ridge half width (px) of the wall pieces, drawn in range.
const WALL_RADIUS := Vector2(110.0, 140.0)
## Peak height (px) of the wall pieces, drawn in range. Height / radius stays
## above 1.2 so the flanks are cliffs (Heightfield.CLIFF_SLOPE).
const WALL_HEIGHT := Vector2(200.0, 260.0)
## Length (px) of one wall piece, drawn in range.
const WALL_PIECE := Vector2(450.0, 750.0)
## Shortest wall piece or stretch of wall (px).
const WALL_MIN_PIECE := 150.0
## How far (px) the wall runs past each side edge of the map.
const WALL_OVERHANG := 100.0
## Each joint between wall pieces moves up to this (px) along the axis.
const WALL_JITTER := 120.0
## Clear width (px) of a gap between the wall stretches beside it, drawn in range.
const GAP_WIDTH := Vector2(280.0, 340.0)
## Chance (0..1) that the wall has two gaps, else one.
const TWO_GAP_CHANCE := 0.65
## Corridors cross a gap straight along the axis, this far (px) each way.
const GAP_THROAT := 300.0
## A wall stretch ends this many radii from its gap's centre line, at the
## cliff edge of its ridge (about 0.9 of the radius), so the gap's cliff-free
## width is about GAP_WIDTH.
const GAP_EDGE := 0.9
## Fields and the flank Maw stay at least this far (px) behind the wall.
const WALL_BASE_MARGIN := 300.0
## Pits and Expand markers stay this far (px) past the wall, beyond the
## margin of the field and marker rule.
const FRONT_MARGIN := 200.0
## Extra clearance (px) of pits and Expand markers from the wall pieces.
const WALL_CLEAR := 40.0
## Least clear distance (px) between a gap's throat and any landform or lake.
const THROAT_CLEARANCE := 150.0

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
## Inward normal of the entry's edge: the direction from the entry into the map.
var axis := Vector2.ZERO
## Depth (px along `axis` from the entry) of the wall's line.
var wall_depth := 0.0
## Centres of the wall's gaps, on its line (empty only in a fallback).
var gaps: Array[Vector2] = []
## Where Brood waves come in: [front, front, flank]; maws[2] is the flank.
var maws: Array[Vector2] = []
## Spawning Pits at the start.
var pits: Array[Vector2] = []
## Where new pits may grow.
var expands: Array[Vector2] = []
## Scrap fields: {position: Vector2, pieces: int, radius: float}. The home
## field is first; the second is on the base side.
var fields: Array[Dictionary] = []
## Landforms: {form: HeightFeature.Form, position: Vector2, radius: float,
## height: float, to: Vector2, wall: bool}. Wall pieces are RIDGE specs with
## wall true.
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
	layout.axis = inward(side)
	layout._place_wall(rng, side)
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


## The inward normal of edge `side` (see edge_point()): the direction from
## that edge into the map.
static func inward(side: int) -> Vector2:
	match side:
		0:
			return Vector2.RIGHT
		1:
			return Vector2.LEFT
		2:
			return Vector2.DOWN
	return Vector2.UP


## Segments that must stay drivable. Each gap's throat (see
## _throat_segments()) is reached from the entry; the two front Maws, every
## pit and the exit are reached from the far side of their nearest gap; the
## flank Maw is reached straight from the entry. Without gaps (a fallback),
## straight from the entry to the exit, every Maw and every pit.
func corridors() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if gaps.is_empty():
		result.append(PackedVector2Array([entry, exit]))
		for point: Vector2 in maws + pits:
			result.append(PackedVector2Array([entry, point]))
		return result
	for segment in _throat_segments():
		result.append(PackedVector2Array([entry, segment[0]]))
		result.append(segment)
	for target: Vector2 in maws.slice(0, 2) + pits + [exit]:
		var gap := _nearest_gap(target)
		result.append(PackedVector2Array([gap + axis * GAP_THROAT, target]))
	if maws.size() > 2:
		result.append(PackedVector2Array([entry, maws[2]]))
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
	return point.distance_to(centre) - spec.radius * FOOTPRINT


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


## Depth (px) of `point` into the map from the entry, along the axis.
func _depth(point: Vector2) -> float:
	return (point - entry).dot(axis)


## Whether `point` is on the base side of the wall (the entry's side), with
## WALL_BASE_MARGIN to spare.
func _on_base(point: Vector2) -> bool:
	return _depth(point) <= wall_depth - WALL_BASE_MARGIN


## Whether `point` is on the front side of the wall, FRONT_MARGIN beyond it.
func _on_front(point: Vector2) -> bool:
	return _depth(point) >= wall_depth + FRONT_MARGIN


## The point on the wall's line at lateral coordinate `s` (p.dot(v) == s,
## with v the axis turned a quarter turn) and `jitter` px deeper than
## wall_depth.
func _wall_point(s: float, jitter: float) -> Vector2:
	var v := axis.orthogonal()
	return entry + axis * (wall_depth + jitter) + v * (s - entry.dot(v))


## Whether `point` is at least `margin` px from every wall piece.
func _off_walls(point: Vector2, margin: float) -> bool:
	for spec: Dictionary in features:
		if spec.wall and feature_distance(spec, point) < margin:
			return false
	return true


## A random point at least `inset` px inside the area.
func _random_inside(rng: RandomNumberGenerator, inset: float) -> Vector2:
	return Vector2(rng.randf_range(-HALF_SIZE.x + inset, HALF_SIZE.x - inset),
		rng.randf_range(-HALF_SIZE.y + inset, HALF_SIZE.y - inset))


## The first of `tries` random points (at least `inset` px inside) for which
## `rule` holds; when none does, the last one tried if `fallback`, else
## Vector2.INF.
func _pick(rng: RandomNumberGenerator, inset: float, rule: Callable, fallback := true, tries := PLACE_TRIES) -> Vector2:
	var point := Vector2.INF
	for i in tries:
		point = _random_inside(rng, inset)
		if rule.call(point):
			return point
	return point if fallback else Vector2.INF


## Lays the wall across the map at wall_depth: one or two gaps, and the ridge
## pieces of the stretches between them (added to features). Sets wall_depth,
## gaps and the wall pieces.
func _place_wall(rng: RandomNumberGenerator, side: int) -> void:
	var far := _depth(edge_point(opposite(side), 0.0, MAW_INSET))
	wall_depth = far * rng.randf_range(WALL_FRACTION.x, WALL_FRACTION.y)
	var span := HALF_SIZE.y if absf(axis.x) > 0.5 else HALF_SIZE.x
	var gap_lateral: Array[float] = []
	if rng.randf() < TWO_GAP_CHANCE:
		gap_lateral.append(rng.randf_range(-0.65 * span, -0.15 * span))
		gap_lateral.append(rng.randf_range(0.15 * span, 0.65 * span))
	else:
		gap_lateral.append(rng.randf_range(-0.4 * span, 0.4 * span))
	var widths: Array[float] = []
	for i in gap_lateral.size():
		widths.append(rng.randf_range(GAP_WIDTH.x, GAP_WIDTH.y))
	var radii: Array[float] = []
	for i in gap_lateral.size() + 1:
		radii.append(rng.randf_range(WALL_RADIUS.x, WALL_RADIUS.y))
	var stretches := _wall_stretches(gap_lateral, widths, radii, span)
	if gap_lateral.size() == 2 and _too_short(stretches):
		# The middle stretch would be too short: keep only the first gap.
		gap_lateral.pop_back()
		widths.pop_back()
		stretches = _wall_stretches(gap_lateral, widths, radii, span)
	gaps.clear()
	for s in gap_lateral:
		gaps.append(_wall_point(s, 0.0))
	for k in stretches.size():
		_add_stretch(rng, stretches[k], radii[k], k > 0, k < gap_lateral.size())


## Lateral [start, end] of each stretch of wall left between the gaps. Stretch
## k is radius radii[k] wide; it ends GAP_EDGE radii short of the gap's edge.
static func _wall_stretches(gap_lateral: Array[float], widths: Array[float],
		radii: Array[float], span: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var start := -span - WALL_OVERHANG
	for k in gap_lateral.size():
		var stop := gap_lateral[k] - widths[k] * 0.5 - radii[k] * GAP_EDGE
		result.append(Vector2(start, stop))
		start = gap_lateral[k] + widths[k] * 0.5 + radii[k + 1] * GAP_EDGE
	result.append(Vector2(start, span + WALL_OVERHANG))
	return result


## Whether any stretch is shorter than WALL_MIN_PIECE (or reversed).
static func _too_short(stretches: Array[Vector2]) -> bool:
	for bounds: Vector2 in stretches:
		if bounds.y - bounds.x < WALL_MIN_PIECE:
			return true
	return false


## Adds the ridge pieces of one stretch `bounds` (lateral start and end) to
## features, with `radius`. The joints beside a gap get no jitter, so the gap
## stays square to the axis.
func _add_stretch(rng: RandomNumberGenerator, bounds: Vector2, radius: float,
		gap_before: bool, gap_after: bool) -> void:
	var cuts := _cut_stretch(rng, bounds)
	var joints: Array[Vector2] = []
	for j in cuts.size():
		var edge := (j == 0 and gap_before) or (j == cuts.size() - 1 and gap_after)
		var jitter := 0.0 if edge else rng.randf_range(-WALL_JITTER, WALL_JITTER)
		joints.append(_wall_point(cuts[j], jitter))
	for j in joints.size() - 1:
		features.append({form = HeightFeature.Form.RIDGE, position = joints[j],
			to = joints[j + 1] - joints[j], radius = radius,
			height = rng.randf_range(WALL_HEIGHT.x, WALL_HEIGHT.y), wall = true})


## Lateral cut points of a stretch: pieces of WALL_PIECE px, the last one
## taking the rest, so no piece is shorter than WALL_MIN_PIECE.
func _cut_stretch(rng: RandomNumberGenerator, bounds: Vector2) -> Array[float]:
	var cuts: Array[float] = [bounds.x]
	var at := bounds.x
	var step := rng.randf_range(WALL_PIECE.x, WALL_PIECE.y)
	while at + step <= bounds.y - WALL_MIN_PIECE:
		at += step
		cuts.append(at)
		step = rng.randf_range(WALL_PIECE.x, WALL_PIECE.y)
	cuts.append(bounds.y)
	return cuts


## Two Maws on the edge across from the entry (the front) and a flank Maw on
## a side edge, on the base side of the wall; all far from the entry, the
## exit and each other.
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
	# The flank: its own side edge first, the other side edge when no spot works there.
	var other: int = sides[1] if sides[0] == flank else sides[0]
	var best := Vector2.ZERO
	best_slack = -INF
	for edge: int in [flank, other]:
		for i in PLACE_TRIES:
			var point := edge_point(edge, rng.randf_range(-0.9, 0.9), MAW_INSET)
			var slack := _flank_slack(point)
			if slack > best_slack:
				best = point
				best_slack = slack
			if slack >= 0.0:
				break
		if best_slack >= 0.0:
			break
	maws.append(best)


## How far (px) a Maw at `point` is beyond its nearest limit (entry, exit,
## other Maws); negative when it breaks one.
func _maw_slack(point: Vector2) -> float:
	var slack := minf(point.distance_to(entry) - MIN_MAW_DISTANCE, point.distance_to(exit) - MIN_MAW_EXIT_DISTANCE)
	for maw in maws:
		slack = minf(slack, point.distance_to(maw) - MAW_SPACING)
	return slack


## How far (px) the flank Maw at `point` is beyond its nearest limit (the
## entry distance, the base side, the other Maws); negative when it breaks one.
func _flank_slack(point: Vector2) -> float:
	var slack := minf(point.distance_to(entry) - MIN_FLANK_DISTANCE, wall_depth - WALL_BASE_MARGIN - _depth(point))
	for maw in maws:
		slack = minf(slack, point.distance_to(maw) - MAW_SPACING)
	return slack


## A point for `rule`; when none of SCARCE_TRIES fits, one that keeps only
## the `hard` rule (the side of the wall and its clearances: spacing gives
## way first), and only then any point.
func _pick_relaxed(rng: RandomNumberGenerator, inset: float, rule: Callable, hard: Callable) -> Vector2:
	var point := _pick(rng, inset, rule, false, SCARCE_TRIES)
	if point.is_finite():
		return point
	return _pick(rng, inset, hard, true, SCARCE_TRIES)


func _place_pits(rng: RandomNumberGenerator) -> void:
	for i in PIT_COUNT:
		var rule := func(p: Vector2) -> bool:
			for q: Vector2 in pits:
				if p.distance_to(q) < PIT_SPACING:
					return false
			return p.distance_to(entry) >= MIN_PIT_DISTANCE and p.distance_to(exit) >= CLEAR_RADIUS + 150.0 \
				and _on_front(p) and _off_walls(p, KEY_CLEAR_RADIUS + WALL_CLEAR)
		var hard := func(p: Vector2) -> bool:
			return p.distance_to(exit) >= CLEAR_RADIUS + 150.0 and _on_front(p) \
				and _off_walls(p, KEY_CLEAR_RADIUS + WALL_CLEAR)
		pits.append(_pick_relaxed(rng, 300.0, rule, hard))


func _place_fields(rng: RandomNumberGenerator) -> void:
	var home_radius := _field_radius(HOME_FIELD_PIECES)
	var near_entry := func(p: Vector2) -> bool:
		var d := p.distance_to(entry)
		return d >= HOME_FIELD_DISTANCE.x and d <= HOME_FIELD_DISTANCE.y and _far_from_maws(p) \
			and _on_base(p) and _off_walls(p, home_radius + KEY_CLEAR_RADIUS)
	var home := _pick(rng, 250.0, near_entry, true, SCARCE_TRIES)
	fields.append({position = home, pieces = HOME_FIELD_PIECES, radius = home_radius})
	var rest := SCRAP_PIECES - HOME_FIELD_PIECES
	var others := FIELD_COUNT - 1
	for i in others:
		var pieces := rest / others + (1 if i < rest % others else 0)
		var radius := _field_radius(pieces)
		# The first of the others is the safe field, behind the wall.
		var behind := i == 0
		var rule := func(p: Vector2) -> bool:
			for f: Dictionary in fields:
				if p.distance_to(f.position) < FIELD_SPACING:
					return false
			for q: Vector2 in pits:
				if p.distance_to(q) < 300.0:
					return false
			if behind and not _on_base(p):
				return false
			return p.distance_to(entry) >= MIN_FIELD_DISTANCE and p.distance_to(exit) >= CLEAR_RADIUS \
				and _far_from_maws(p) and _off_walls(p, radius + KEY_CLEAR_RADIUS)
		var point := _pick(rng, 250.0, rule)
		fields.append({position = point, pieces = pieces, radius = radius})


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
			return p.distance_to(entry) >= MIN_EXPAND_DISTANCE and p.distance_to(exit) >= CLEAR_RADIUS \
				and _on_front(p) and _off_walls(p, KEY_CLEAR_RADIUS + WALL_CLEAR)
		var hard := func(p: Vector2) -> bool:
			return p.distance_to(exit) >= CLEAR_RADIUS and _on_front(p) \
				and _off_walls(p, KEY_CLEAR_RADIUS + WALL_CLEAR)
		expands.append(_pick_relaxed(rng, 250.0, rule, hard))


func _place_features(rng: RandomNumberGenerator) -> void:
	for i in FEATURE_COUNT:
		var spec := {form = HeightFeature.Form.HILL, position = Vector2.ZERO, radius = 0.0, height = 0.0, to = Vector2.ZERO, wall = false}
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
			if _throat_feature_distance(placed) < THROAT_CLEARANCE:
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


## The throat of each gap: the segment of corridor that crosses it along the
## axis, GAP_THROAT px each way from the gap's centre.
func _throat_segments() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for gap in gaps:
		result.append(PackedVector2Array([gap - axis * GAP_THROAT, gap + axis * GAP_THROAT]))
	return result


## The gap whose centre is nearest `point` (gaps must not be empty).
func _nearest_gap(point: Vector2) -> Vector2:
	var best: Vector2 = gaps[0]
	for gap in gaps:
		if gap.distance_to(point) < best.distance_to(point):
			best = gap
	return best


## Distance (px) from `point` to the nearest gap throat (INF without gaps).
func _throat_distance(point: Vector2) -> float:
	var best := INF
	for segment in _throat_segments():
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		best = minf(best, point.distance_to(closest))
	return best


## How far (px) landform `spec`'s footprint is from the nearest gap throat,
## measured from the throat point nearest the landform's centre (INF without
## gaps).
func _throat_feature_distance(spec: Dictionary) -> float:
	var best := INF
	for segment in _throat_segments():
		var closest := Geometry2D.get_closest_point_to_segment(spec.position, segment[0], segment[1])
		best = minf(best, feature_distance(spec, closest))
	return best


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
			if _throat_distance(p) < radius * 1.15 + THROAT_CLEARANCE:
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


## Drops the non-wall landform nearest a blocked point until no checked point
## is blocked (wall pieces only once no other landform is left); after
## MAX_REPAIRS the sector is made flat.
func _repair() -> void:
	for attempt in MAX_REPAIRS + 1:
		var bad := blocked_points(heightfield())
		if bad.is_empty():
			return
		if attempt == MAX_REPAIRS or features.is_empty():
			break
		features.remove_at(_nearest_feature(bad[0]))
	features.clear()


## Index of the landform to drop for `point`: the nearest non-wall landform,
## else the nearest wall piece.
func _nearest_feature(point: Vector2) -> int:
	var best := -1
	for i in features.size():
		if best < 0:
			best = i
			continue
		var spec: Dictionary = features[i]
		var other: Dictionary = features[best]
		if spec.wall != other.wall:
			if not spec.wall:
				best = i
		elif feature_distance(spec, point) < feature_distance(other, point):
			best = i
	return best
