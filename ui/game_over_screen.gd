extends CanvasLayer
## End-of-match screen: victory or defeat, the map, difficulty and time, a
## YOU / ENEMY table (MatchSummary: units built and lost, scrap gathered and
## spent); play again, main menu or quit.

## Seconds to wait after the match ends before showing the screen (let the
## final explosion play).
const SHOW_DELAY := 1.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	visible = false
	EventBus.match_ended.connect(_on_match_ended)


func _on_match_ended(winner: Team.Id, loser: Team.Id) -> void:
	if TutorialDirector.of(get_tree()) != null or SiegeDirector.of(get_tree()) != null:
		return  # missions show MissionCompleteScreen, endless runs RunOverScreen
	await get_tree().create_timer(SHOW_DELAY).timeout
	var match_controller := MatchController.of(get_tree())
	var player_team := match_controller.player_team if match_controller else Team.Id.BLUE
	var enemy_team := loser if winner == player_team else winner
	var won := winner == player_team
	var box := MenuPanel.build(self, "VICTORY" if won else "DEFEAT")
	(box.get_node("Title") as Label).add_theme_color_override("font_color", HudTheme.PHOSPHOR if won else HudTheme.WARNING)
	var scene := get_tree().current_scene
	var map: Dictionary = MapCatalog.MAPS[MapCatalog.index_of(scene.scene_file_path if scene else "")]
	var info := HudTheme.label("%s  ·  %s  ·  %s" % [map.name, CommanderDifficulty.current().display_name,
		MatchSummary.clock(match_controller.elapsed if match_controller else 0.0)], true, HudTheme.DIM_COLOR)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	box.add_child(grid)
	for text: String in ["", "YOU", Team.Id.keys()[enemy_team]]:
		grid.add_child(HudTheme.label(text, true, HudTheme.ACCENT))
	var economy := Economy.of(get_tree())
	if match_controller:
		var rows := MatchSummary.rows(match_controller.built, match_controller.losses,
			economy.gathered if economy else {}, economy.spent if economy else {}, player_team, enemy_team)
		for row: Array in rows:
			grid.add_child(HudTheme.label(str(row[0])))
			grid.add_child(HudTheme.label(str(row[1]), false, HudTheme.PHOSPHOR))
			grid.add_child(HudTheme.label(str(row[2]), false, HudTheme.TEXT_COLOR))
	if not NetSession.is_online(get_tree()):
		MenuPanel.add_button(box, "Play again", func():
			get_tree().paused = false
			get_tree().reload_current_scene())
	MenuPanel.add_button(box, "Main menu", func():
		get_tree().paused = false
		var session := NetSession.of(get_tree())
		if session:
			session.close()  # online: ends the session for both
		get_tree().change_scene_to_file(MainMenu.SCENE))
	MenuPanel.add_quit_button(box, get_tree())
	visible = true
	get_tree().paused = true
