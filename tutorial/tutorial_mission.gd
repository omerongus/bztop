@tool
class_name TutorialMission
extends Resource
## A tutorial mission: a title, a one-line briefing, the scrap you start with
## and its steps, played in order by the TutorialDirector on the tutorial map.

@export var title := "Mission"
@export var briefing := ""
## Scrap the player starts with (-1 = the map's default).
@export var starting_scrap := -1
@export var steps: Array[TutorialStep] = []
