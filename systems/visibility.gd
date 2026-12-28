class_name Visibility
extends Node
## Fog of war (simulation side): keeps a FogGrid per team, refreshed a few
## times per second from every unit's UnitStats.vision_radius (scaled by the
## ground it stands on, e.g. high ground); Foundries are units too.
## Rocks and mountains block sight. Off when GameRules.fog_of_war() is false.
##
## Who uses it: the view hides what the player's team can't see, the minimap
## and command input skip unseen enemies, and the Commander AI only reacts to
## enemy units its team can see. Unit AI keeps its own perception (Vision).

## Emitted after a sight pass for `team` (views and the minimap refresh the fog).
signal updated(team: Team.Id)

## Group of the Visibility node (see of()).
const GROUP := "visibility"

## Grid cell size in px.
@export var cell_size := 50.0
## Seconds a sight pass takes, a few units per frame; passes alternate between
## the teams, so each team's fog refreshes every 2 x update_interval.
@export var update_interval := 0.12
## Ground area covered (set from MatchSystems.map_bounds).
@export var area := Rect2(-2000, -1200, 4000, 2400)

## Factor on every unit's sight (night in ENDLESS, see SectorModifier).
var sight_scale := 1.0

## Team.Id -> FogGrid.
var grids := {}
## Team of the pass under way, and its units still to look.
var _team := Team.Id.BLUE
var _queue: Array[Node] = []
## Units that look per frame in this pass.
var _batch := 1
## Index into TEAMS of the team refreshed next.
var _next := 0

## Teams that get a fog grid.
const TEAMS: Array[Team.Id] = [Team.Id.BLUE, Team.Id.RED]


static func of(tree: SceneTree) -> Visibility:
	return tree.get_first_node_in_group(GROUP) as Visibility if tree else null


## Whether `team` can see ground point `point` (always true with fog off).
static func team_sees(tree: SceneTree, team: Team.Id, point: Vector2) -> bool:
	var visibility := of(tree)
	return visibility == null or not GameRules.fog_of_war() or visibility.grid(team).is_visible(point)


## Whether `team` has seen `point` at some time (always true with fog off).
static func team_explored(tree: SceneTree, team: Team.Id, point: Vector2) -> bool:
	var visibility := of(tree)
	return visibility == null or not GameRules.fog_of_war() or visibility.grid(team).is_explored(point)


## Whether `team` can see `node` (its own team's nodes always).
static func team_sees_node(tree: SceneTree, team: Team.Id, node: Node2D) -> bool:
	var node_team = node.get("team")
	return node_team == team or team_sees(tree, team, node.global_position)


## The human player's team.
static func player_team(tree: SceneTree) -> Team.Id:
	var match_controller := MatchController.of(tree)
	return match_controller.player_team if match_controller else Team.Id.BLUE


## Whether the player sees `node` now (own units always). Views hide the rest.
static func player_sees_node(tree: SceneTree, node: Node2D) -> bool:
	return team_sees_node(tree, player_team(tree), node)


## Whether the player sees the ground point `point` now.
static func player_sees(tree: SceneTree, point: Vector2) -> bool:
	return team_sees(tree, player_team(tree), point)


## Whether the player has ever seen `point` (buildings stay shown once found).
static func player_explored(tree: SceneTree, point: Vector2) -> bool:
	return team_explored(tree, player_team(tree), point)


func _ready() -> void:
	add_to_group(GROUP)
	_build_blockers.call_deferred()  # after the map's blocks and zones are ready


func grid(team: Team.Id) -> FogGrid:
	if not grids.has(team):
		grids[team] = FogGrid.new(area, cell_size)
		if is_inside_tree():
			_fill_blockers(grids[team])
	return grids[team]


func _physics_process(delta: float) -> void:
	for i in mini(_batch, _queue.size()):
		_look(_queue.pop_back())
	if _queue.is_empty():
		_finish_pass()
		_start_pass(TEAMS[_next], maxi(1, roundi(update_interval / delta)))
		_next = (_next + 1) % TEAMS.size()


## Starts a pass of `team` that takes `frames` frames.
func _start_pass(team: Team.Id, frames: int) -> void:
	_team = team
	_queue = get_tree().get_nodes_in_group(Unit.ALL_GROUP)
	_batch = ceili(_queue.size() / float(frames))


func _finish_pass() -> void:
	grid(_team).commit()
	updated.emit(_team)


## Adds what `node` sees to the pass, if it is a unit of the pass's team.
func _look(node: Variant) -> void:
	if not is_instance_valid(node):
		return  # it died during the pass
	var unit := node as Unit
	if unit and unit.team == _team and unit.stats:
		grid(_team).reveal(unit.global_position, unit.stats.vision_radius * Terrain.sight_multiplier(unit.terrain)
			* Terrain.sight_bonus(Terrain.height_at(get_tree(), unit.global_position))
			* unit.vision_multiplier * sight_scale)


func _build_blockers() -> void:
	for team in grids:
		_fill_blockers(grids[team])


## Marks rocks (Blocks inside the map) and sight-blocking terrain.
func _fill_blockers(g: FogGrid) -> void:
	var field := Terrain.heights(get_tree())
	if field and not field.is_flat():
		g.ground.resize(g.width * g.height)
		for y in g.height:
			for x in g.width:
				g.ground[y * g.width + x] = field.height_at(g.center_of(Vector2i(x, y)))
	for y in g.height:
		for x in g.width:
			var center := g.center_of(Vector2i(x, y))
			if _blocks_sight(center):
				g.set_blocker(center)
	g.forget_views()


func _blocks_sight(point: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group(Block.GROUP):
		var block := node as Block
		if block.style == Block.Style.ROCK and Rect2(block.global_position - block.size * 0.5, block.size).has_point(point):
			return true
	var type := Terrain.at(get_tree(), point)
	return type != null and type.passability == TerrainType.Passability.BLOCKS_ALL
