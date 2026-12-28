@tool
extends McpTestSuite
## ENDLESS mode: the sector generator is deterministic and always gives a
## sound sector; wave budgets, run state and the best score.

## Long: its seeds are shared out between processes (tools/run_tests.gd).
const SPLIT_SEEDS := true
## Seeds checked for soundness (each builds a few height fields).
const SEEDS := 30


func suite_name() -> String:
	return "endless"


## Sectors and their height fields already built, by seed: several tests look
## at the same ones.
var _layouts := {}
var _fields := {}
## Share of the seeds to check: (which, of how many).
static var shard := Vector2i(0, 1)


func suite_teardown() -> void:
	_layouts.clear()
	_fields.clear()


## The seeds this process checks: all of them, or its share.
func _seeds() -> Array:
	return range(SEEDS).filter(func(s) -> bool: return s % shard.y == shard.x)


func _layout(sector_seed: int) -> SectorLayout:
	if not _layouts.has(sector_seed):
		_layouts[sector_seed] = SectorLayout.generate(sector_seed)
	return _layouts[sector_seed]


func _field(sector_seed: int) -> Heightfield:
	if not _fields.has(sector_seed):
		_fields[sector_seed] = _layout(sector_seed).heightfield()
	return _fields[sector_seed]


func _signature(layout: SectorLayout) -> String:
	return var_to_str([layout.entry, layout.exit, layout.maws, layout.pits, layout.expands,
		layout.fields, layout.features, layout.zones])


func test_same_seed_same_sector() -> void:
	assert_eq(_signature(SectorLayout.generate(42)), _signature(SectorLayout.generate(42)))
	assert_eq(_signature(SectorLayout.generate(7, 2)), _signature(SectorLayout.generate(7, 2)))


func test_different_seeds_differ() -> void:
	assert_ne(_signature(SectorLayout.generate(1)), _signature(SectorLayout.generate(2)))


func test_sectors_are_sound() -> void:
	for s in _seeds():
		var layout := _layout(1000 + s)
		var field := _field(1000 + s)
		assert_eq(layout.blocked_points(field).size(), 0, "seed %d: corridors and clear discs open" % s)
		assert_eq(layout.scrap_pieces(), SectorLayout.SCRAP_PIECES, "seed %d: scrap budget" % s)
		assert_eq(layout.pits.size(), SectorLayout.PIT_COUNT, "seed %d: pits" % s)
		assert_eq(layout.maws.size(), SectorLayout.MAW_COUNT, "seed %d: maws" % s)
		assert_eq(layout.expands.size(), SectorLayout.EXPAND_COUNT, "seed %d: expand markers" % s)
		for point: Vector2 in [layout.entry, layout.exit] + layout.maws + layout.pits + layout.expands:
			assert_true(layout.area.has_point(point), "seed %d: %s inside" % [s, point])
		for pit: Vector2 in layout.pits:
			assert_true(pit.distance_to(layout.entry) >= SectorLayout.MIN_PIT_DISTANCE, "seed %d: pit far from entry" % s)
		for i in layout.maws.size():
			var maw: Vector2 = layout.maws[i]
			var least := SectorLayout.MIN_FLANK_DISTANCE if i == 2 else SectorLayout.MIN_MAW_DISTANCE
			assert_true(maw.distance_to(layout.entry) >= least, "seed %d: maw %d far enough from entry" % [s, i])
			for f: Dictionary in layout.fields:
				assert_true(maw.distance_to(f.position) >= SectorLayout.MIN_FIELD_MAW_DISTANCE, "seed %d: field away from maws" % s)


func test_entry_is_flat_enough_to_deploy() -> void:
	for s in _seeds():
		var layout := _layout(2000 + s)
		var field := _field(2000 + s)
		var lowest := INF
		var highest := -INF
		for x in 3:
			for y in 3:
				var h := field.height_at(layout.entry + Vector2(x - 1, y - 1) * 60.0)
				lowest = minf(lowest, h)
				highest = maxf(highest, h)
		assert_true(highest - lowest <= Placement.MAX_UNEVEN, "seed %d: Foundry footprint flat (%.1f px)" % [s, highest - lowest])


func test_lakes_and_soft_ground_stay_off_the_entry_and_corridors() -> void:
	for s in _seeds():
		var layout := _layout(3000 + s)
		for zone: Dictionary in layout.zones:
			var local: Vector2 = layout.entry - zone.position
			assert_false(Geometry2D.is_point_in_polygon(local, zone.polygon), "seed %d: %s not on the entry" % [s, zone.type])
			if zone.type == "lake":
				for segment in layout.corridors():
					for i in 21:
						var p: Vector2 = segment[0].lerp(segment[1], i / 20.0)
						assert_false(Geometry2D.is_point_in_polygon(p - zone.position, zone.polygon), "seed %d: lake off corridor" % s)


