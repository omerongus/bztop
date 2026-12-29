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
## Ways to lose besides the last Foundry: what must not die -> the reason on the
## failed screen. What: a display name (any of the player's units or buildings
## called so, e.g. "Harvester"), the name of the map node that places one unit
## (e.g. "BlueHarvester1"), or "player" (TutorialDirector.PLAYER): the pilot, or
## the last vehicle they drove; they get no new tank then. The key "Foundry"
## also sets the reason for the last Foundry.
@export var fatal: Dictionary = {}
## Seconds the player has for the whole mission (0 = no limit).
@export var time_limit := 0.0
## Reason on the failed screen when time_limit runs out, or a step's
## (TutorialStep.time_limit) that has no reason of its own.
@export var time_up := "Time ran out."
@export var steps: Array[TutorialStep] = []
## Optional goals beside the steps, shown small in the panel and listed on the
## end screen.
@export var side_goals: Array[SideGoal] = []
## Radio lines set off by an event: a place reached, or some time into a step.
@export var radio_lines: Array[RadioLine] = []
