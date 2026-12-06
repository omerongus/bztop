@tool
class_name Formation
## Spreads a group's destinations so units don't all fight for one spot.


## `count` positions on a square grid centred on `center`, `spacing` px apart.
static func grid(center: Vector2, count: int, spacing: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if count <= 0:
		return result
	var cols := ceili(sqrt(count))
	var rows := ceili(float(count) / cols)
	var origin := center - Vector2(cols - 1, rows - 1) * spacing * 0.5
	for i in count:
		result.append(origin + Vector2(i % cols, i / cols) * spacing)
	return result


## `count` slots around a leader standing at `center` (the slot closest to
## the leader is left free for the leader itself).
static func escort(center: Vector2, count: int, spacing: float) -> Array[Vector2]:
	var slots := grid(center, count + 1, spacing)
	var closest := 0
	for i in slots.size():
		if slots[i].distance_squared_to(center) < slots[closest].distance_squared_to(center):
			closest = i
	slots.remove_at(closest)
	return slots
