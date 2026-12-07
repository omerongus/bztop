class_name MatchController
extends Node
## Match rules and bookkeeping: a team loses when its last Foundry is
## destroyed. Tracks match time, units built and lost for the end screen.

## Group used to find the MatchController (see MatchController.of()).
const GROUP := "match_controller"

## Team the human plays.
@export var player_team: Team.Id = Team.Id.BLUE

## Seconds since the match started (excluding pauses).
var elapsed := 0.0
## True once a team has lost.
var is_over := false
## Winner, valid once is_over.
var winner: Team.Id = Team.Id.NEUTRAL
## Units destroyed per team: Team.Id -> count.
var losses := {}
## Units that entered the game per team after the start: Team.Id -> count.
var built := {}


func _ready() -> void:
	add_to_group(GROUP)
	EventBus.building_destroyed.connect(_on_building_destroyed)
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	EventBus.unit_spawned.connect(_on_unit_spawned)


static func of(tree: SceneTree) -> MatchController:
	return tree.get_first_node_in_group(GROUP) as MatchController if tree else null


func _physics_process(delta: float) -> void:
	if not is_over:
		elapsed += delta


func losses_of(team: Team.Id) -> int:
	return losses.get(team, 0)


func _on_unit_spawned(unit: Node) -> void:
	var team = unit.get("team")
	if team != null and elapsed > 0.5:  # not the units the map starts with
		built[team] = built.get(team, 0) + 1


func _on_unit_destroyed(unit: Node) -> void:
	var team = unit.get("team")
	if team != null:
		losses[team] = losses_of(team) + 1


func _on_building_destroyed(building: Node) -> void:
	if is_over or not building is Foundry:
		return
	var loser: Team.Id = (building as Foundry).team
	for node in get_tree().get_nodes_in_group(Foundry.FOUNDRY_GROUP):
		if node != building and (node as Foundry).team == loser and not node.is_queued_for_deletion():
			return  # the team still has a Foundry
	is_over = true
	winner = _other_team(loser)
	EventBus.match_ended.emit(winner, loser)


func _other_team(loser: Team.Id) -> Team.Id:
	for node in get_tree().get_nodes_in_group(Foundry.FOUNDRY_GROUP):
		var foundry := node as Foundry
		if foundry.team != loser and not foundry.is_queued_for_deletion():
			return foundry.team
	return Team.Id.NEUTRAL
