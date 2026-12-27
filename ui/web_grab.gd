class_name WebGrab
extends Node
## Keeps the keyboard and the mouse in the game during a match on the web
## build: fullscreen, keyboard lock (so Ctrl+W, command mode while driving
## forward, reaches the game instead of closing the tab) and pointer lock with
## a software cursor. The browser work is in web_grab.js; this node only tells
## it what the match needs. Not needed, and never created, on desktop.
##
## Keyboard lock exists only in Chromium browsers. Elsewhere the page still
## asks before closing (html/head_include in export_presets.cfg).

## Project setting: whether matches grab the input (saved by SettingsStore).
const SETTING := "gameplay/web/grab_input"
const SCRIPT_PATH := "res://ui/web_grab.js"

## The browser took the grab away (Esc held, another window): the match should
## pause.
signal lost

var _browser: JavaScriptObject
## Kept referenced: the browser calls it for as long as this node lives.
var _on_lost: JavaScriptObject
var _on := false


static func supported() -> bool:
	return OS.has_feature("web")


static func enabled() -> bool:
	return ProjectSettings.get_setting(SETTING, true)


static func set_enabled(on: bool) -> void:
	ProjectSettings.set_setting(SETTING, on)
	if not on and supported():
		JavaScriptBridge.eval("document.fullscreenElement && document.exitFullscreen()")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	JavaScriptBridge.eval(FileAccess.get_file_as_string(SCRIPT_PATH), true)
	_browser = JavaScriptBridge.get_interface("bztopGrab")
	_on_lost = JavaScriptBridge.create_callback(func(_args: Array): lost.emit())
	_browser.setOnLost(_on_lost)


func _process(_delta: float) -> void:
	var menu := PauseMenu.of(get_tree())
	var in_menu := get_tree().paused or (menu != null and menu.visible)
	_set_on(enabled() and not in_menu)


func _exit_tree() -> void:
	_set_on(false)
	_browser.setOnLost(null)


func _set_on(on: bool) -> void:
	if on != _on:
		_on = on
		_browser.setOn(on)
