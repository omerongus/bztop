class_name SettingsPanel
extends VBoxContainer
## The settings shared by the main menu and the pause menu: the match rules
## (RulesPanel), sound, HUD, screen effects, team colour, keys and, in the
## browser, the input grab. Every change is saved at once (SettingsStore).

## See RulesPanel.match_difficulty.
var match_difficulty := -1

var _rules := RulesPanel.new()
var _sound: Button
var _scale: Button
var _effects: Button
var _grab: Button
var _sliders: Array[SettingSlider] = []
var _color := ColorPickerRow.new()


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	_rules.match_difficulty = match_difficulty
	add_child(_rules)
	var grid := RulesPanel.two_columns(self)
	_sound = _toggle(grid, func(): AudioDirector.set_enabled(not AudioDirector.enabled()))
	_scale = _toggle(grid, Hud.cycle_ui_scale)
	_effects = _toggle(grid, func(): ScreenEffects.set_enabled(not ScreenEffects.enabled()))
	var keys := _toggle(grid, func(): add_child(KeyBindingsPanel.new()))
	keys.text = "Keys..."
	if WebGrab.supported():
		_grab = _toggle(grid, func(): WebGrab.set_enabled(not WebGrab.enabled()))
		_grab.tooltip_text = "Fullscreen, and keeps shortcuts such as Ctrl+W and the mouse in the game. " \
			+ "Firefox and Safari can't lock the keyboard: change the command key in Keys."
	_sliders = [
		SettingSlider.new("Volume", 0.0, 1.0, 0.05, AudioDirector.volume, AudioDirector.set_volume),
		SettingSlider.new("HUD panels", Hud.MIN_OPACITY, 1.0, 0.05, Hud.opacity, Hud.set_opacity,
			"How solid the panels are during a match."),
	]
	for slider in _sliders:
		add_child(slider)
	add_child(_color)
	refresh()


func _toggle(grid: GridContainer, change: Callable) -> Button:
	var button := MenuPanel.add_button(grid, "", func():
		change.call()
		SettingsStore.save()
		refresh())
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


## Updates every text to the current settings.
func refresh() -> void:
	if _sound == null:
		return
	_rules.refresh()
	_sound.text = "Sound: %s" % ("ON" if AudioDirector.enabled() else "OFF")
	_scale.text = "UI scale: %d%%" % roundi(Hud.ui_scale() * 100.0)
	_effects.text = "Screen effects: %s" % ("ON" if ScreenEffects.enabled() else "OFF")
	if _grab:
		_grab.text = "Input grab: %s" % ("ON" if WebGrab.enabled() else "OFF")
	for slider in _sliders:
		slider.refresh()
	_color.refresh()
