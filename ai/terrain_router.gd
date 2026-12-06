@tool
class_name TerrainRouter
extends RefCounted
## Fastest-route finder: an A* grid over the map where each cell costs the
## time to cross it (1 / terrain speed multiplier), so routes go around
## swamp and rubble when that is quicker. Used by RUSH moves (MoveMode); the
## navigation mesh still gives the shortest route for everything else.
## Pure data: NavRegion fills it from the baked mesh and the terrain zones.

## Cell size in px.
var cell_size := 40.0
## World rectangle covered by the grid.
var bounds := Rect2()

var _grid := AStarGrid2D.new()


## Builds an empty (all walkable, cost 1) grid over `p_bounds`.
func setup(p_bounds: Rect2, p_cell_size := 40.0) -> void:
	bounds = p_bounds
	cell_size = p_cell_size
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i(ceili(bounds.size.x / cell_size), ceili(bounds.size.y / cell_size)))
	_grid.cell_size = Vector2.ONE * cell_size
	_grid.offset = bounds.position + Vector2.ONE * cell_size * 0.5  # ids map to cell centres
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


func size() -> Vector2i:
	return _grid.region.size


func cell_of(point: Vector2) -> Vector2i:
	return Vector2i(((point - bounds.position) / cell_size).floor())


func center_of(cell: Vector2i) -> Vector2:
	return bounds.position + (Vector2(cell) + Vector2.ONE * 0.5) * cell_size


func set_walkable(cell: Vector2i, walkable: bool) -> void:
	if _grid.is_in_boundsv(cell):
		_grid.set_point_solid(cell, not walkable)


func is_walkable(cell: Vector2i) -> bool:
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## Cost of crossing the cell (1 = open ground, 2 = half speed).
func set_cost(cell: Vector2i, cost: float) -> void:
	if _grid.is_in_boundsv(cell):
		_grid.set_point_weight_scale(cell, cost)


func cost(cell: Vector2i) -> float:
	return _grid.get_point_weight_scale(cell) if _grid.is_in_boundsv(cell) else INF


## Fastest route from `from` to `to` as world points (the last one is `to`),
## with redundant corners removed. Empty when there is no route.
func find(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := _nearest_walkable(cell_of(from))
	var goal := _nearest_walkable(cell_of(to))
	if start == Vector2i(-1, -1) or goal == Vector2i(-1, -1):
		return PackedVector2Array()
	var ids := _grid.get_id_path(start, goal)
	if ids.is_empty():
		return PackedVector2Array()
	var points := PackedVector2Array([from])
	for i in range(1, ids.size()):
		points.append(center_of(ids[i]))
	if goal == cell_of(to):
		points.append(to)  # the exact goal (else the closest reachable cell centre)
	return _smooth(points)


## Removes corners where a straight line is just as good: it stays on
## walkable cells no costlier than the costlier of its two ends.
func _smooth(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() <= 2:
		return points
	var result := PackedVector2Array([points[0]])
	var i := 0
	while i < points.size() - 1:
		var j := points.size() - 1
		while j > i + 1 and not _straight_ok(points[i], points[j]):
			j -= 1
		result.append(points[j])
		i = j
	return result


func _straight_ok(a: Vector2, b: Vector2) -> bool:
	var limit := maxf(cost(cell_of(a)), cost(cell_of(b)))
	var steps := ceili(a.distance_to(b) / (cell_size * 0.25))
	for s in range(1, steps):
		var cell := cell_of(a.lerp(b, float(s) / steps))
		if not is_walkable(cell) or cost(cell) > limit + 0.001:
			return false
	return true


## `cell` if walkable, else the closest walkable cell within 3 rings, else (-1, -1).
func _nearest_walkable(cell: Vector2i) -> Vector2i:
	cell = cell.clamp(Vector2i.ZERO, size() - Vector2i.ONE)
	if is_walkable(cell):
		return cell
	for ring in range(1, 4):
		var best := Vector2i(-1, -1)
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var c := cell + Vector2i(x, y)
				if is_walkable(c) and (best == Vector2i(-1, -1) or Vector2(c - cell).length() < Vector2(best - cell).length()):
					best = c
		if best != Vector2i(-1, -1):
			return best
	return Vector2i(-1, -1)
