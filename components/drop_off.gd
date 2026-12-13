class_name DropOff
extends Node2D
## Where scrap is unloaded (on a Foundry while it is deployed, and on Scrap
## Silos). Any allied unit carrying scrap within `radius` unloads into its
## team's bank. Harvesters drive to the nearest enabled one.

## Group of every DropOff (see nearest()).
const GROUP := "drop_off"

## Emitted after scrap was unloaded here (amount > 0), with the cargo it came from.
signal accepted(amount: int, cargo: CargoComponent)

## Units closer than this (px) unload.
@export var radius := 110.0
## Off = accepts nothing (e.g. a packed Foundry).
var enabled := true


## The nearest DropOff of `team` to `pos` that accepts scrap now; with
## `include_disabled`, also ones that don't (somewhere to wait).
static func nearest(tree: SceneTree, team: Team.Id, pos: Vector2, include_disabled := false) -> DropOff:
	var best: DropOff = null
	for node in tree.get_nodes_in_group(GROUP):
		var drop := node as DropOff
		if drop == null or drop.team() != team or drop.is_queued_for_deletion() or (not drop.enabled and not include_disabled):
			continue
		if best == null or pos.distance_squared_to(drop.global_position) < pos.distance_squared_to(best.global_position):
			best = drop
	return best


func _ready() -> void:
	add_to_group(GROUP)


## Team of the owner (Foundry or Silo).
func team() -> Team.Id:
	var owner_team = get_parent().get("team")
	return owner_team if owner_team != null else Team.Id.NEUTRAL


func _physics_process(_delta: float) -> void:
	if not enabled or NetSession.is_guest(get_tree()):
		return
	var my_team := team()
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or unit.team != my_team or unit.cargo == null or unit.cargo.amount <= 0 \
				or unit.global_position.distance_to(global_position) > radius:
			continue
		var amount := accept(unit.cargo)
		if amount > 0 and unit.controller is PlayerController:
			# the pilot hears it, here or on the online guest's machine
			PlayerController.tell(unit, "+%d scrap delivered" % amount, Vector2.INF, false)


## Credits `cargo` to the bank. Returns the amount unloaded.
func accept(cargo: CargoComponent) -> int:
	var economy := Economy.of(get_tree())
	if economy == null or not enabled:
		return 0
	var amount := cargo.unload()
	economy.deposit(team(), amount)
	if amount > 0:
		accepted.emit(amount, cargo)
	return amount
