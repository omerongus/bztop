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
	for key in [GameRules.FOG_OF_WAR, GameRules.DIFFICULTY, AudioDirector.SETTING, AudioDirector.VOLUME_SETTING, Hud.OPACITY_SETTING, GameSpeed.STRATEGY, GameSpeed.SIEGE, Hud.SCALE_SETTING, WebGrab.SETTING, MapCatalog.SETTING, TutorialCatalog.SETTING_DONE]:
		assert_true(SettingsStore.keys().has(key), key)


func test_migrate_copies_the_old_file_once() -> void:
	const LEGACY := "user://test_legacy.cfg"
	const MIGRATED := "user://test_migrated.cfg"
	var legacy := ConfigFile.new()
	legacy.set_value(SettingsStore.SECTION, "x", 7)
	assert_eq(legacy.save(LEGACY), OK)
	if FileAccess.file_exists(MIGRATED):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MIGRATED))
	assert_true(SettingsStore.migrate(LEGACY, MIGRATED))
	var migrated := ConfigFile.new()
	assert_eq(migrated.load(MIGRATED), OK)
	assert_eq(migrated.get_value(SettingsStore.SECTION, "x"), 7)
	# The old file changes, but the migrated copy must not be overwritten.
	legacy.set_value(SettingsStore.SECTION, "x", 9)
	assert_eq(legacy.save(LEGACY), OK)
	assert_false(SettingsStore.migrate(LEGACY, MIGRATED))
	assert_eq(migrated.load(MIGRATED), OK)
	assert_eq(migrated.get_value(SettingsStore.SECTION, "x"), 7)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MIGRATED))


func test_migrate_without_old_file_does_nothing() -> void:
	assert_false(SettingsStore.migrate("user://no_such_legacy.cfg", "user://test_migrated2.cfg"))
	assert_false(FileAccess.file_exists("user://test_migrated2.cfg"))


func test_legacy_path_is_a_sibling_folder() -> void:
	assert_eq(SettingsStore.legacy_path().get_base_dir().get_file(), "SCRAPFRONT")
	assert_eq(SettingsStore.legacy_path().get_file(), "settings.cfg")
	assert_eq(SettingsStore.legacy_path().get_base_dir().get_base_dir(), OS.get_user_data_dir().get_base_dir())
