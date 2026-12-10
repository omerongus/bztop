@tool
class_name TutorialMission
extends Resource
## A mission: a title, a one-line briefing, the scrap you start with, its map, an end line and its steps, played in order by the TutorialDirector. Used by the tutorial (TutorialCatalog) and the campaign (CampaignCatalog).

@export var title := "Mission"
@export var briefing := ""
## Scrap the player starts with (-1 = the map's default).
@export var starting_scrap := -1
## Scene the mission is played on ("" = the tutorial map, TutorialCatalog.MAP).
@export_file("*.tscn") var map := ""
## Story line shown on the complete screen ("" = none).
@export_multiline var outro := ""
@export var steps: Array[TutorialStep] = []
