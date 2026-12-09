@tool
class_name FogGrid
extends RefCounted
## What one team can see, on a grid over the ground plane (pure data, no
## nodes, unit-tested). Each cell is VISIBLE now, EXPLORED (seen before) or
## unseen. Sight is cast as rays from each source and stops at blocker cells
## (rocks, mountains); with `ground` heights, rises also hide what is behind.

## Cell states, as stored in `cells`.
enum State { UNSEEN, EXPLORED, VISIBLE }

## Ground point of the grid's top-left corner.
var origin := Vector2.ZERO
## Cell size in px.
var cell_size := 50.0
## Grid size in cells.
var width := 0
var height := 0
## State per cell (State), row-major.
var cells := PackedByteArray()
## 1 where a cell blocks sight, row-major.
var blockers := PackedByteArray()
## Altitude (px) per cell, row-major; empty on flat maps.
var ground := PackedFloat32Array()


func _init(area: Rect2, p_cell_size: float) -> void:
	origin = area.position
	cell_size = p_cell_size
	width = ceili(area.size.x / cell_size)
	height = ceili(area.size.y / cell_size)
	cells.resize(width * height)
	blockers.resize(width * height)


## Cell coordinates of a ground point (may be outside the grid).
func cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - origin.x) / cell_size), floori((point.y - origin.y) / cell_size))


## Ground point at the centre of `cell`.
func center_of(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


func in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## State (a State value) of the cell containing `point`.
func state_at(point: Vector2) -> int:
	var cell := cell_of(point)
	return cells[cell.y * width + cell.x] if in_grid(cell) else State.UNSEEN


func is_visible(point: Vector2) -> bool:
	return state_at(point) == State.VISIBLE


func is_explored(point: Vector2) -> bool:
	return state_at(point) != State.UNSEEN


## Marks the cell containing `point` as blocking sight.
func set_blocker(point: Vector2) -> void:
	var cell := cell_of(point)
	if in_grid(cell):
		blockers[cell.y * width + cell.x] = 1


## Starts a new sight pass: what was visible becomes explored.
func begin_pass() -> void:
	for i in cells.size():
		if cells[i] == State.VISIBLE:
			cells[i] = State.EXPLORED


## Reveals the cells within `radius` px of `from`, casting rays that stop at
## (and include) the first blocker cell, so the near face of a rock shows.
func reveal(from: Vector2, radius: float) -> void:
	var start := cell_of(from)
	if not in_grid(start):
		return
	_mark(start)
	var reach := radius / cell_size
	# One ray per perimeter cell of the sight circle covers every cell inside.
	var rays := maxi(16, ceili(TAU * reach * 1.25))
	for r in rays:
		var dir := Vector2.from_angle(TAU * r / rays)
		var step := 1.0
		var eye := ground[start.y * width + start.x] + Heightfield.EYE if not ground.is_empty() else 0.0
		var horizon := -INF  # steepest rise seen so far along this ray
		while step <= reach:
			var cell := start + Vector2i((dir * step).round())
			if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
				break
			var i := cell.y * width + cell.x
			if ground.is_empty():
				cells[i] = State.VISIBLE
			else:  # seen if something standing there would show over the horizon
				var distance := Vector2(cell - start).length() * cell_size
				if (ground[i] + Heightfield.EYE - eye) / distance >= horizon:
					cells[i] = State.VISIBLE
				horizon = maxf(horizon, (ground[i] - eye) / distance)
			if blockers[i] == 1:
				break
			step += 1.0


func _mark(cell: Vector2i) -> void:
	cells[cell.y * width + cell.x] = State.VISIBLE
