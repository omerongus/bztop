class_name Brood
## The Brood, the alien faction of the first campaign: scenes and AI profiles
## of their units and buildings by key, plus helpers to spawn them and send
## them to attack. Their base is static: Spawning Pits and the Hive Core spawn
## units (BroodSpawner) and new pits grow over time (BroodExpansion).

## Scene of each Brood unit or building, by key (the art's name).
const SCENES := {
	"skitter": "res://units/brood/skitter.tscn",
	"stalker": "res://units/brood/stalker.tscn",
	"brute": "res://units/brood/brute.tscn",
	"gorger": "res://units/brood/gorger.tscn",
	"spawning_pit": "res://units/brood/spawning_pit.tscn",
	"hive_core": "res://buildings/hive_core.tscn",
}
## AI profile of each key that fights (others get none).
const PROFILES := {
	"skitter": "res://data/ai/brood_melee.tres",
	"stalker": "res://data/ai/brood_spitter.tres",
	"brute": "res://data/ai/brood_melee.tres",
}
## Profile of the keys missing from PROFILES (buildings): every AI controller needs one.
const DEFAULT_PROFILE := "res://data/ai/default_ai.tres"
## Team the Brood play in the campaign.
const TEAM := Team.Id.RED
## Display name of the Spawning Pit (UnitStats.display_name).
const PIT_NAME := "Spawning Pit"


## The scene of `key`, or null for an unknown key.
static func scene(key: String) -> PackedScene:
	return load(SCENES[key]) as PackedScene if SCENES.has(key) else null


## The AI profile of `key` (the default profile for keys without their own).
static func profile(key: String) -> AIProfile:
	return load(PROFILES.get(key, DEFAULT_PROFILE)) as AIProfile


## Spawns the Brood `key` for `team` at `pos`, AI driven. Null for an unknown key.
static func spawn(tree: SceneTree, key: String, pos: Vector2, team := TEAM) -> Unit:
	var packed := scene(key)
	if packed == null:
		push_error("Brood: unknown key '%s'" % key)
		return null
	return UnitFactory.spawn(packed, team, pos, SpawnLayers.units(tree), UnitFactory.ControllerKind.AI, profile(key))


## Orders `unit` to sweep to `target`, fighting whatever it meets on the way.
## Does nothing for an infinite target or a unit that takes no orders.
static func send(unit: Unit, target: Vector2) -> void:
	if unit == null or not target.is_finite():
		return
	var ai := unit.controller as UnitAIController
	if ai and ai.accepts_orders():
		ai.give_order(MoveOrder.new(target, MoveMode.Id.SWEEP))


## Where Brood attacks go when no marker is given: the player's nearest
## Foundry to `from`, else their nearest unit, else Vector2.INF.
static func default_target(tree: SceneTree, from: Vector2) -> Vector2:
	var team := Visibility.player_team(tree)
	var foundry := Foundry.nearest(tree, team, from)
	if foundry:
		return foundry.global_position
	var best := Vector2.INF
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit.team == team and not unit.health.is_dead \
				and from.distance_squared_to(unit.global_position) < from.distance_squared_to(best):
			best = unit.global_position
	return best


## Position of the current scene's marker `marker_name` (a child of its
## "Markers" node), or Vector2.INF.
static func marker(tree: SceneTree, marker_name: String) -> Vector2:
	var scene_root := tree.current_scene
	if scene_root == null or marker_name == "":
		return Vector2.INF
	var node := scene_root.get_node_or_null("Markers/" + marker_name) as Node2D
	return node.global_position if node else Vector2.INF


## Live units of `team` whose display name is `display_name`.
static func living_named(tree: SceneTree, team: Team.Id, display_name: String) -> Array[Unit]:
	var result: Array[Unit] = []
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and unit.stats and unit.stats.display_name == display_name \
				and not unit.health.is_dead and not unit.is_queued_for_deletion():
			result.append(unit)
	return result
