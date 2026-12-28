class_name KeyBindingsPanel
extends CanvasLayer
## Settings > Keys: every key that can be changed (KeyBindings). Click one,
## then press the new key or mouse button; Esc cancels. A key that was taken
## swaps places. Frees itself when closed.

const LIST_SIZE := Vector2(560, 430)

## Action -> its button.
var _buttons := {}
## The action waiting for a key ("" = none).
var _waiting := &""
var _status: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70  # over the pause menu
	var box := MenuPanel.build(self, "KEYS")
	_status = HudTheme.label("", true, HudTheme.DIM_COLOR)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = LIST_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for group: Array in KeyBindings.GROUPS:
		list.add_child(HudHeader.new(group[0], HudTheme.PHOSPHOR))
		var grid := GridContainer.new()
		grid.columns = 4  # two pairs of name and key a row
		grid.add_theme_constant_override("h_separation", 10)
		list.add_child(grid)
		for row: Array in group[1]:
			var name_label := HudTheme.label(row[1])
			name_label.custom_minimum_size.x = 190.0
			grid.add_child(name_label)
			var button := MenuPanel.add_button(grid, "", _wait_for.bind(row[0]))
			button.custom_minimum_size.x = 70.0
			button.focus_mode = Control.FOCUS_NONE  # Space and Enter are keys here
			_buttons[row[0]] = button
	MenuPanel.add_button(box, "Default keys", func():
		KeyBindings.reset()
		_done("Default keys restored.")).focus_mode = Control.FOCUS_NONE
	MenuPanel.add_button(box, "Back", queue_free).focus_mode = Control.FOCUS_NONE
	_done("Click a key to change it.")


func _wait_for(action: StringName) -> void:
	_refresh()
	_waiting = action
	_buttons[action].text = "..."
	_status.text = "Press the new key or mouse button. Esc cancels."


## Before the menus and the game, so the pressed key does nothing else.
func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var escape: bool = event is InputEventKey and event.keycode == KEY_ESCAPE
	if _waiting == &"":
		if escape:
			get_viewport().set_input_as_handled()
			queue_free()
		return
	if escape:
		_done("Nothing changed.")
	elif KeyBindings.accepts(event):
		var other := KeyBindings.rebind(_waiting, event)
		_done("Changed." if other == &"" else "Changed. \"%s\" now uses %s." % [_title(other), KeyBindings.label(other)])
	else:
		return
	get_viewport().set_input_as_handled()


func _done(message: String) -> void:
	_waiting = &""
	_status.text = message
	SettingsStore.save()
	_refresh()


func _refresh() -> void:
	for action: StringName in _buttons:
		_buttons[action].text = KeyBindings.label(action)


func _title(action: StringName) -> String:
	for group: Array in KeyBindings.GROUPS:
		for row: Array in group[1]:
			if row[0] == action:
				return row[1]
	return action
