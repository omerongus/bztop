@tool
class_name SideGoal
extends TutorialStep
## An optional goal of a mission (TutorialMission.side_goals) that runs beside
## its steps and is never needed to win. It is written like a step: a short
## text, a goal, a marker, and an action that runs when it appears (e.g. the
## wave it wants destroyed). keys, build and time_limit do nothing here.
## Side goals and steps do not complete each other: time and delivered scrap
## count from when the side goal appears, and what its action or its reward
## sends counts for nobody else (TutorialChecks.targets). Goals about what the
## player has now ("own", "mines"...) look at the same things as those of the
## steps: ask for something else, or for more.

## The step with which it appears (1 = the first).
@export var from_step := 1
## Radio line said when it is done; "" = none.
@export_multiline var done_line := ""
## What the player gets when it is done: a step of which only the action counts
## (e.g. action "grant_scrap", action_count 60); null = nothing.
@export var reward: TutorialStep
