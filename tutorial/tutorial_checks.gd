@tool
class_name TutorialChecks
## The goals a mission step or side goal can have (Strategy by name): each is a
## check on the running match, true once the player has done it.

## Every goal a step may use.
const GOALS: Array[StringName] = [&"read", &"reach", &"targets_destroyed", &"secondary", &"mines",
	&"foundry_deployed", &"deployed", &"own", &"carrying", &"cargo_empty", &"selected", &"order",
	&"on_foot", &"in_vehicle", &"steal", &"enemy_foundry_destroyed",
	&"survive", &"destroyed_named", &"scrap_delivered", &"health_below", &"own_any"]
## Distance (px) to a marker that counts as reached.
const REACH_RADIUS := 90.0


## Whether `step` (or side goal) is done, given the director (its tree, markers
## and times).
static func done(director: TutorialDirector, step: TutorialStep) -> bool:
	var tree := director.get_tree()
	var team := Visibility.player_team(tree)
	var body := tree.get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var time := director.time_in(step)
	match step.goal:
		&"read":
			return time >= step.goal_count
		&"reach":
			return body != null and reached(body.global_position, director.marker_named(step.marker), REACH_RADIUS)
		&"targets_destroyed":
			return time > 0.5 and targets(director, step).is_empty()
		&"secondary":
			return body != null and body.secondary != null and body.secondary.data != null \
				and body.secondary.data.display_name == step.goal_arg
		&"mines":
			return Mine.count(tree, team) >= step.goal_count
		&"foundry_deployed":
			var foundry := Foundry.of_team(tree, team)
			return foundry != null and foundry.is_deployed()
		&"deployed":
			return count_deployed(tree, team, step.goal_arg) >= maxi(step.goal_count, 1)
		&"own":
			return count_own(tree, team, step.goal_arg) >= step.goal_count
		&"carrying":
			return body != null and body.cargo != null and body.cargo.amount >= step.goal_count
		&"cargo_empty":
			return body != null and body.cargo != null and body.cargo.amount == 0 and time > 0.5
		&"selected":
			var selection := SelectionManager.of(tree)
			return selection != null and selection.get_selected().size() >= step.goal_count
		&"order":
			return count_ordered(tree, team, step.goal_arg) >= step.goal_count
		&"on_foot":
			return body != null and body.stats.on_foot
		&"in_vehicle":
			return body != null and not body.stats.on_foot
		&"steal":
			return body != null and body.is_in_group(TutorialActions.PRIZE_GROUP) \
				and TutorialActions.sender(body) == (step if step is SideGoal else null)
		&"enemy_foundry_destroyed":
			return time > 0.5 and Foundry.of_team(tree, Team.Id.RED) == null
		&"survive":
			return time >= step.goal_count
		&"destroyed_named":
			return time > 0.5 and targets(director, step).is_empty()
		&"scrap_delivered":  # spending it does no harm; nor can it get stuck when the scrap runs out
			return delivered(director, step) >= step.goal_count \
				or (not step is SideGoal and time > 0.5 and scrap_left(tree, team) == 0)
		&"health_below":
			return health_below(targets(director, step), step.goal_count / 100.0)
		&"own_any":
			var total := 0
			for display_name in step.goal_arg.split("|"):
				total += count_own(tree, team, display_name)
			return total >= maxi(step.goal_count, 1)
	push_error("TutorialChecks: unknown goal '%s'" % step.goal)
	return true


## The enemies that `step` is about: those sent by the steps, or those called
## goal_arg. What a side goal sends counts only for that side goal, so no step
## waits for it; a side goal that sends units means only those.
static func targets(director: TutorialDirector, step: TutorialStep) -> Array:
	var found: Array = []
	var by: TutorialStep = null
	match step.goal:
		&"targets_destroyed":
			found = director.get_tree().get_nodes_in_group(TutorialActions.TARGET_GROUP)
			by = step as SideGoal
		&"destroyed_named", &"health_below":
			found = Brood.living_named(director.get_tree(), Brood.TEAM, step.goal_arg)
			by = step as SideGoal if step.action in TutorialActions.SENDS else null
	return found.filter(func(unit: Node) -> bool: return TutorialActions.sender(unit) == by)


## Scrap the player has brought home for `step`: in the whole match, or since
## the side goal appeared.
static func delivered(director: TutorialDirector, step: TutorialStep) -> int:
	var total := scrap_delivered(director.get_tree(), Visibility.player_team(director.get_tree()))
	return total - (director.scrap_before(step as SideGoal) if step is SideGoal else 0)


## Scrap `team` has brought home in this match, spent or not.
static func scrap_delivered(tree: SceneTree, team: Team.Id) -> int:
	var economy := Economy.of(tree)
	return economy.gathered.get(team, 0) if economy else 0


## Scrap that `team` can still bring home: on the ground or in its cargo.
static func scrap_left(tree: SceneTree, team: Team.Id) -> int:
	var total := ScrapPickup.total_on_map(tree)
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and unit.cargo:
			total += unit.cargo.amount
	return total


static func reached(at: Vector2, marker: Vector2, radius: float) -> bool:
	return marker.is_finite() and at.distance_to(marker) <= radius


## Units of `team` named `display_name` (UnitStats.display_name), not counting
## the player's own body.
static func count_own(tree: SceneTree, team: Team.Id, display_name: String) -> int:
	return tree.get_nodes_in_group(Unit.ALL_GROUP).filter(func(node): return _is_own(node, team, display_name)).size()


## The first of them, or null.
static func first_own(tree: SceneTree, team: Team.Id, display_name: String) -> Unit:
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		if _is_own(node, team, display_name):
			return node
	return null


static func _is_own(node: Node, team: Team.Id, display_name: String) -> bool:
	var unit := node as Unit
	return unit != null and unit.team == team and unit.stats.display_name == display_name \
		and not unit.is_in_group(Unit.PLAYER_GROUP)


## Mobile buildings of `team` named `display_name` that are deployed.
static func count_deployed(tree: SceneTree, team: Team.Id, display_name: String) -> int:
	var count := 0
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var building := node as MobileBuilding
		if building and building.team == team and building.stats.display_name == display_name and building.is_deployed():
			count += 1
	return count


## Units of `team` whose standing order is named `order_name` (Order.describe():
## "follow", "hold", "return", "attack"...).
static func count_ordered(tree: SceneTree, team: Team.Id, order_name: String) -> int:
	var count := 0
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		var ai := unit.controller as UnitAIController if unit and unit.team == team else null
		if ai and ai.order and ai.order.describe() == order_name:
			count += 1
	return count


## True when every one of `units` is at or under `ratio` of its health (also
## when there is none).
static func health_below(units: Array, ratio: float) -> bool:
	return units.all(func(unit: Unit) -> bool: return unit.health.ratio() <= ratio)
