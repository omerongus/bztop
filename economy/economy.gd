@tool
class_name Economy
extends Node
## Per-team scrap bank for one match. Lives in the match scene (group
## "economy"), not as an autoload, so tests can create their own.

## Emitted whenever a team's scrap changes, with the new total.
signal scrap_changed(team: Team.Id, total: int)

## Group used to find the match's Economy (see Economy.of()).
const GROUP := "economy"

## Scrap every team starts the match with.
@export var starting_scrap := 0

## Team.Id -> current scrap.
var _scrap := {}
## Team.Id -> scrap deposited this match (harvested, salvaged): for the end screen.
var gathered := {}
## Team.Id -> scrap spent this match: for the end screen.
var spent := {}


func _ready() -> void:
	add_to_group(GROUP)


## The match's Economy, or null when there is none (e.g. in tests).
static func of(tree: SceneTree) -> Economy:
	return tree.get_first_node_in_group(GROUP) as Economy if tree else null


func get_scrap(team: Team.Id) -> int:
	return _scrap.get(team, starting_scrap)


func can_afford(team: Team.Id, cost: int) -> bool:
	return get_scrap(team) >= cost


## Takes `cost` scrap if the team can afford it. Returns false (and changes
## nothing) otherwise.
func spend(team: Team.Id, cost: int) -> bool:
	if cost < 0 or not can_afford(team, cost):
		return false
	_store(team, get_scrap(team) - cost)
	spent[team] = spent.get(team, 0) + cost
	return true


func deposit(team: Team.Id, amount: int) -> void:
	if amount > 0:
		_store(team, get_scrap(team) + amount)
		gathered[team] = gathered.get(team, 0) + amount


## Gives back what a cancelled order cost: not gathered, and not spent.
func refund(team: Team.Id, amount: int) -> void:
	if amount > 0:
		_store(team, get_scrap(team) + amount)
		spent[team] = maxi(spent.get(team, 0) - amount, 0)


## Sets a team's scrap to `value` (at least 0), for the bank carried over
## from the last sector (RunState.carried_scrap). Not counted as gathered.
func set_scrap(team: Team.Id, value: int) -> void:
	_store(team, maxi(value, 0))


func _store(team: Team.Id, value: int) -> void:
	_scrap[team] = value
	scrap_changed.emit(team, value)
