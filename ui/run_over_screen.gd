class_name RunOverScreen
extends CanvasLayer
## End of an endless run (ENDLESS mode; the GameOverScreen stands aside):
## shown when the last Foundry falls. Waves wiped out, sector reached, Brood
## destroyed and time; saves the best run; new run, main menu or quit.

## Seconds to wait after the run ends before showing the screen.
const SHOW_DELAY := 1.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	visible = false
	EventBus.match_ended.connect(_on_match_ended)


func _on_match_ended(_winner: Team.Id, _loser: Team.Id) -> void:
	await get_tree().create_timer(SHOW_DELAY).timeout
	var run := RunState.current
	var match_controller := MatchController.of(get_tree())
	var box := MenuPanel.build(self, "OVERRUN")
	(box.get_node("Title") as Label).add_theme_color_override("font_color", HudTheme.WARNING)
	var waves := run.waves_cleared if run else 0
	var sector := run.sector_number() if run else 1
	var lines := [
		"Waves wiped out .... %d" % waves,
		"Sector reached ..... %d" % sector,
		"Brood destroyed .... %d" % (run.kills if run else 0),
		"Time ............... %s" % MatchSummary.clock(match_controller.elapsed if match_controller else 0.0),
	]
	for line: String in lines:
		box.add_child(HudTheme.label(line))
	var best := run.record_best() if run else false
	var best_text := "NEW BEST RUN" if best else "Best: %d waves, sector %d" % [RunState.best_waves(), RunState.best_sector()]
	var best_label := HudTheme.label(best_text, false, HudTheme.PHOSPHOR if best else HudTheme.DIM_COLOR)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(best_label)
	if not NetSession.is_online(get_tree()):
		MenuPanel.add_button(box, "New run", func(): RunState.start(get_tree()))
	MenuPanel.add_button(box, "Main menu", func():
		get_tree().paused = false
		var session := NetSession.of(get_tree())
		if session:
			session.close()  # online: ends the session for both
		get_tree().change_scene_to_file(MainMenu.SCENE))
	MenuPanel.add_quit_button(box, get_tree())
	visible = true
	get_tree().paused = true
