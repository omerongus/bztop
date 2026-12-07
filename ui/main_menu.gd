class_name MainMenu
extends Control
## The start screen: title, Play (the chosen map), the tutorial missions, online 1v1 (OnlinePanel), map choice, the settings
## (SettingsPanel) and Quit. Built in code with the HUD theme, in the
## retro-military style: dark field, phosphor title, amber subtitle.

## This menu's scene (the project's main scene; menus return here).
const SCENE := "res://ui/main_menu.tscn"

var _map_button: Button
var _map_info: Label
## The tutorial missions (shown with the TUTORIAL button).
var _tutorial_list: VBoxContainer


func _ready() -> void:
	SettingsStore.load_saved()
	get_tree().paused = false
	theme = HudTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.03, 0.04, 0.035)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size = Vector2(380, 0)
	center.add_child(column)
	var title := HudTheme.label("SCRAPFRONT", false, HudTheme.PHOSPHOR)
	title.add_theme_font_size_override("font_size", 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var subtitle := HudTheme.label("HOVERTANK COMMAND  ·  SCRAP IS WAR", true, HudTheme.ACCENT)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	column.add_child(gap)
	var play := MenuPanel.add_button(column, "PLAY", _play)
	play.add_theme_font_size_override("font_size", 22)
	var tutorial := MenuPanel.add_button(column, "TUTORIAL", func(): _tutorial_list.visible = not _tutorial_list.visible)
	tutorial.add_theme_font_size_override("font_size", 18)
	_tutorial_list = VBoxContainer.new()
	_tutorial_list.add_theme_constant_override("separation", 6)
	_tutorial_list.visible = TutorialCatalog.completed() < TutorialCatalog.MISSIONS.size()
	column.add_child(_tutorial_list)
	for i in TutorialCatalog.MISSIONS.size():
		var index := i
		var done := i < TutorialCatalog.completed()
		var label := "  %d. %s%s" % [i + 1, TutorialCatalog.mission(i).title, "   [done]" if done else ""]
		var button := MenuPanel.add_button(_tutorial_list, label, func(): TutorialCatalog.start(get_tree(), index))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if done:
			button.add_theme_color_override("font_color", HudTheme.DIM_COLOR)
	var online_panel := OnlinePanel.new()
	add_child(online_panel)
	var online := MenuPanel.add_button(column, "ONLINE 1v1", online_panel.open)
	online.add_theme_font_size_override("font_size", 18)
	_map_button = MenuPanel.add_button(column, "", _next_map)
	_map_info = HudTheme.label("", true, HudTheme.DIM_COLOR)
	_map_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_map_info)
	column.add_child(SettingsPanel.new())
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 12)
	column.add_child(gap2)
	MenuPanel.add_button(column, "Quit", func(): get_tree().quit())
	_refresh()
	play.grab_focus()
	NetAutoconnect.start_from_args(get_tree())  # test helper: --net-host= / --net-join=


func _play() -> void:
	get_tree().change_scene_to_file(MapCatalog.selected().path)


func _next_map() -> void:
	ProjectSettings.set_setting(MapCatalog.SETTING, MapCatalog.next_after(MapCatalog.selected().path).path)
	SettingsStore.save()
	_refresh()


func _refresh() -> void:
	var map := MapCatalog.selected()
	_map_button.text = "Map: %s" % MapCatalog.label(map)
	_map_info.text = "click to switch map"
