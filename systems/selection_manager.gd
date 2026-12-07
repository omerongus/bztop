@tool
class_name SelectionManager
extends Node
## The player's current selection and control groups. Pure bookkeeping: it
## does not read input (see ui/command_input.gd) so it can be unit-tested.
## Only "commandable" nodes can be selected: by default, the team's own
## AI units that accept orders (not the player's tank, not Harvesters).

## Emitted whenever the selection changes.
signal selection_changed(selected: Array[Node2D])

## Group used to find the match's SelectionManager (see SelectionManager.of()).
const GROUP := "selection_manager"
## Number of control groups (F1..F8).
const GROUP_COUNT := 8

## Team whose units can be selected.
@export var team: Team.Id = Team.Id.BLUE

## Returns the nodes that could be selected. Default: every unit in the tree.
## Tests replace it with a fixed list.
var candidate_source: Callable = _all_units
## Returns whether a node can be selected and commanded. Default: _is_commandable_unit.
var commandable: Callable = _is_commandable_unit

## Currently selected nodes.
var _selected: Array[Node2D] = []
## Control groups: group number (1..GROUP_COUNT) -> Array[Node2D].
var _groups := {}


func _ready() -> void:
	add_to_group(GROUP)


## The match's SelectionManager, or null when there is none.
static func of(tree: SceneTree) -> SelectionManager:
	return tree.get_first_node_in_group(GROUP) as SelectionManager if tree else null


## Current selection, with destroyed units removed.
func get_selected() -> Array[Node2D]:
	_prune()
	return _selected.duplicate()


## Units in control group `number`, with destroyed units removed.
func get_group(number: int) -> Array[Node2D]:
	_prune()
	var members: Array[Node2D] = []
	members.assign(_groups.get(number, []))
	return members


## Selects every commandable unit within `radius` px of `center`
## (INF = the whole map). `additive` keeps the current selection.
## `include` (optional) narrows it further, e.g. to combat units only.
func select_near(center: Vector2, radius: float, additive := false, include := Callable()) -> void:
	_select(_candidates().filter(func(n): return n.global_position.distance_to(center) <= radius \
		and (not include.is_valid() or include.call(n))), additive)


## Every unit the player could select right now.
func commandable_units() -> Array:
	return _candidates()


## Selects every commandable unit for which `predicate(unit)` is true
## (e.g. all Light Tanks), wherever they are.
func select_where(predicate: Callable, additive := false) -> void:
	_select(_candidates().filter(predicate), additive)


## Selects every commandable unit inside the world rectangle `rect`.
func select_in_rect(rect: Rect2, additive := false) -> void:
	var area := rect.abs()
	_select(_candidates().filter(func(n): return area.has_point(n.global_position)), additive)


## Selects `node` alone (or adds/removes it when `additive`). Ignores
## non-commandable nodes; selecting nothing clears the selection.
func click_select(node: Node2D, additive := false) -> void:
	if node == null or not _is_valid(node):
		if not additive:
			clear()
		return
	if additive and _selected.has(node):
		_selected.erase(node)
		selection_changed.emit(get_selected())
		return
	_select([node], additive)


func clear() -> void:
	if _selected.is_empty():
		return
	_selected.clear()
	selection_changed.emit(get_selected())


## Stores the current selection as control group `number`.
func assign_group(number: int) -> void:
	_prune()
	_groups[number] = _selected.duplicate()


## Selects control group `number`. Returns false when the group is empty.
func recall_group(number: int) -> bool:
	var members := get_group(number)
	if members.is_empty():
		return false
	_select(members, false)
	return true


func _select(nodes: Array, additive: bool) -> void:
	if not additive:
		_selected.clear()
	for node in nodes:
		if not _selected.has(node):
			_selected.append(node)
	selection_changed.emit(get_selected())


func _candidates() -> Array:
	return candidate_source.call().filter(_is_valid)


func _is_valid(node: Node2D) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and commandable.call(node)


func _prune() -> void:
	var alive := func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()
	_selected.assign(_selected.filter(alive))
	for number in _groups:
		_groups[number] = _groups[number].filter(alive)


func _all_units() -> Array:
	return get_tree().get_nodes_in_group(Unit.ALL_GROUP) if is_inside_tree() else []


func _is_commandable_unit(node: Node2D) -> bool:
	var unit := node as Unit
	if unit == null or unit.team != team or unit.is_player_controlled():
		return false
	if NetSession.is_guest(get_tree()):
		return unit.net_commandable  # a copy: the host says whether it takes orders
	var ai := unit.controller as UnitAIController
	return ai != null and ai.accepts_orders()
