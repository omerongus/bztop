@tool
extends McpTestSuite
## SettingsStore: settings survive a save and load.

const TEST_PATH := "user://test_settings.cfg"


func suite_name() -> String:
	return "settings"


func test_settings_survive_save_and_load() -> void:
	var before := GameRules.fog_of_war()
	var before_difficulty := GameRules.difficulty()
	GameRules.set_fog_of_war(not before)
	GameRules.set_difficulty(2)
	assert_eq(SettingsStore.save(TEST_PATH), OK)
	GameRules.set_fog_of_war(before)
	GameRules.set_difficulty(0)
	assert_eq(SettingsStore.load_saved(TEST_PATH), OK)
	assert_eq(GameRules.fog_of_war(), not before)
	assert_eq(GameRules.difficulty(), 2)
	GameRules.set_fog_of_war(before)
	GameRules.set_difficulty(before_difficulty)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_missing_file_changes_nothing() -> void:
	var before := GameRules.fog_of_war()
	assert_ne(SettingsStore.load_saved("user://does_not_exist.cfg"), OK)
	assert_eq(GameRules.fog_of_war(), before)


func test_every_menu_setting_is_saved() -> void:
	for key in [GameRules.FOG_OF_WAR, GameRules.DIFFICULTY, AudioDirector.SETTING, Hud.SCALE_SETTING, MapCatalog.SETTING, TutorialCatalog.SETTING_DONE]:
		assert_true(SettingsStore.keys().has(key), key)
