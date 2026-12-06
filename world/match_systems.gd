class_name MatchSystems
extends Node2D
## Everything a playable map needs besides its terrain: economy, selection,
## match rules, spawn layers, player input, camera and HUD/menus. A map scene
## only contains ground, walls/rocks, bases, scrap, spawns and AI commanders,
## plus one instance of this scene (put it last so units draw on top).

## Scrap every team starts with.
@export var starting_scrap := 60
## Team the human plays.
@export var player_team: Team.Id = Team.Id.BLUE
## Playable area; the camera stays within it (plus a small margin).
@export var map_bounds := Rect2(-1500, -1000, 3000, 2000)
## Extra space (px) the camera may show beyond map_bounds.
@export var camera_margin := 200.0


func _ready() -> void:
	($Economy as Economy).starting_scrap = starting_scrap
	($Selection as SelectionManager).team = player_team
	($MatchController as MatchController).player_team = player_team
	($AlertMonitor as AlertMonitor).team = player_team
	$Minimap.map_bounds = map_bounds
	var camera := $Camera as Camera2D
	var area := map_bounds.grow(camera_margin)
	camera.limit_left = int(area.position.x)
	camera.limit_top = int(area.position.y)
	camera.limit_right = int(area.end.x)
	camera.limit_bottom = int(area.end.y)
