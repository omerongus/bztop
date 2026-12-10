@tool
class_name SettingsStore
## Saves the player's settings (match rules, difficulty, map, tutorial and campaign progress, sound, UI
## scale: project settings changed by the menus) to user://settings.cfg and
## loads them back at startup, so they survive restarts.

## Where the settings are saved.
const PATH := "user://settings.cfg"
## Section of the file.
const SECTION := "settings"


## The project setting keys that are saved.
static func keys() -> Array[String]:
	return [GameRules.FRIENDLY_FIRE, GameRules.SALVAGE_MULTIPLIER, GameRules.FOG_OF_WAR,
		GameRules.DIFFICULTY, AudioDirector.SETTING, Hud.SCALE_SETTING, MapCatalog.SETTING,
		TutorialCatalog.SETTING_MISSION, TutorialCatalog.SETTING_DONE, CampaignCatalog.SETTING_MISSION,
		CampaignCatalog.SETTING_DONE, ScreenEffects.SETTING, Team.PLAYER_COLOR_SETTING]


## Writes the current values of keys() to `path`. Returns the error code.
static func save(path := PATH) -> Error:
	var file := ConfigFile.new()
	for key in keys():
		if ProjectSettings.has_setting(key):
			file.set_value(SECTION, key, ProjectSettings.get_setting(key))
	return file.save(path)


## Loads saved values from `path` into the project settings (missing file:
## nothing changes). Returns the error code.
static func load_saved(path := PATH) -> Error:
	var file := ConfigFile.new()
	var error := file.load(path)
	if error != OK:
		return error
	for key in keys():
		if file.has_section_key(SECTION, key):
			ProjectSettings.set_setting(key, file.get_value(SECTION, key))
	AudioDirector.set_enabled(AudioDirector.enabled())  # applies the mute
	return OK
