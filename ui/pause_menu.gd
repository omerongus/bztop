extends CanvasLayer
## Pause menu (P, or Esc when nothing is selected): resume, restart, switch map, difficulty, match
## rules (friendly fire, salvage multiplier, fog of war), tips and sound on/off,
## UI scale, the controls card, quit. Pauses the whole scene tree while open.

## The menu's button column (built in code, see MenuPanel).
var _box: VBoxContainer
## Toggle button for the friendly-fire rule.
var _friendly_fire_button: Button
## Cycle button for the salvage multiplier rule.
var _salvage_button: Button
## Toggle button for the first-minutes tips.
var _tips_button: Button
## Toggle button for the fog of war rule.
var _fog_button: Button
## Toggle button for sound.
var _sound_button: Button
## Cycle button for the HUD scale.
var _scale_button: Button
## Switches to the next map (restarts the match there).
var _map_button: Button
## Cycles the difficulty (applies from the next match).
var _difficulty_button: Button
## Difficulty when the menu was built: the one this match is played at.
var _match_difficulty := GameRules.difficulty()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_box = MenuPanel.build(self, "PAUSED")
	MenuPanel.add_button(_box, "Resume", _close)
	MenuPanel.add_button(_box, "Restart", _restart)
	_map_button = MenuPanel.add_button(_box, "", _switch_map)
	_difficulty_button = MenuPanel.add_button(_box, "", _cycle_difficulty)
	_friendly_fire_button = MenuPanel.add_button(_box, "", _toggle_friendly_fire)
	_salvage_button = MenuPanel.add_button(_box, "", _cycle_salvage)
	_fog_button = MenuPanel.add_button(_box, "", _toggle_fog)
	_tips_button = MenuPanel.add_button(_box, "", _toggle_tips)
	_sound_button = MenuPanel.add_button(_box, "", _toggle_sound)
	_scale_button = MenuPanel.add_button(_box, "", func():
		Hud.cycle_ui_scale()
		_refresh())
	MenuPanel.add_button(_box, "Controls (?)", func():
		var card := ControlsCard.of(get_tree())
		if card:
			card.visible = true
		_close())
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)  # keep Quit away from the toggles
	_box.add_child(gap)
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


func _switch_map() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MapCatalog.next_after(_current_map()).path)


func _current_map() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene else ""


func _cycle_difficulty() -> void:
	GameRules.set_difficulty((GameRules.difficulty() + 1) % CommanderDifficulty.LEVELS.size())
	_refresh()


func _toggle_friendly_fire() -> void:
	GameRules.set_friendly_fire(not GameRules.friendly_fire())
	_refresh()


func _cycle_salvage() -> void:
	GameRules.set_salvage_multiplier(GameRules.next_salvage_step(GameRules.salvage_multiplier()))
	_refresh()


func _toggle_fog() -> void:
	GameRules.set_fog_of_war(not GameRules.fog_of_war())
	_refresh()


func _toggle_tips() -> void:
	TipsPanel.set_enabled(not TipsPanel.enabled())
	_refresh()


func _toggle_sound() -> void:
	AudioDirector.set_enabled(not AudioDirector.enabled())
	_refresh()


func _refresh() -> void:
	var level := CommanderDifficulty.current()
	_difficulty_button.text = "Difficulty: %s" % level.display_name
	if GameRules.difficulty() != _match_difficulty:
		_difficulty_button.text += "  (from next match: Restart)"
	_difficulty_button.tooltip_text = level.description
	var current: Dictionary = MapCatalog.MAPS[MapCatalog.index_of(_current_map())]
	_map_button.text = "Map: %s  ·  switch to %s" % [current.name, MapCatalog.next_after(_current_map()).name]
	_fog_button.text = "Fog of war: %s" % ("ON" if GameRules.fog_of_war() else "OFF")
	_tips_button.text = "Tips: %s" % ("ON" if TipsPanel.enabled() else "OFF")
	_sound_button.text = "Sound: %s" % ("ON" if AudioDirector.enabled() else "OFF")
	_scale_button.text = "UI scale: %d%%" % roundi(Hud.ui_scale() * 100.0)
	_salvage_button.text = "Wreck scrap: %d%% of cost" % roundi(GameRules.salvage_multiplier() * 100.0)
	_friendly_fire_button.text = "Friendly fire: %s" % ("ON" if GameRules.friendly_fire() else "OFF")
