class_name MatchSystems
extends Node2D
## Everything a playable map needs besides its terrain: economy, selection,
## match rules, spawn layers, player input, the WorldView (presentation and
## camera, chosen by WorldView.configured_mode()), and HUD/menus. A map scene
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
	SettingsStore.load_saved()  # the player's saved settings (also when a map is run directly)
	if NetSession.is_online(get_tree()):
		player_team = NetSession.of(get_tree()).local_team()  # online: host Blue, guest Red
	Team.apply_match_colors(player_team, NetSession.of(get_tree()).match_colors if NetSession.is_online(get_tree()) else {})
	($Economy as Economy).starting_scrap = starting_scrap
	($Selection as SelectionManager).team = player_team
	($MatchController as MatchController).player_team = player_team
	($AlertMonitor as AlertMonitor).team = player_team
	$Minimap.map_bounds = map_bounds
	($Visibility as Visibility).area = map_bounds
	var view := WorldView.create(WorldView.configured_mode())
	add_child(view)
	move_child(view, $Units.get_index())  # effects and overlays over the map, under the HUD layers
	view.set_bounds(map_bounds, camera_margin)
	add_child(ScreenEffects.new())  # old tube, bad feed (under the HUD)
	add_child(HitMarker.new())  # where hits on you come from
	add_child(AudioDirector.new())  # sound effects for game events
	add_child(AlertHistory.new())  # alert log and edge markers
	if WebGrab.supported():
		var grab := WebGrab.new()  # keeps Ctrl+W and the mouse in the game
		add_child(grab)
		grab.lost.connect(($PauseMenu as PauseMenu).open_if_playing)
	if NetSession.is_online(get_tree()):
		add_child(NetSync.new())  # online match: the host runs it, the guest shows it


func _process(_delta: float) -> void:
	GameSpeed.apply(get_tree())  # follows the setting, also while it changes


func _exit_tree() -> void:
	GameSpeed.clear()
