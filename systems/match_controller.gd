class_name MatchController
extends Node
## Match rules and bookkeeping: a team loses when its last Foundry is
## destroyed (in a mission only the player's team: its goals say when it is won).
## A team that never had one can't lose this way. Tracks match time, units built and lost for the end screen.

## Group used to find the MatchController (see MatchController.of()).
const GROUP := "match_controller"

## Seconds between samples of the army values (see history).
const SAMPLE_SECONDS := 5.0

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
## The same by kind: Team.Id -> {display name: count}.
var losses_by_name := {}
var built_by_name := {}
## Army value (scrap) per team every SAMPLE_SECONDS: Team.Id ->
## PackedInt32Array, for the end screen's graph.
var history := {Team.Id.BLUE: PackedInt32Array(), Team.Id.RED: PackedInt32Array()}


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
		if elapsed >= history[Team.Id.BLUE].size() * SAMPLE_SECONDS:
			_sample()


## Adds the value of every living unit to its team's history.
func _sample() -> void:
	var values := {Team.Id.BLUE: 0, Team.Id.RED: 0}
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if values.has(unit.team):
			values[unit.team] += unit.stats.scrap_value
	for team: Team.Id in values:
		history[team].append(values[team])


## Adds one unit of this kind to a by-name count.
func _count(counts: Dictionary, unit: Node) -> void:
	var by_name: Dictionary = counts.get_or_add(unit.team, {})
	var unit_name: String = unit.stats.display_name
	by_name[unit_name] = by_name.get(unit_name, 0) + 1


func losses_of(team: Team.Id) -> int:
	return losses.get(team, 0)


func _on_unit_spawned(unit: Node) -> void:
	var team = unit.get("team")
	if team != null and elapsed > 0.5:  # not the units the map starts with
		built[team] = built.get(team, 0) + 1
		if unit is Unit:
			_count(built_by_name, unit)


func _on_unit_destroyed(unit: Node) -> void:
	var team = unit.get("team")
	if team != null:
		losses[team] = losses_of(team) + 1
		if unit is Unit:
			_count(losses_by_name, unit)


func _on_building_destroyed(building: Node) -> void:
	if is_over or not building is Foundry:
		return
	var loser: Team.Id = (building as Foundry).team
	for node in get_tree().get_nodes_in_group(Foundry.FOUNDRY_GROUP):
		if node != building and (node as Foundry).team == loser and not node.is_queued_for_deletion():
			return  # the team still has a Foundry
	if loser != player_team and TutorialDirector.of(get_tree()) != null:
		return  # the mission goes on until its goals are reached
	is_over = true
	winner = _other_team(loser)
	EventBus.match_ended.emit(winner, loser)


func _other_team(loser: Team.Id) -> Team.Id:
	for node in get_tree().get_nodes_in_group(Foundry.FOUNDRY_GROUP):
		var foundry := node as Foundry
		if foundry.team != loser and not foundry.is_queued_for_deletion():
			return foundry.team
	return Team.Id.NEUTRAL
