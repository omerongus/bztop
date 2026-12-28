class_name Squads
extends RefCounted
## Splits the player's units into squads: units that stand together, or that
## the player tied together (fix(), Ctrl+F1..F8). Each has a number, shown on
## its card, in the roll call and on the command map, and recalled with F1..F8.
## Pure: needs only positions, so it can be unit-tested.

## A unit joins a squad this close (px) to one of its units, and leaves it
## beyond STAY, so squads don't flicker while they drive.
const JOIN := 260.0
const STAY := 340.0


## One squad. (Squad is the commander AI's.)
class Band:
	extends RefCounted
	## 1, 2, 3...; the first SelectionManager.GROUP_COUNT have a function key.
	var number := 0
	var units: Array = []
	## Made by the player: stays one squad however far its units are.
	var fixed := false

	func center() -> Vector2:
		var sum := Vector2.ZERO
		for unit: Node2D in units:
			sum += unit.global_position
		return sum / maxi(units.size(), 1)

	## Average health (0..1) of its units.
	func health() -> float:
		var sum := 0.0
		for unit: Unit in units:
			sum += unit.health.ratio()
		return sum / maxi(units.size(), 1)


## The squads found last, by number.
var _squads: Array[Band] = []
## Number -> units the player tied together.
var _fixed := {}
## Instance id of a unit -> number of its squad.
var _number_of := {}


## The squads found last, without the units that are gone.
func current() -> Array[Band]:
	for squad in _squads:
		squad.units = squad.units.filter(_exists)
	_squads.assign(_squads.filter(func(s): return not s.units.is_empty()))
	return _squads


## Ties `units` together as squad `number`, out of any other fixed squad. No
## units: unties that squad.
func fix(number: int, units: Array) -> void:
	for other in _fixed:
		_fixed[other] = _fixed[other].filter(func(u): return not units.has(u))
	_fixed[number] = units.duplicate()


## Finds the squads again. `loose`: the units to group by place; `all`: every
## unit that can be selected now (fixed squads may hold buildings too).
func update(loose: Array, all: Array) -> Array[Band]:
	var found: Array[Band] = []
	var taken := {}
	var free := loose.duplicate()
	for number: int in _fixed.keys():
		_fixed[number] = _fixed[number].filter(_exists)
		if _fixed[number].is_empty():
			_fixed.erase(number)
			continue
		taken[number] = true  # also while its units can't be selected
		var squad := Band.new()
		squad.number = number
		squad.fixed = true
		squad.units = _fixed[number].filter(func(u): return all.has(u))
		free = free.filter(func(u): return not squad.units.has(u))
		if not squad.units.is_empty():
			found.append(squad)
	var near := _by_place(free)
	_number(near, taken)
	found.append_array(near)
	found.sort_custom(func(a, b): return a.number < b.number)
	_number_of.clear()
	for squad in found:
		for unit: Node2D in squad.units:
			_number_of[unit.get_instance_id()] = squad.number
	_squads = found
	return found


func _by_place(rest: Array) -> Array[Band]:
	var found: Array[Band] = []
	while not rest.is_empty():
		var squad := Band.new()
		squad.units = [rest.pop_back()]
		for unit: Node2D in squad.units:  # grows while it is walked
			var far: Array = []
			for other: Node2D in rest:
				var together: bool = _number_of.has(unit.get_instance_id()) \
					and _number_of.get(other.get_instance_id()) == _number_of[unit.get_instance_id()]
				if unit.global_position.distance_to(other.global_position) <= (STAY if together else JOIN):
					squad.units.append(other)
				else:
					far.append(other)
			rest = far
		found.append(squad)
	return found


## Each squad keeps the number most of its units had, the largest squad first,
## so numbers stay when squads join, split or lose units.
func _number(squads: Array[Band], taken: Dictionary) -> void:
	squads.sort_custom(func(a, b): return a.units.size() > b.units.size())
	for squad in squads:
		var votes := {}
		for unit: Node2D in squad.units:
			var old: int = _number_of.get(unit.get_instance_id(), 0)
			if old > 0 and not taken.has(old):
				votes[old] = votes.get(old, 0) + 1
		for number: int in votes:
			if squad.number == 0 or votes[number] > votes[squad.number]:
				squad.number = number
		taken[squad.number] = true
	var next := 1
	for squad in squads:
		if squad.number == 0:
			while taken.has(next):
				next += 1
			squad.number = next
			taken[next] = true


static func _exists(unit: Variant) -> bool:
	return is_instance_valid(unit) and not unit.is_queued_for_deletion()
