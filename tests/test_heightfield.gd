@tool
extends McpTestSuite
## The height field: flat without features, shaped and point-symmetric with them.


func suite_name() -> String:
	return "heightfield"


func _feature(form: int, at: Vector2, radius: float, height: float) -> HeightFeature:
	var feature := HeightFeature.new()
	feature.form = form
	feature.position = at
	feature.radius = radius
	feature.height = height
	return feature


func test_flat_without_features() -> void:
	var field := Heightfield.build(Rect2(-500, -500, 1000, 1000), [])
	assert_true(field.is_flat())
	assert_eq(field.height_at(Vector2(120, -40)), 0.0)


func test_hill_rises_and_crater_sinks() -> void:
	var hill := _feature(HeightFeature.Form.HILL, Vector2(-400, 0), 250, 120)
	var crater := _feature(HeightFeature.Form.CRATER, Vector2(400, 0), 200, 60)
	var field := Heightfield.build(Rect2(-900, -500, 1800, 1000), [hill, crater])
	assert_gt(field.height_at(Vector2(-400, 0)), 60.0, "hill top")
	assert_true(field.height_at(Vector2(400, 0)) < -20.0, "crater floor")
	assert_true(absf(field.height_at(Vector2(0, 400))) < 25.0, "far from both")
	hill.free()
	crater.free()


func test_mirrored_features_give_a_mirrored_field() -> void:
	var a := _feature(HeightFeature.Form.HILL, Vector2(-300, 120), 260, 100)
	var b := _feature(HeightFeature.Form.HILL, Vector2(300, -120), 260, 100)
	# The second area is The Crossing's, which is not a whole number of cells.
	for area: Rect2 in [Rect2(-720, -480, 1440, 960), Rect2(-2000, -1200, 4000, 2400)]:
		var field := Heightfield.build(area, [a, b])
		for point: Vector2 in [Vector2(-300, 120), Vector2(-150, 40), Vector2(-510, -200), Vector2(35, 77)]:
			assert_true(absf(field.height_at(point) - field.height_at(-point)) < 0.5, "mirrors at %s" % point)
	a.free()
	b.free()


func test_steep_ground_is_blocked_and_gentle_ground_is_not() -> void:
	var peak := _feature(HeightFeature.Form.HILL, Vector2(-300, 0), 170, 170.0 * Heightfield.CLIFF_SLOPE)
	var rise := _feature(HeightFeature.Form.HILL, Vector2(300, 0), 340, 55)
	var field := Heightfield.build(Rect2(-800, -500, 1600, 1000), [peak, rise])
	assert_true(field.is_blocked(Vector2(-300, 0)), "the walled-in top of a peak is closed off too")
	assert_false(field.is_blocked(Vector2(300, 0)), "a gentle hill is drivable")
	assert_false(field.cliff_polygons().is_empty())
	var eye := Heightfield.EYE
	assert_false(field.line_clear(Vector2(-600, 0), eye, Vector2(0, 0), eye), "the peak hides what is behind it")
	assert_true(field.line_clear(Vector2(-600, 400), eye, Vector2(0, 400), eye), "beside it the line is clear")
	assert_gt(Terrain.slope_speed(field, Vector2(200, 0), Vector2.LEFT), Terrain.slope_speed(field, Vector2(200, 0), Vector2.RIGHT), "down is faster than up")
	peak.free()
	rise.free()


func test_fog_hides_behind_a_rise() -> void:
	var grid := FogGrid.new(Rect2(0, 0, 500, 50), 50.0)
	grid.ground = PackedFloat32Array([0, 0, 0, 120, 0, 0, 0, 0, 0, 0])
	grid.reveal(Vector2(25, 25), 500.0)
	grid.commit()
	assert_true(grid.is_visible(Vector2(175, 25)), "the rise itself")
	assert_false(grid.is_visible(Vector2(275, 25)), "behind it")


func test_a_steep_slope_is_climbable_but_slow() -> void:
	# A smooth hill is steepest halfway out: 1.5 * height / radius.
	var middle := (Heightfield.CLIMB_SLOPE + Heightfield.CLIFF_SLOPE) * 0.5
	var hill := _feature(HeightFeature.Form.HILL, Vector2.ZERO, 300, middle * 300.0 / 1.5)
	var field := Heightfield.build(Rect2(-600, -600, 1200, 1200), [hill])
	assert_false(field.blocked.has(1), "no wall")
	assert_true(Terrain.grade_speed(middle) < 0.65, "climbing is slow")
	assert_true(Terrain.grade_speed(Heightfield.CLIFF_SLOPE) <= Terrain.CLIMB_MIN, "slowest at the limit")
	assert_gt(Terrain.grade_speed(-middle), 1.0, "going down is quicker")
	hill.free()


## The map's relief, built from its scene without running it.
func _field_of(map: Node) -> Heightfield:
	var features := map.get_node("Heights").get_children()
	return Heightfield.build(map.get_node("Ground").area, features)


## Whether a vehicle fits at grid point `i`: it and its neighbours are open ground.
func _room(field: Heightfield, shut: Dictionary, i: int) -> bool:
	for j: int in [i, i - 1, i + 1, i - field.size.x, i + field.size.x]:
		if j < 0 or j >= field.blocked.size() or field.blocked[j] == 1 or shut.has(j):
			return false
	return true


func _index(field: Heightfield, point: Vector2) -> int:
	var g := Vector2i(((point - field.origin) / Heightfield.CELL).round())
	return g.y * field.size.x + g.x


func test_map_walls_are_solid_and_climbs_are_open() -> void:
	var walls := {"res://world/map_01.tscn": ["RidgeNorth", "RidgeSouth", "Massif", "BarNorth", "BarSouth"],
		"res://world/map_02.tscn": ["RidgeBaseN", "RidgeBaseS", "SpurW", "PassBarN", "PeakFlank", "RidgeCentre"]}
	var climbs := {"res://world/map_01.tscn": ["RidgeMid", "Boulder"],
		"res://world/map_02.tscn": ["PeakMidN", "RidgeMidS", "RocksForwardN"]}
	for path: String in walls:
		var map := (load(path) as PackedScene).instantiate()
		var field := _field_of(map)
		for wanted: Array in [[walls[path], true], [climbs[path], false]]:
			for name: String in wanted[0]:
				var feature := map.get_node("Heights/" + name) as HeightFeature
				# Drive across it at several places: a wall stops every crossing,
				# a climb none.
				var along := feature.to.normalized() if feature.to != Vector2.ZERO else Vector2.DOWN
				for t: float in ([0.2, 0.35, 0.5, 0.65, 0.8] if feature.to != Vector2.ZERO else [0.5]):
					var middle := feature.position + feature.to * t
					var stopped := false
					for step in range(-20, 21):
						var point := middle + along.orthogonal() * feature.radius * step / 20.0
						stopped = stopped or field.is_blocked(point)
					assert_eq(stopped, wanted[1], "%s %s across %s" % [path, name, middle])
					if wanted[1]:  # and no drivable hollow along its crest
						assert_true(field.is_blocked(middle), "%s %s hollow at %s" % [path, name, middle])
		map.free()


func test_playable_maps_keep_everything_reachable() -> void:
	for path: String in ["res://world/map_01.tscn", "res://world/map_02.tscn"]:
		var map := (load(path) as PackedScene).instantiate()
		var field := _field_of(map)
		var shut := {}  # lakes
		for zone: Node in map.find_children("*", "", true, false):
			if zone is TerrainZone and zone.type.blocks_movement():
				for y in field.size.y:
					for x in field.size.x:
						if zone.contains(field.origin + Vector2(x, y) * Heightfield.CELL):
							shut[y * field.size.x + x] = true
		var start := _index(field, map.get_node("Spawns/PlayerSpawn").position)
		var reached := {start: true}
		var queue := [start]
		while not queue.is_empty():
			var i: int = queue.pop_back()
			for j: int in [i - 1, i + 1, i - field.size.x, i + field.size.x]:
				if not reached.has(j) and _room(field, shut, j):
					reached[j] = true
					queue.append(j)
		var spots: Array[Vector2] = []
		for node: Node in map.get_node("Spawns").get_children() + map.get_node("Nav/Bases").get_children():
			spots.append(node.position)
		for node: Node in map.get_node("Scrap").get_children():
			var reach: float = node.radius
			for offset: Vector2 in [Vector2.ZERO, Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
				spots.append(node.position + offset * 0.9)
		for spot in spots:
			assert_true(reached.has(_index(field, spot)), "%s: %s is reachable" % [path, spot])
		for node: Node in map.get_node("Nav/Bases").get_children():
			var heights: Array[float] = []
			for x in 3:
				for y in 3:
					heights.append(field.height_at(node.position + Vector2(x - 1, y - 1) * 60.0))
			assert_true(heights.max() - heights.min() <= Placement.MAX_UNEVEN, "%s: a Foundry can deploy at %s" % [path, node.position])
		var plateaus := map.get_node("Heights").get_children().filter(func(f): return f.form == HeightFeature.Form.MESA)
		assert_false(plateaus.is_empty(), path)
		for plateau: Node in plateaus:
			assert_true(reached.has(_index(field, plateau.position)), "%s: the ramps lead up %s" % [path, plateau.name])
		map.free()
