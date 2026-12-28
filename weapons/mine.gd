class_name Mine
extends Node2D
## A proximity mine. The player lays them (M, Mine.lay) behind the vehicle for
## scrap; once armed, the first enemy vehicle or pilot that comes close sets it
## off: splash damage like a shell (Projectile.apply_splash). The own team
## always sees its mines; enemies only from up close (seen_by). A hostile
## explosion nearby sets mines off too (detonate_near), so shells and mortar
## rounds clear minefields.

## Group of every mine.
const GROUP := "mines"
## Scrap a mine costs.
const COST := 8
## Most mines a team may have on the map.
const MAX_PER_TEAM := 10
## Seconds after being laid before the mine can go off.
const ARM_TIME := 1.5
## An enemy this close (px, plus its body radius) sets the mine off.
const TRIGGER_RADIUS := 30.0
## Enemies see a mine only within this distance (px) of one of their units.
const REVEAL_RADIUS := 110.0
## What the blast does (damage, splash radius, colour).
const DATA := preload("res://weapons/data/mine.tres")

## Team that laid it.
var team: Team.Id = Team.Id.BLUE
## Who laid it (credited for kills; may be freed).
var layer: Node2D
## Seconds since it was laid.
var age := 0.0
## Set once it went off (it is then freed).
var exploded := false


## Lays a mine behind `unit` for its team. Returns "" on success, otherwise
## why not (for an alert).
static func lay(unit: Unit) -> String:
	var tree := unit.get_tree()
	var economy := Economy.of(tree)
	var price := cost_for(tree, unit.team)
	var problem := lay_problem(economy.get_scrap(unit.team) if economy else 0,
		count(tree, unit.team), price, limit_for(tree, unit.team))
	if problem != "":
		return problem
	economy.spend(unit.team, price)
	var mine := Mine.new()
	mine.team = unit.team
	mine.layer = unit
	var back := Vector2.RIGHT.rotated(unit.global_rotation) * -(unit.stats.radius + 14.0)
	mine.position = unit.global_position + back
	SpawnLayers.units(tree).add_child(mine)
	return ""


## Why a team with `scrap` and `laid` mines can't lay another ("" = it can),
## when one costs `price` and it may have `limit`.
static func lay_problem(scrap: int, laid: int, price := COST, limit := MAX_PER_TEAM) -> String:
	if laid >= limit:
		return "Mine limit reached (%d)" % limit
	if scrap < price:
		return "Not enough scrap for a mine (%d)" % price
	return ""


## Scrap a mine costs `team`, and how many it may have (run upgrades, ENDLESS).
static func cost_for(tree: SceneTree, team: Team.Id) -> int:
	return ceili(COST / RunState.team_factor(tree, RunUpgrade.Stat.MINES, team))


static func limit_for(tree: SceneTree, team: Team.Id) -> int:
	return roundi(MAX_PER_TEAM * RunState.team_factor(tree, RunUpgrade.Stat.MINES, team))


## Mines of `team` on the map.
static func count(tree: SceneTree, team: Team.Id) -> int:
	var n := 0
	for node in tree.get_nodes_in_group(GROUP):
		if (node as Mine).team == team and not (node as Mine).exploded:
			n += 1
	return n


## Whether an armed mine of `mine_team` at `mine_at` goes off for a unit of
## `unit_team` at `unit_at` with body `unit_radius` that can move (`mobile`).
static func triggers(mine_at: Vector2, mine_team: Team.Id, armed: bool, unit_at: Vector2,
		unit_team: Team.Id, unit_radius: float, mobile: bool) -> bool:
	if not armed or not mobile or unit_team == mine_team:
		return false
	return mine_at.distance_to(unit_at) <= TRIGGER_RADIUS + unit_radius


## Sets off the mines not of `team` within `radius` of `at` (a hostile
## explosion clears them).
static func detonate_near(tree: SceneTree, at: Vector2, radius: float, team: Team.Id) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		var mine := node as Mine
		if mine.team != team and not mine.exploded and mine.global_position.distance_to(at) <= radius:
			mine.explode.call_deferred()


func _ready() -> void:
	add_to_group(GROUP)
	WorldView.attach(self, WorldView.KIND_MINE)


func is_armed() -> bool:
	return age >= ARM_TIME


## Whether `viewer_team` sees this mine: always its own; enemies only near it.
func seen_by(viewer_team: Team.Id) -> bool:
	if viewer_team == team:
		return true
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit.team == viewer_team and unit.global_position.distance_to(global_position) <= REVEAL_RADIUS:
			return true
	return false


func _physics_process(delta: float) -> void:
	age += delta
	if not is_armed() or exploded or NetSession.is_guest(get_tree()):
		return  # (a copy on the online guest: the host sets it off)
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or unit.is_queued_for_deletion():
			continue
		var mobile := unit.stats.max_speed > 0.0 and not unit is MobileBuilding
		if triggers(global_position, team, true, unit.global_position, unit.team, unit.stats.radius, mobile):
			explode()
			return


## Blows up: splash damage, effect, sets off nearby enemy mines, then frees itself.
func explode() -> void:
	if exploded:
		return
	exploded = true
	Projectile.apply_splash(get_tree(), global_position, DATA, team, layer if is_instance_valid(layer) else null)
	queue_free()
