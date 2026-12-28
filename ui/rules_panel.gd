class_name RulesPanel
extends VBoxContainer
## The match rules (difficulty, friendly fire, wreck scrap, fog of war and game
## speed), shared by the skirmish setup and the settings. Every change is saved
## at once.

## Difficulty the running match is played at (-1 outside a match): when the
## setting differs, the button says it applies from the next match.
var match_difficulty := -1
## Also offers the endless speed (the settings do, the skirmish setup doesn't).
var endless_speed := true

var _difficulty: Button
var _friendly_fire: Button
var _salvage: Button
var _fog: Button
var _speeds: Array[SettingSlider] = []


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	var grid := two_columns(self)
	_difficulty = _toggle(grid, func(): GameRules.set_difficulty(
		(GameRules.difficulty() + 1) % CommanderDifficulty.LEVELS.size()))
	_fog = _toggle(grid, func(): GameRules.set_fog_of_war(not GameRules.fog_of_war()))
	_friendly_fire = _toggle(grid, func(): GameRules.set_friendly_fire(not GameRules.friendly_fire()))
	_salvage = _toggle(grid, func(): GameRules.set_salvage_multiplier(
		GameRules.next_salvage_step(GameRules.salvage_multiplier())))
	_add_speed("Match speed", GameSpeed.STRATEGY, "Skirmish, campaign and training. Online games run at 100%.")
	if endless_speed:
		_add_speed("Endless speed", GameSpeed.SIEGE, "The endless siege, solo. Online games run at 100%.")
	refresh()


## A grid of two equal columns added to `parent`.
static func two_columns(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	parent.add_child(grid)
	return grid


func _toggle(grid: GridContainer, change: Callable) -> Button:
	var button := MenuPanel.add_button(grid, "", func():
		change.call()
		SettingsStore.save()
		refresh())
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _add_speed(title: String, setting: String, tip: String) -> void:
	var slider := SettingSlider.new(title, GameSpeed.SLOWEST, GameSpeed.FASTEST, GameSpeed.STEP,
		GameSpeed.value.bind(setting), func(speed: float): GameSpeed.set_value(setting, speed), tip)
	add_child(slider)
	_speeds.append(slider)


## Updates every text to the current settings.
func refresh() -> void:
	if _difficulty == null:
		return
	var level := CommanderDifficulty.current()
	_difficulty.text = "Difficulty: %s" % level.display_name
	if match_difficulty >= 0 and GameRules.difficulty() != match_difficulty:
		_difficulty.text += " (next match)"
	_difficulty.tooltip_text = level.description
	_friendly_fire.text = "Friendly fire: %s" % ("ON" if GameRules.friendly_fire() else "OFF")
	_salvage.text = "Wreck scrap: %d%%" % roundi(GameRules.salvage_multiplier() * 100.0)
	_salvage.tooltip_text = "Scrap a wreck leaves, as a share of what the unit cost."
	_fog.text = "Fog of war: %s" % ("ON" if GameRules.fog_of_war() else "OFF")
	for slider in _speeds:
		slider.refresh()
