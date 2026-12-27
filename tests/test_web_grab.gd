@tool
extends McpTestSuite
## WebGrab: its browser script reaches the web build. What the script does
## needs a real browser: see kb/howto/test-web-input-grab.md.


func suite_name() -> String:
	return "web_grab"


func test_the_web_export_ships_the_browser_script() -> void:
	assert_true(FileAccess.file_exists(WebGrab.SCRIPT_PATH), "script exists")
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	assert_eq(presets.get_value("preset.0", "name"), "Web")
	var shipped: String = presets.get_value("preset.0", "include_filter")
	assert_contains(shipped, WebGrab.SCRIPT_PATH.trim_prefix("res://"))
