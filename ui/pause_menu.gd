extends CanvasLayer
## Pause menu (P, or Esc when nothing is selected): resume, restart, toggle
## friendly fire, quit. Pauses the whole scene tree while open.

## The menu's button column (built in code, see MenuPanel).
var _box: VBoxContainer
## Toggle button for the friendly-fire rule.
var _friendly_fire_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_box = MenuPanel.build(self, "PAUSED")
	MenuPanel.add_button(_box, "Resume", _close)
	MenuPanel.add_button(_box, "Restart", _restart)
	_friendly_fire_button = MenuPanel.add_button(_box, "", _toggle_friendly_fire)
	MenuPanel.add_button(_box, "Quit", func(): get_tree().quit())
	_refresh()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	var match_controller := MatchController.of(get_tree())
	if match_controller and match_controller.is_over:
		return  # the end screen owns the pause state
	if not visible:
		var selection := SelectionManager.of(get_tree())
		if event.is_action_pressed("clear_selection") and selection and not selection.get_selected().is_empty():
			return  # Esc clears the selection first (see CommandInput)
	get_viewport().set_input_as_handled()
	if visible:
		_close()
	else:
		_open()


func _open() -> void:
	_refresh()
	visible = true
	get_tree().paused = true


func _close() -> void:
	visible = false
	get_tree().paused = false


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _toggle_friendly_fire() -> void:
	GameRules.set_friendly_fire(not GameRules.friendly_fire())
	_refresh()


func _refresh() -> void:
	_friendly_fire_button.text = "Friendly fire: %s" % ("ON" if GameRules.friendly_fire() else "OFF")
