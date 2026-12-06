@tool
class_name CargoComponent
extends Node
## Lets a unit collect scrap pickups by driving over them.
## - direct_deposit = false (default): scrap is carried, up to `capacity`, and
##   must be unloaded at a Foundry (any allied unit next to its Foundry
##   unloads automatically). Harvesters carry 30, tanks a small 15.
## - direct_deposit = true: scrap goes straight to the team's Economy, no
##   capacity limit (not used by the current units; handy for testing).

## Emitted when the carried amount changes.
signal changed(amount: int, capacity: int)

## Send collected scrap straight to the team's bank instead of carrying it.
@export var direct_deposit := false
## Most scrap this unit can carry (ignored with direct_deposit).
@export var capacity := 30

## Scrap carried right now.
var amount := 0


## Convention: a unit's cargo lives in a child named "Cargo".
static func of(node: Node) -> CargoComponent:
	return node.get_node_or_null("Cargo") as CargoComponent if node else null


func is_full() -> bool:
	return not direct_deposit and amount >= capacity


func free_space() -> int:
	return maxi(capacity - amount, 0)


func ratio() -> float:
	return float(amount) / capacity if capacity > 0 else 0.0


## Takes a whole pickup worth `value`. Returns false when it does not fit.
func try_collect(value: int, team: Team.Id) -> bool:
	if direct_deposit:
		var economy := Economy.of(get_tree() if is_inside_tree() else null)
		if economy == null:
			return false
		economy.deposit(team, value)
		return true
	if value > free_space():
		return false
	amount += value
	changed.emit(amount, capacity)
	return true


## Empties the cargo and returns how much was carried.
func unload() -> int:
	var unloaded := amount
	amount = 0
	if unloaded > 0:
		changed.emit(amount, capacity)
	return unloaded
