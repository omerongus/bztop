class_name PauseMenu
extends CanvasLayer
## Pause menu (P, or Esc when nothing is selected): resume, restart (a new run in ENDLESS), switch
## map (not online), the settings (SettingsPanel: difficulty, match rules, sound, UI
## scale), the controls card, main menu, quit. Pauses the whole scene tree
## while open (online it doesn't: the match goes on).

## Group of the PauseMenu.
const GROUP := &"pause_menu"

## The menu's button column (built in code, see MenuPanel).
var _box: VBoxContainer
## Switches to the next map (restarts the match there).
var _map_button: Button
## The shared settings buttons.
var _settings: SettingsPanel


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_box = MenuPanel.build(self, "PAUSED")
	MenuPanel.add_button(_box, "Resume", _close)
	if not NetSession.is_online(get_tree()):  # online, the match can't restart or switch map
		if SiegeDirector.of(get_tree()) != null:  # an endless run restarts as a new run
			MenuPanel.add_button(_box, "New run", func(): RunState.start(get_tree()))
		else:
			MenuPanel.add_button(_box, "Restart", _restart)
			_map_button = MenuPanel.add_button(_box, "", _switch_map)
	_settings = SettingsPanel.new()
	_settings.match_difficulty = GameRules.difficulty()
	_box.add_child(_settings)
	MenuPanel.add_button(_box, "Controls (?)", show_controls)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)  # keep Main menu and Quit away from the toggles
	_box.add_child(gap)
	MenuPanel.add_button(_box, "Main menu", func():
		get_tree().paused = false
		_leave_online()
		get_tree().change_scene_to_file(MainMenu.SCENE))
	MenuPanel.add_quit_button(_box, get_tree())
	_refresh()
	visible = false


## The match's pause menu, or null.
static func of(tree: SceneTree) -> PauseMenu:
	return tree.get_first_node_in_group(GROUP) as PauseMenu


## Opens the menu unless the match is over or something else paused it.
func open_if_playing() -> void:
	if visible or get_tree().paused or _is_over():
		return
	_open()


## Whether the match is over; a mission says so itself.
func _is_over() -> bool:
	var director := TutorialDirector.of(get_tree())
	if director:
		return director.finished or director.failed
	var match_controller := MatchController.of(get_tree())
	return match_controller != null and match_controller.is_over


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	var card := ControlsCard.of(get_tree())
	if card and card.visible:
		card.close()
		get_viewport().set_input_as_handled()
		return
	if _is_over():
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


## Closes the menu and shows the controls card.
func show_controls() -> void:
	_close()
	var card := ControlsCard.of(get_tree())
	if card:
		card.open()


func _open() -> void:
	_refresh()
	visible = true
	get_tree().paused = not NetSession.is_online(get_tree())  # online, the match goes on


func _close() -> void:
	visible = false
	get_tree().paused = false


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _switch_map() -> void:
	get_tree().paused = false
	var next := MapCatalog.next_after(_current_map())
	ProjectSettings.set_setting(MapCatalog.SETTING, next.path)
	SettingsStore.save()
	get_tree().change_scene_to_file(next.path)


func _current_map() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene else ""


func _refresh() -> void:
	if _map_button:
		var current: Dictionary = MapCatalog.MAPS[MapCatalog.index_of(_current_map())]
		_map_button.text = "Map: %s  ·  switch to %s" % [current.name, MapCatalog.next_after(_current_map()).name]
	_settings.refresh()


## Ends the online session (the other player's game goes back to the menu).
func _leave_online() -> void:
	var session := NetSession.of(get_tree())
	if session:
		session.close()