func test_maws_make_a_front() -> void:
	for s in _seeds():
		var layout := _layout(4000 + s)
		var front := layout.maws.slice(0, 2)
		for maw: Vector2 in front:
			assert_true(maw.distance_to(layout.exit) >= SectorLayout.MIN_MAW_EXIT_DISTANCE, "seed %d: maw off the exit" % s)
		# Inward normal of the entry's edge: the front Maws are on the far edge.
		var inward := Vector2(0, -signf(layout.entry.y))
		if is_equal_approx(absf(layout.entry.x), SectorLayout.HALF_SIZE.x - SectorLayout.EDGE_INSET):
			inward = Vector2(-signf(layout.entry.x), 0)
		for maw: Vector2 in front:
			assert_gt((maw - layout.entry).dot(inward), 1500.0, "seed %d: front maw across from the entry" % s)
		for i in layout.maws.size():
			for j in range(i + 1, layout.maws.size()):
				assert_true(layout.maws[i].distance_to(layout.maws[j]) >= SectorLayout.MAW_SPACING, "seed %d: maws apart" % s)


## The wall: one or two gaps, and at least three ridge pieces.
func test_wall_has_one_or_two_gaps() -> void:
	for s in _seeds():
		var layout := _layout(1000 + s)
		var walls := 0
		for spec: Dictionary in layout.features:
			if spec.wall:
				walls += 1
		assert_true(layout.gaps.size() >= 1 and layout.gaps.size() <= 2, "seed %d: one or two gaps (%d)" % [s, layout.gaps.size()])
		assert_true(walls >= 3, "seed %d: at least 3 wall pieces (%d)" % [s, walls])


## Across the wall, away from the gaps, the ground is blocked: the only way
## through is a gap.
func test_wall_blocks_outside_the_gaps() -> void:
	for s in _seeds():
		var layout := _layout(1000 + s)
		var field := _field(1000 + s)
		var axis := layout.axis
		var v := axis.orthogonal()
		var span := SectorLayout.HALF_SIZE.y if absf(axis.x) > 0.5 else SectorLayout.HALF_SIZE.x
		var reach := SectorLayout.GAP_WIDTH.y * 0.5 + 220.0
		var checked := 0
		var blocked := 0
		var lateral := -span + 150.0
		while lateral <= span - 150.0:
			var near_gap := false
			for gap: Vector2 in layout.gaps:
				if absf(gap.dot(v) - lateral) < reach:
					near_gap = true
			if not near_gap:
				checked += 1
				var line_blocked := false
				for i in range(-12, 13):
					var depth: float = layout.wall_depth + i * 12.0
					var p := layout.entry + axis * depth + v * (lateral - layout.entry.dot(v))
					if field.is_blocked(p):
						line_blocked = true
				if line_blocked:
					blocked += 1
			lateral += 24.0
		assert_true(blocked >= 0.95 * checked, "seed %d: %d of %d lines across the wall blocked" % [s, blocked, checked])


## Each gap is open along its throat and about GAP_WIDTH wide.
func test_gaps_are_open() -> void:
	for s in _seeds():
		var layout := _layout(1000 + s)
		var field := _field(1000 + s)
		var axis := layout.axis
		var v := axis.orthogonal()
		for gap: Vector2 in layout.gaps:
			var d := -SectorLayout.GAP_THROAT
			while d <= SectorLayout.GAP_THROAT:
				assert_false(field.is_blocked(gap + axis * d), "seed %d: throat blocked at %.0f px" % [s, d])
				d += 24.0
			var width := 0.0
			for side_sign: float in [-1.0, 1.0]:
				var reach := 0.0
				while reach < 1000.0 and not field.is_blocked(gap + v * side_sign * (reach + 8.0)):
					reach += 8.0
				width += reach
			assert_true(width >= 150.0 and width <= 460.0, "seed %d: gap %.0f px wide" % [s, width])


## Pits and Expand markers lie beyond the wall; the flank Maw, the home field
## and at least two fields lie behind it.
func test_sides() -> void:
	for s in _seeds():
		var layout := _layout(1000 + s)
		var axis := layout.axis
		var front_line := layout.wall_depth + SectorLayout.FRONT_MARGIN
		var base_line := layout.wall_depth - SectorLayout.WALL_BASE_MARGIN
		for point: Vector2 in layout.pits + layout.expands:
			var depth: float = (point - layout.entry).dot(axis)
			assert_true(depth >= front_line, "seed %d: pit or expand %s not beyond the wall" % [s, point])
		var flank_depth := (layout.maws[2] - layout.entry).dot(axis)
		assert_true(flank_depth <= base_line, "seed %d: flank maw not behind the wall" % s)
		var home_depth: float = (layout.fields[0].position - layout.entry).dot(axis)
		assert_true(home_depth <= base_line, "seed %d: home field not behind the wall" % s)
		var base_fields := 0
		for f: Dictionary in layout.fields:
			if (f.position - layout.entry).dot(axis) <= base_line:
				base_fields += 1
		assert_true(base_fields >= 2, "seed %d: %d fields behind the wall (need 2)" % [s, base_fields])
