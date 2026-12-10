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
## Radio lines said once when the player loses a unit with this display name
## (e.g. "Harvester" -> "MIREK: Harvester's down! ...").
@export var losses: Dictionary = {}
## Radio lines said when an enemy with this display name dies, one per kill in
## order (lines separated by "|"; later kills are silent), e.g. "Spawning Pit" -> "One down.|Two down."
@export var kills: Dictionary = {}
@export var steps: Array[TutorialStep] = []
