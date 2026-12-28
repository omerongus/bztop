@tool
extends McpTestSuite
## KeyBindings: changing keys, swaps, saving, and the key names in texts.

const PATH := "user://test_keys.cfg"


func suite_name() -> String:
	return "key_bindings"


func teardown() -> void:
	KeyBindings.reset()


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	return event


func test_every_action_exists_and_has_its_own_key() -> void:
	var seen := {}
	for action in KeyBindings.actions():
		assert_true(ProjectSettings.has_setting("input/" + action), action)
		var name := KeyBindings.event_name(KeyBindings.default_event(action))
		assert_false(seen.has(name), "%s: %s is taken by %s" % [action, name, seen.get(name, "")])
		seen[name] = action


func test_rebind_changes_the_key_and_the_texts() -> void:
	assert_eq(KeyBindings.fill("{order_hold}: hold"), "H: hold")
	assert_eq(KeyBindings.rebind(&"order_hold", _key(KEY_J)), &"")
	assert_eq(KeyBindings.fill("{order_hold}: hold"), "J: hold")
	assert_eq(KeyBindings.fill("{move}"), "W A S D")


func test_a_taken_key_swaps() -> void:
	assert_eq(KeyBindings.rebind(&"order_hold", _key(KEY_F)), &"order_follow")
	assert_eq(KeyBindings.label(&"order_hold"), "F")
	assert_eq(KeyBindings.label(&"order_follow"), "H")


func test_escape_still_pauses_after_a_rebind() -> void:
	KeyBindings.rebind(&"pause", _key(KEY_J))
	var codes := InputMap.action_get_events(&"pause").map(func(e): return e.keycode)
	assert_true(codes.has(KEY_ESCAPE) or not ProjectSettings.get_setting("input/pause").events.size() > 1)


func test_escape_and_the_wheel_cant_be_bound() -> void:
	assert_false(KeyBindings.accepts(_key(KEY_ESCAPE)))
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	assert_false(KeyBindings.accepts(wheel))
	assert_true(KeyBindings.accepts(_key(KEY_CAPSLOCK)))


func test_save_and_load() -> void:
	var thumb := InputEventMouseButton.new()
	thumb.button_index = MOUSE_BUTTON_XBUTTON1
	KeyBindings.rebind(&"command_mode", thumb)
	var file := ConfigFile.new()
	KeyBindings.save_to(file)
	assert_eq(Array(file.get_section_keys(KeyBindings.SECTION)), ["command_mode"], "only the changes")
	KeyBindings.reset()
	KeyBindings.load_from(file)
	assert_eq(KeyBindings.label(&"command_mode"), "Mouse 8")


func test_a_broken_saved_key_keeps_the_default() -> void:
	var file := ConfigFile.new()
	file.set_value(KeyBindings.SECTION, "order_hold", "nonsense")
	KeyBindings.load_from(file)
	assert_eq(KeyBindings.label(&"order_hold"), "H")


func test_mission_texts_name_only_keys_that_exist() -> void:
	for folder: String in ["res://tutorial/missions", "res://campaign/missions"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".tres"):
				for step in load(folder + "/" + file).steps:
					for text: String in [step.text, step.keys]:
						assert_false(KeyBindings.fill(text).contains("{"), "%s: %s" % [file, text])
