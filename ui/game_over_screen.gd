extends CanvasLayer
## End-of-match screen: victory/defeat, match time, losses; restart or quit.

## Seconds to wait after the match ends before showing the screen (let the
## final explosion play).
const SHOW_DELAY := 1.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	visible = false
	EventBus.match_ended.connect(_on_match_ended)


func _on_match_ended(winner: Team.Id, _loser: Team.Id) -> void:
	await get_tree().create_timer(SHOW_DELAY).timeout
	var match_controller := MatchController.of(get_tree())
	var player_team := match_controller.player_team if match_controller else Team.Id.BLUE
	var box := MenuPanel.build(self, "VICTORY" if winner == player_team else "DEFEAT")
	var stats := Label.new()
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if match_controller:
		var enemy_losses := 0
		for team in match_controller.losses:
			if team != player_team:
				enemy_losses += match_controller.losses[team]
		stats.text = "Time %d:%02d\nUnits lost: %d\nEnemy units destroyed: %d" % [
			int(match_controller.elapsed) / 60, int(match_controller.elapsed) % 60,
			match_controller.losses_of(player_team), enemy_losses]
	box.add_child(stats)
	MenuPanel.add_button(box, "Play again", func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	MenuPanel.add_button(box, "Quit", func(): get_tree().quit())
	visible = true
	get_tree().paused = true
