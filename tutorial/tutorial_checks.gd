@tool
class_name TutorialChecks
## The goals a tutorial step can have (Strategy by name): each is a check on
## the running match, true once the player has done it.

## Every goal a step may use.
const GOALS: Array[StringName] = [&"read", &"reach", &"targets_destroyed", &"secondary", &"mines",
	&"foundry_deployed", &"own", &"carrying", &"cargo_empty", &"selected", &"on_foot", &"in_vehicle", &"first_person"]
## Distance (px) to a marker that counts as reached.
const REACH_RADIUS := 90.0


## Whether `step` is done, given the director (its tree, marker and step time).
static func done(director: TutorialDirector, step: TutorialStep) -> bool:
	var tree := director.get_tree()
	var team := Visibility.player_team(tree)
	var body := tree.get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	match step.goal:
		&"read":
			return director.step_time >= step.goal_count
		&"reach":
			return body != null and reached(body.global_position, director.marker_position(), REACH_RADIUS)
		&"targets_destroyed":
			return director.step_time > 0.5 and tree.get_nodes_in_group(TutorialActions.TARGET_GROUP).is_empty()
		&"secondary":
			return body != null and body.secondary != null and body.secondary.data != null \
				and body.secondary.data.display_name == step.goal_arg
		&"mines":
			return Mine.count(tree, team) >= step.goal_count
		&"foundry_deployed":
			var foundry := Foundry.of_team(tree, team)
			return foundry != null and foundry.is_deployed()
		&"own":
			return count_own(tree, team, step.goal_arg) >= step.goal_count
		&"carrying":
			return body != null and body.cargo != null and body.cargo.amount >= step.goal_count
		&"cargo_empty":
			return body != null and body.cargo != null and body.cargo.amount == 0 and director.step_time > 0.5
		&"selected":
			var selection := SelectionManager.of(tree)
			return selection != null and selection.get_selected().size() >= step.goal_count
		&"on_foot":
			return body != null and body.stats.on_foot
		&"in_vehicle":
			return body != null and not body.stats.on_foot
		&"first_person":
			return FirstPersonView.is_on(tree)
	push_error("TutorialChecks: unknown goal '%s'" % step.goal)
	return true


static func reached(at: Vector2, marker: Vector2, radius: float) -> bool:
	return marker.is_finite() and at.distance_to(marker) <= radius


## Units of `team` named `display_name` (UnitStats.display_name).
static func count_own(tree: SceneTree, team: Team.Id, display_name: String) -> int:
	var count := 0
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and unit.stats.display_name == display_name:
			count += 1
	return count
