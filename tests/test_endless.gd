@tool
extends McpTestSuite
## ENDLESS mode: the sector generator is deterministic and always gives a
## sound sector; wave budgets, run state and the best score.

## Seeds checked for soundness (each builds a few height fields).
const SEEDS := 30


func suite_name() -> String:
	return "endless"


func _signature(layout: SectorLayout) -> String:
	return var_to_str([layout.entry, layout.exit, layout.maws, layout.pits, layout.expands,
		layout.fields, layout.features, layout.zones])


func test_same_seed_same_sector() -> void:
	assert_eq(_signature(SectorLayout.generate(42)), _signature(SectorLayout.generate(42)))
	assert_eq(_signature(SectorLayout.generate(7, 2)), _signature(SectorLayout.generate(7, 2)))


func test_different_seeds_differ() -> void:
	assert_ne(_signature(SectorLayout.generate(1)), _signature(SectorLayout.generate(2)))


func test_sectors_are_sound() -> void:
	for s in SEEDS:
		var layout := SectorLayout.generate(1000 + s)
		var field := layout.heightfield()
		assert_eq(layout.blocked_points(field).size(), 0, "seed %d: corridors and clear discs open" % s)
		assert_eq(layout.scrap_pieces(), SectorLayout.SCRAP_PIECES, "seed %d: scrap budget" % s)
		assert_eq(layout.pits.size(), SectorLayout.PIT_COUNT, "seed %d: pits" % s)
		assert_eq(layout.maws.size(), SectorLayout.MAW_COUNT, "seed %d: maws" % s)
		assert_eq(layout.expands.size(), SectorLayout.EXPAND_COUNT, "seed %d: expand markers" % s)
		for point: Vector2 in [layout.entry, layout.exit] + layout.maws + layout.pits + layout.expands:
			assert_true(layout.area.has_point(point), "seed %d: %s inside" % [s, point])
		for pit: Vector2 in layout.pits:
			assert_true(pit.distance_to(layout.entry) >= SectorLayout.MIN_PIT_DISTANCE, "seed %d: pit far from entry" % s)
		for maw: Vector2 in layout.maws:
			assert_true(maw.distance_to(layout.entry) >= SectorLayout.MIN_MAW_DISTANCE, "seed %d: maw far from entry" % s)
			for f: Dictionary in layout.fields:
				assert_true(maw.distance_to(f.position) >= SectorLayout.MIN_FIELD_MAW_DISTANCE, "seed %d: field away from maws" % s)


func test_entry_is_flat_enough_to_deploy() -> void:
	for s in SEEDS:
		var layout := SectorLayout.generate(2000 + s)
		var field := layout.heightfield()
		var lowest := INF
		var highest := -INF
		for x in 3:
			for y in 3:
				var h := field.height_at(layout.entry + Vector2(x - 1, y - 1) * 60.0)
				lowest = minf(lowest, h)
				highest = maxf(highest, h)
		assert_true(highest - lowest <= Placement.MAX_UNEVEN, "seed %d: Foundry footprint flat (%.1f px)" % [s, highest - lowest])


func test_lakes_and_soft_ground_stay_off_the_entry_and_corridors() -> void:
	for s in SEEDS:
		var layout := SectorLayout.generate(3000 + s)
		for zone: Dictionary in layout.zones:
			var local: Vector2 = layout.entry - zone.position
			assert_false(Geometry2D.is_point_in_polygon(local, zone.polygon), "seed %d: %s not on the entry" % [s, zone.type])
			if zone.type == "lake":
				for segment in layout.corridors():
					for i in 21:
						var p: Vector2 = segment[0].lerp(segment[1], i / 20.0)
						assert_false(Geometry2D.is_point_in_polygon(p - zone.position, zone.polygon), "seed %d: lake off corridor" % s)


func test_maws_make_a_front() -> void:
	for s in SEEDS:
		var layout := SectorLayout.generate(4000 + s)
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
