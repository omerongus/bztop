@tool
class_name KeyBindings
## The keys the player can change (Settings > Keys). The defaults are the
## project's input map; changes live in the InputMap and in the settings file
## (SettingsStore), and only the changed ones are saved.
##
## Texts that name a key hold a token, "{order_hold}", which fill() replaces by
## the key bound now, so hints stay right after a change.

## Section of the settings file.
const SECTION := "keys"
## Token of the four movement keys together ("W A S D").
const MOVE_TOKEN := "{move}"
## What can be changed: group title, then [action, what it does].
const GROUPS := [
	["DRIVE & FIGHT", [
		[&"move_up", "Drive up"],
		[&"move_down", "Drive down"],
		[&"move_left", "Drive left"],
		[&"move_right", "Drive right"],
		[&"boost", "Boost"],
		[&"fire_primary", "Main gun"],
		[&"fire_secondary", "Secondary weapon"],
		[&"swap_secondary", "Swap the secondary"],
		[&"lay_mine", "Lay a mine"],
		[&"hop_out", "Get out / in"],
	]],
	["COMMAND", [
		[&"command_mode", "Command mode (hold)"],
		[&"select_near", "Select units near you"],
		[&"command_map", "Command map (hold)"],
		[&"order_here", "Move / attack at the cursor"],
		[&"order_follow", "Follow me"],
		[&"order_hold", "Hold / deploy"],
		[&"order_return", "Back to base"],
		[&"move_mode_toggle", "Sweep / Rush"],
		[&"ping", "Ping your partner (co-op)"],
	]],
	["BUILD", [
		[&"build_1", "Build 1"],
		[&"build_2", "Build 2"],
		[&"build_3", "Build 3"],
		[&"build_4", "Build 4"],
		[&"build_5", "Build 5"],
		[&"build_6", "Build 6"],
		[&"cycle_producer", "Next building"],
		[&"build_cancel", "Cancel the last order"],
		[&"set_rally", "Rally point"],
		[&"toggle_build_menu", "Hide the build menu"],
		[&"construct_1", "Constructor 1"],
		[&"construct_2", "Constructor 2"],
		[&"construct_3", "Constructor 3"],
		[&"construct_4", "Constructor 4"],
	]],
	["GAME", [
		[&"pause", "Pause menu"],
		[&"alert_log", "Alert log"],
	]],
]
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}


## Every action that can be changed.
static func actions() -> Array[StringName]:
	var result: Array[StringName] = []
	for group: Array in GROUPS:
		for row: Array in group[1]:
			result.append(row[0])
	return result


## The event the project binds to `action`. Actions may have more (Esc also
## pauses): those are fixed.
static func default_event(action: StringName) -> InputEvent:
	return ProjectSettings.get_setting("input/" + action).events[0]


## The event bound to `action` now. In the editor (tests) the InputMap has no
## game actions: then the default.
static func event_of(action: StringName) -> InputEvent:
	var events := InputMap.action_get_events(action) if InputMap.has_action(action) else []
	return events[0] if not events.is_empty() else default_event(action)


## "W", "Space", "LMB": the name of the key or mouse button of `event`.
static func event_name(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return MOUSE_NAMES.get(event.button_index, "Mouse %d" % event.button_index)
	return OS.get_keycode_string((event as InputEventKey).keycode)


static func label(action: StringName) -> String:
	return event_name(event_of(action))


## `text` with each "{action}" token replaced by its key.
static func fill(text: String) -> String:
	if not text.contains("{"):
		return text
	if text.contains(MOVE_TOKEN):
		var keys := [label(&"move_up"), label(&"move_left"), label(&"move_down"), label(&"move_right")]
		text = text.replace(MOVE_TOKEN, " ".join(keys))
	for action in actions():
		text = text.replace("{%s}" % action, label(action))
	return text


## Whether `event` can be bound: a key other than Esc (it cancels and
## pauses), or a mouse button other than the wheel.
static func accepts(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.button_index < MOUSE_BUTTON_WHEEL_UP or event.button_index > MOUSE_BUTTON_WHEEL_RIGHT
	return event is InputEventKey and event.keycode != KEY_NONE and event.keycode != KEY_ESCAPE


## Binds `event` to `action`. The action that had that key gets this one's old
## key, so no key does two things. Returns that other action, or "".
static func rebind(action: StringName, event: InputEvent) -> StringName:
	var old := event_of(action)
	var other := &""
	for candidate in actions():
		if candidate != action and event_name(event_of(candidate)) == event_name(event):
			other = candidate
			_set_first(candidate, old)
			break
	_set_first(action, _plain(event))
	return other


static func reset() -> void:
	for action in actions():
		_set_first(action, default_event(action))


## Adds the changed bindings to the settings file `file`.
static func save_to(file: ConfigFile) -> void:
	for action in actions():
		var code := _code(event_of(action))
		if code != _code(default_event(action)):
			file.set_value(SECTION, action, code)


## Applies the bindings of the settings file `file`; the rest keep the default.
static func load_from(file: ConfigFile) -> void:
	for action in actions():
		var event := default_event(action)
		if file.has_section_key(SECTION, action):
			var saved := _from_code(str(file.get_value(SECTION, action)))
			event = saved if saved != null else event
		_set_first(action, event)


## Replaces the first event of `action`, keeping its fixed ones.
static func _set_first(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	for i in range(1, events.size()):
		InputMap.action_add_event(action, events[i])


## `event` without modifiers, position or pressed state.
static func _plain(event: InputEvent) -> InputEvent:
	return _from_code(_code(event))


## "key:87" or "mouse:1", as saved.
static func _code(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index
	return "key:%d" % (event as InputEventKey).keycode


## The event of a saved code, or null when it makes no sense.
static func _from_code(code: String) -> InputEvent:
	var parts := code.split(":")
	if parts.size() != 2 or int(parts[1]) <= 0:
		return null
	if parts[0] == "mouse":
		var button := InputEventMouseButton.new()
		button.button_index = int(parts[1]) as MouseButton
		return button
	if parts[0] != "key":
		return null
	var key := InputEventKey.new()
	key.keycode = int(parts[1]) as Key
	return key
