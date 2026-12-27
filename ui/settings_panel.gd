class_name SettingsPanel
extends VBoxContainer
## The settings buttons shared by the main menu and the pause menu:
## difficulty, match rules (friendly fire, wreck scrap, fog of war),
## sound, UI scale, screen effects and, in the browser, the input grab. Every change is saved at once (SettingsStore).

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
var _grab_button: Button
var _color_button: Button
var _hue_slider: HSlider
var _preview: TextureRect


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
	if WebGrab.supported():
		_grab_button = MenuPanel.add_button(self, "", func():
			WebGrab.set_enabled(not WebGrab.enabled())
			_changed())
		_grab_button.tooltip_text = "Keeps shortcuts such as Ctrl+W and the mouse in the game. " \
			+ "Firefox and Safari can't lock the keyboard."
	_add_color_picker()
	refresh()


## Team colour: a button that steps through the presets, a hue slider for
## anything else, and a tank painted in the pick.
func _add_color_picker() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(56, 56)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sheet := SpriteCatalog.sheet("heavy", "hull")
	if not sheet.is_empty():
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet.texture
		atlas.region = SpriteCatalog.region(0, sheet.frame, sheet.columns)
		_preview.texture = atlas
	row.add_child(_preview)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	_color_button = MenuPanel.add_button(column, "", func():
		var next := (TeamPalette.choice_index(Team.player_color()) + 1) % TeamPalette.CHOICES.size()
		_pick(TeamPalette.CHOICES[next].color))
	_color_button.tooltip_text = "Your team's paint. The other side gets a colour that stands out."
	_hue_slider = HSlider.new()
	_hue_slider.min_value = 0.0
	_hue_slider.max_value = 1.0
	_hue_slider.step = 0.005
	_hue_slider.tooltip_text = "Any hue"
	_hue_slider.value_changed.connect(func(hue: float): _pick(TeamPalette.hue_color(hue)))
	column.add_child(_hue_slider)


func _pick(color: Color) -> void:
	Team.set_player_color(color, get_tree())
	_changed()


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
	if _grab_button:
		_grab_button.text = "Fullscreen and input grab: %s" % ("ON" if WebGrab.enabled() else "OFF")
	var color := Team.player_color()
	var index := TeamPalette.choice_index(color)
	_color_button.text = "Team colour: %s" % (TeamPalette.CHOICES[index].name if index >= 0 else "Custom")
	_hue_slider.set_value_no_signal(color.h)
	_preview.material = SpriteCatalog.paint_material(color)
