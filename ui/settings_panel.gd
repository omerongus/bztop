class_name SettingsPanel
extends VBoxContainer
## The settings buttons shared by the main menu and the pause menu:
## difficulty, match rules (friendly fire, wreck scrap, fog of war),
## sound, UI scale and screen effects. Every change is saved at once (SettingsStore).

## Difficulty the running match is played at (-1 in the main menu): when the
## setting differs, the button says it applies from the next match.
var match_difficulty := -1

var _difficulty_button: Button
var _friendly_fire_button: Button
var _salvage_button: Button
var _fog_button: Button
var _sound_button: Button
var _scale_button: Button
var _effects_button: Button
var _view_button: Button


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_difficulty_button = MenuPanel.add_button(self, "", func():
		GameRules.set_difficulty((GameRules.difficulty() + 1) % CommanderDifficulty.LEVELS.size())
		_changed())
	_friendly_fire_button = MenuPanel.add_button(self, "", func():
		GameRules.set_friendly_fire(not GameRules.friendly_fire())
		_changed())
	_salvage_button = MenuPanel.add_button(self, "", func():
		GameRules.set_salvage_multiplier(GameRules.next_salvage_step(GameRules.salvage_multiplier()))
		_changed())
	_fog_button = MenuPanel.add_button(self, "", func():
		GameRules.set_fog_of_war(not GameRules.fog_of_war())
		_changed())
	_sound_button = MenuPanel.add_button(self, "", func():
		AudioDirector.set_enabled(not AudioDirector.enabled())
		_changed())
	_scale_button = MenuPanel.add_button(self, "", func():
		Hud.cycle_ui_scale()
		_changed())
	_effects_button = MenuPanel.add_button(self, "", func():
		ScreenEffects.set_enabled(not ScreenEffects.enabled())
		_changed())
	_view_button = MenuPanel.add_button(self, "", func():
		var three_d := WorldView.configured_mode() == WorldView.Mode.THREE_D
		WorldView.set_mode(WorldView.Mode.TOP_DOWN if three_d else WorldView.Mode.THREE_D)
		_changed())
	refresh()


func _changed() -> void:
	SettingsStore.save()
	refresh()


## Updates every button's text to the current settings.
func refresh() -> void:
	if _difficulty_button == null:
		return
	var level := CommanderDifficulty.current()
	_difficulty_button.text = "Difficulty: %s" % level.display_name
	if match_difficulty >= 0 and GameRules.difficulty() != match_difficulty:
		_difficulty_button.text += "  (from next match: Restart)"
	_difficulty_button.tooltip_text = level.description
	_friendly_fire_button.text = "Friendly fire: %s" % ("ON" if GameRules.friendly_fire() else "OFF")
	_salvage_button.text = "Wreck scrap: %d%% of cost" % roundi(GameRules.salvage_multiplier() * 100.0)
	_fog_button.text = "Fog of war: %s" % ("ON" if GameRules.fog_of_war() else "OFF")
	_sound_button.text = "Sound: %s" % ("ON" if AudioDirector.enabled() else "OFF")
	_scale_button.text = "UI scale: %d%%" % roundi(Hud.ui_scale() * 100.0)
	_effects_button.text = "Screen effects: %s" % ("ON" if ScreenEffects.enabled() else "OFF")
	_view_button.text = "View: %s" % ("3D test (Y: angle)" if WorldView.configured_mode() == WorldView.Mode.THREE_D else "Top-down")
	_view_button.tooltip_text = "Applies from the next match."
