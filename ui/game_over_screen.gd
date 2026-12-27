extends CanvasLayer
## End-of-match screen: victory or defeat, the map, difficulty and time, a
## YOU / ENEMY table (MatchSummary: units built and lost, scrap gathered and
## spent), the army values over time and the losses per kind of unit; play again, main menu or quit.

## Seconds to wait after the match ends before showing the screen (let the
## final explosion play).
const SHOW_DELAY := 1.5
## Most kinds of unit listed.
const MAX_KINDS := 6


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
	if match_controller:
		_add_history(box, match_controller, player_team, enemy_team)
		_add_kinds(box, match_controller, player_team, enemy_team)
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


func _add_history(box: VBoxContainer, controller: MatchController, player: Team.Id, enemy: Team.Id) -> void:
	if controller.history[player].size() < 2:
		return
	box.add_child(HudHeader.new("ARMY VALUE (SCRAP)", HudTheme.PHOSPHOR))
	var series: Array[Dictionary] = []
	for side: Array in [["YOU", player], ["ENEMY", enemy]]:
		series.append({name = side[0], color = Team.color_of(side[1]), values = controller.history[side[1]]})
	box.add_child(HistoryChart.new(series, MatchController.SAMPLE_SECONDS))


func _add_kinds(box: VBoxContainer, controller: MatchController, player: Team.Id, enemy: Team.Id) -> void:
	var rows := MatchSummary.unit_rows(controller.built_by_name, controller.losses_by_name, player, enemy)
	if rows.is_empty():
		return
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 0)
	box.add_child(grid)
	for text: String in ["", "YOU BUILT", "LOST", "ENEMY BUILT", "LOST"]:
		grid.add_child(HudTheme.label(text, true, HudTheme.ACCENT))
	for row in rows.slice(0, MAX_KINDS):
		for value in row:
			grid.add_child(HudTheme.label(str(value), true))
