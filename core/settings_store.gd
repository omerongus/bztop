@tool
class_name SettingsStore
## Saves the player's settings (match rules, difficulty, map, tutorial and campaign progress, best endless run, sound, UI
## scale: project settings changed by the menus) to user://settings.cfg and
## loads them back at startup, so they survive restarts.

## Where the settings are saved.
const PATH := "user://settings.cfg"
## Section of the file.
const SECTION := "settings"
## The game's working title: user:// lived in a folder of this name until the
## rename to BZTOP. Its settings are copied over once (see migrate()).
const LEGACY_DIR := "SCRAPFRONT"


## The project setting keys that are saved.
static func keys() -> Array[String]:
	return [GameRules.FRIENDLY_FIRE, GameRules.SALVAGE_MULTIPLIER, GameRules.FOG_OF_WAR,
		GameRules.DIFFICULTY, AudioDirector.SETTING, Hud.SCALE_SETTING, MapCatalog.SETTING,
		TutorialCatalog.SETTING_MISSION, TutorialCatalog.SETTING_DONE, CampaignCatalog.SETTING_MISSION,
		CampaignCatalog.SETTING_DONE, ScreenEffects.SETTING, WebGrab.SETTING, AudioDirector.VOLUME_SETTING,
		Hud.OPACITY_SETTING, GameSpeed.STRATEGY, GameSpeed.SIEGE, Team.PLAYER_COLOR_SETTING,
		RunState.BEST_WAVES_SETTING, RunState.BEST_SECTOR_SETTING]


## Writes the current values of keys() to `path`. Returns the error code.
static func save(path := PATH) -> Error:
	var file := ConfigFile.new()
	for key in keys():
		if ProjectSettings.has_setting(key):
			file.set_value(SECTION, key, ProjectSettings.get_setting(key))
	KeyBindings.save_to(file)
	return file.save(path)


## Loads saved values from `path` into the project settings (missing file:
## nothing changes). Loading the default PATH first copies the old SCRAPFRONT
## settings over (migrate()). Returns the error code.
static func load_saved(path := PATH) -> Error:
	if path == PATH:
		migrate(legacy_path())  # settings saved under the old name, once
	var file := ConfigFile.new()
	var error := file.load(path)
	if error != OK:
		return error
	for key in keys():
		if file.has_section_key(SECTION, key):
			ProjectSettings.set_setting(key, file.get_value(SECTION, key))
	KeyBindings.load_from(file)
	AudioDirector.apply_settings()
	return OK


## Where the settings were saved before the rename: the same file in the
## sibling folder named LEGACY_DIR.
static func legacy_path() -> String:
	return OS.get_user_data_dir().get_base_dir().path_join(LEGACY_DIR).path_join(PATH.get_file())


## Copies the settings file at `from` to `to` when `to` doesn't exist yet and
## `from` does. Returns true when it copied. Never overwrites.
static func migrate(from: String, to := PATH) -> bool:
	if FileAccess.file_exists(to) or not FileAccess.file_exists(from):
		return false
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK
