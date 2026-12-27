class_name Heightfield
extends RefCounted
## The altitude of a map: a grid of heights (px) built from its HeightFeatures,
## sampled smoothly anywhere. Shapes are bent and roughened with noise so
## nothing looks drawn with a compass, in a point-symmetric way: features
## mirrored through the origin give a mirrored field, as fair maps need.
## A map without features is flat. Ground steeper than CLIFF_SLOPE can't be
## driven on (see `blocked`), and rises hide what is behind them (line_clear()).

## Grid spacing (px).
const CELL := 24.0
## How far (px) outlines are bent.
const WARP := 55.0
## Height (px) of the small rolling bumps.
const ROUGHNESS := 9.0

## Rise per px where a slope starts to be a hard climb.
const CLIMB_SLOPE := 0.45
## Rise per px above which ground is a cliff, too steep to drive.
const CLIFF_SLOPE := 1.2
## Height (px) above the ground of eyes, guns and what they aim at.
const EYE := 22.0
## Cliff patches with fewer grid points than this are ignored as bumps.
const MIN_CLIFF_POINTS := 6

## Ground rectangle of the map.
var area := Rect2()
## Position of the first grid point: a multiple of CELL, so that the grid mirrors
## through the origin like the map does.
var origin := Vector2.ZERO
## Grid points across and down.
var size := Vector2i.ZERO
## Heights, row by row (empty when flat).
var data := PackedFloat32Array()
## 1 where a grid point can't be driven on: cliffs, and the pockets they close
## off (so what looks reachable is reachable). Empty when flat.
var blocked := PackedByteArray()
## cliff_polygons() once worked out.
var _polygons: Array[PackedVector2Array] = []
## Noise of the last build (see _prepare_noise()): the grid and seed it is for,
## each grid point moved by the bend noise, and its bump (px).
static var _noise_key := []
static var _bent := PackedVector2Array()
static var _bumps := PackedFloat32Array()


## The field over `p_area` shaped by `features` (HeightFeature nodes).
static func build(p_area: Rect2, features: Array, noise_seed := 7) -> Heightfield:
	var field := Heightfield.new()
	field.area = p_area
	field.origin = (p_area.position / CELL).floor() * CELL
	var last := (p_area.end / CELL).ceil() * CELL
	field.size = Vector2i(((last - field.origin) / CELL).round()) + Vector2i.ONE
	if features.is_empty():
		return field
	_prepare_noise(field, noise_seed)
	var shapes := []  # [feature, its position, its bounds on the ground]
	for feature: HeightFeature in features:
		var at := feature.global_position if feature.is_inside_tree() else feature.position
		var bounds := feature.local_bounds()
		bounds.position += at
		shapes.append([feature, at, bounds])
	field.data.resize(field.size.x * field.size.y)
	for y in field.size.y:
		for x in field.size.x:
			var i := y * field.size.x + x
			var q := _bent[i]
			var raised := 0.0
			var sunk := 0.0
			for shape: Array in shapes:
				if (shape[2] as Rect2).has_point(q):
					var h := (shape[0] as HeightFeature).height_at_local(q - (shape[1] as Vector2))
					if (shape[0] as HeightFeature).form == HeightFeature.Form.CRATER:
						sunk += h
					else:
						raised = maxf(raised, h)  # overlapping hills merge, not stack
			field.data[i] = raised + sunk + _bumps[i]
	field._find_cliffs()
	return field


## Works out _bent and _bumps for the grid of `field`, unless they are already
## those: a generated sector builds its field several times with one seed.
static func _prepare_noise(field: Heightfield, noise_seed: int) -> void:
	var key := [field.origin, field.size, noise_seed]
	if key == _noise_key:
		return
	_noise_key = key
	var bend := FastNoiseLite.new()
	bend.seed = noise_seed
	bend.frequency = 1.0 / 260.0
	var rough := FastNoiseLite.new()
	rough.seed = noise_seed + 1
	rough.frequency = 1.0 / 190.0
	var offset := Vector2(311.0, 173.0)  # a second, unrelated read of the bend noise
	_bent.resize(field.size.x * field.size.y)
	_bumps.resize(_bent.size())
	for y in field.size.y:
		for x in field.size.x:
			var i := y * field.size.x + x
			var p := field.origin + Vector2(x, y) * CELL
			_bent[i] = p + Vector2(bend.get_noise_2dv(p) - bend.get_noise_2dv(-p),
				bend.get_noise_2dv(p + offset) - bend.get_noise_2dv(-p + offset)) * WARP
			_bumps[i] = (rough.get_noise_2dv(p) + rough.get_noise_2dv(-p)) * ROUGHNESS


