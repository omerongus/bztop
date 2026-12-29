extends Node
## Reads the campaign as the game sees it. Started by campaign.py. Prints one
## line "CAMPAIGN {json}": the title, the missions in order (then those that are
## not in the catalogue yet), what every goal and action is called, and what
## each unit is worth in scrap.

const FOLDER := "res://campaign/missions"


func _ready() -> void:
	var paths: Array[String] = []
	paths.assign(CampaignCatalog.MISSIONS)
	for file in DirAccess.get_files_at(FOLDER):
		var path := FOLDER.path_join(file)
		if file.ends_with(".tres") and not path in paths:
			paths.append(path)
	var worth := {}
	for key in Brood.SCENES:
		worth[key] = _stats(Brood.SCENES[key])
	var builds := {}
	for file in DirAccess.get_files_at("res://data/buildables"):
		var item := load("res://data/buildables".path_join(file)) as BuildableData
		if item:
			builds[item.display_name] = item.cost
	print("CAMPAIGN ", JSON.stringify({"title": CampaignCatalog.TITLE, "missions": paths.map(_mission),
		"goals": TutorialChecks.GOALS, "actions": TutorialActions.ACTIONS, "enemies": worth, "builds": builds}))
	get_tree().quit()


## {name, worth} of a unit scene, without starting it.
func _stats(path: String) -> Dictionary:
	var unit := (load(path) as PackedScene).instantiate() as Unit
	var found := {"name": unit.stats.display_name, "worth": unit.stats.scrap_value}
	unit.free()
	return found


func _mission(path: String) -> Dictionary:
	var mission := load(path) as TutorialMission
	return {"file": path.get_file().get_basename(), "path": path, "listed": path in CampaignCatalog.MISSIONS,
		"title": mission.title, "briefing": mission.briefing, "scrap": mission.starting_scrap, "map": mission.map,
		"outro": mission.outro, "losses": mission.losses, "kills": mission.kills, "fatal": mission.fatal,
		"time_limit": mission.time_limit, "time_up": mission.time_up, "steps": mission.steps.map(_step),
		"side_goals": mission.side_goals.map(_side_goal), "radio_lines": mission.radio_lines.map(_radio_line)}


## A side goal is a step with something more.
func _side_goal(goal: SideGoal) -> Dictionary:
	return _step(goal).merged({"from_step": goal.from_step, "done_line": goal.done_line,
		"reward": _step(goal.reward) if goal.reward else null})


func _radio_line(line: RadioLine) -> Dictionary:
	return {"text": line.text, "step": line.step, "after": line.after, "marker": line.marker}


func _step(step: TutorialStep) -> Dictionary:
	var found := {}
	for property in ["text", "keys", "goal", "goal_arg", "goal_count", "marker", "action", "action_count",
			"action_marker", "action_arg", "action_target", "build", "time_limit", "time_up"]:
		found[property] = step.get(property)
	return found
