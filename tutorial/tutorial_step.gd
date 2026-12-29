@tool
class_name TutorialStep
extends Resource
## One step of a tutorial mission: what to tell the player, which keys, the
## goal that completes it (TutorialChecks), an optional objective marker on
## the map and an optional action when the step starts (TutorialActions).
## Optional goals are SideGoals.

## The instruction shown in the tutorial panel.
@export_multiline var text := ""
## Keys line under it (e.g. "W A S D"); "" = none.
@export var keys := ""
## Check that completes the step (one of TutorialChecks.GOALS).
@export var goal := &"read"
## Text argument of the goal (e.g. a unit name for "own", a weapon for "secondary").
@export var goal_arg := ""
## Number argument of the goal (seconds for "read", a count otherwise).
@export var goal_count := 0
## Name of the Marker2D under the map's "Markers" node shown as the objective,
## or "unit:NAME": your first unit with that name, wherever it is; "" = none.
@export var marker := ""
## Action run when the step starts (one of TutorialActions.ACTIONS); &"" = none.
@export var action := &""
## Number argument of the action (how many targets, how much scrap).
@export var action_count := 0
## Marker the action happens at (e.g. where targets appear).
@export var action_marker := ""
## Text argument of the action (e.g. "skitter,skitter,stalker" for spawn_wave).
@export var action_arg := ""
## Marker the action's units are sent to ("" = the player's Foundry, else
## their nearest unit).
@export var action_target := ""
## What the player may build from this step on ("Harvester|Scout", "none",
## "all"), so that a goal can't be made impossible; "" = as in the step before.
@export var build := ""
## Seconds the player has for this step, or the mission is lost (0 = no limit).
@export var time_limit := 0.0
## Reason on the failed screen when they run out ("" = TutorialMission.time_up).
@export var time_up := ""