## Fills `blocked`: steep points, minus specks, plus every open pocket but the
## largest open area.
func _find_cliffs() -> void:
	blocked.resize(data.size())
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var slope: Vector2
			if x > 0 and y > 0 and x < size.x - 1 and y < size.y - 1:
				slope = Vector2(data[i + 1] - data[i - 1], data[i + size.x] - data[i - size.x]) / (CELL * 2.0)
			else:
				slope = gradient_at(origin + Vector2(x, y) * CELL)
			blocked[i] = int(slope.length() > CLIFF_SLOPE)
	for patch: PackedInt32Array in _regions(1):
		if patch.size() < MIN_CLIFF_POINTS:
			for i in patch:
				blocked[i] = 0
	var open := _regions(0)
	var largest := 0
	for k in open.size():
		if open[k].size() > open[largest].size():
			largest = k
	for k in open.size():
		if k != largest:
			for i: int in open[k]:
				blocked[i] = 1


## Connected groups (4-neighbours) of the grid points whose `blocked` is `value`.
func _regions(value: int) -> Array:
	var seen := PackedByteArray()
	seen.resize(blocked.size())
	var regions := []
	for start in blocked.size():
		if seen[start] == 1 or blocked[start] != value:
			continue
		var members := PackedInt32Array([start])
		seen[start] = 1
		var next := 0
		while next < members.size():
			var i := members[next]
			next += 1
			var x := i % size.x
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < size.x - 1 else -1, i - size.x, i + size.x]:
				if j >= 0 and j < blocked.size() and seen[j] == 0 and blocked[j] == value:
					seen[j] = 1
					members.append(j)
		regions.append(members)
	return regions


## Whether the ground at the point (nearest grid point) can't be driven on.
func is_blocked(point: Vector2) -> bool:
	if blocked.is_empty():
		return false
	var g := Vector2i(((point - origin) / CELL).round()).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	return blocked[g.y * size.x + g.x] == 1


## The blocked ground as convex polygons (world px), for colliders and
## navigation: marching squares, with whole squares joined into strips.
func cliff_polygons() -> Array[PackedVector2Array]:
	if blocked.is_empty() or not _polygons.is_empty():
		return _polygons
	var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for y in size.y - 1:
		var run := -1  # first column of the current strip of whole squares
		for x in size.x:
			var solid := [0, 0, 0, 0]
			var count := 0
			if x < size.x - 1:
				var i := y * size.x + x
				solid = [blocked[i], blocked[i + 1], blocked[i + size.x + 1], blocked[i + size.x]]
				count = solid[0] + solid[1] + solid[2] + solid[3]
			if count == 4:
				if run < 0:
					run = x
				continue
			if run >= 0:
				var a := origin + Vector2(run, y) * CELL
				var b := origin + Vector2(x, y + 1) * CELL
				_polygons.append(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]))
				run = -1
			if count == 0:
				continue
			var shape := PackedVector2Array()
			for k in 4:
				var here: Vector2 = corners[k]
				var after: Vector2 = corners[(k + 1) % 4]
				if solid[k] == 1:
					shape.append(origin + (Vector2(x, y) + here) * CELL)
				if solid[k] != solid[(k + 1) % 4]:
					shape.append(origin + (Vector2(x, y) + (here + after) * 0.5) * CELL)
			_polygons.append(shape)
	return _polygons


## Whether the straight line from height `from_h` over `from` to `to_h` over
## `to` stays above the ground.
func line_clear(from: Vector2, from_h: float, to: Vector2, to_h: float) -> bool:
	if data.is_empty():
		return true
	var steps := ceili(from.distance_to(to) / CELL)
	for k in range(1, steps):
		var t := float(k) / steps
		if height_at(from.lerp(to, t)) > lerpf(from_h, to_h, t):
			return false
	return true


## Whether the map has no relief at all.
func is_flat() -> bool:
	return data.is_empty()


## Height (px) at the ground point (bilinear; the edge value outside).
func height_at(point: Vector2) -> float:
	if data.is_empty():
		return 0.0
	var g := (point - origin) / CELL
	var x := clampf(g.x, 0.0, size.x - 1.001)
	var y := clampf(g.y, 0.0, size.y - 1.001)
	var i := int(y) * size.x + int(x)
	var tx := x - int(x)
	return lerpf(lerpf(data[i], data[i + 1], tx), lerpf(data[i + size.x], data[i + size.x + 1], tx), y - int(y))


## Rise per px along x and y at the point.
func gradient_at(point: Vector2) -> Vector2:
	return Vector2(height_at(point + Vector2(CELL, 0)) - height_at(point - Vector2(CELL, 0)),
		height_at(point + Vector2(0, CELL)) - height_at(point - Vector2(0, CELL))) / (CELL * 2.0)


## The heights as a one-channel half-float image (for shaders).
func image() -> Image:
	var picture := Image.create(size.x, size.y, false, Image.FORMAT_RH)
	for y in size.y:
		for x in size.x:
			var h := data[y * size.x + x] if not data.is_empty() else 0.0
			picture.set_pixel(x, y, Color(h, 0, 0))
	return picture
