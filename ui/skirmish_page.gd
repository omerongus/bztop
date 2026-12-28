class_name SkirmishPage
extends VBoxContainer
## Main menu page that sets up a skirmish: the map, the rules (RulesPanel),
## your colour, and START. Everything is remembered for the next time.

var _maps: Array[Button] = []
var _rules := RulesPanel.new()
## Takes the keyboard focus when the page opens.
var start: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var goal := HudTheme.label("Destroy the enemy Foundry. Scrap is finite: hold the fields.")
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(goal)
	var row := RulesPanel.two_columns(self)
	for map in MapCatalog.MAPS:
		var button := MenuPanel.add_button(row, "", func():
			ProjectSettings.set_setting(MapCatalog.SETTING, map.path)
			SettingsStore.save()
			_refresh())
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_maps.append(button)
	_rules.endless_speed = false
	add_child(_rules)
	add_child(ColorPickerRow.new())
	start = MenuPanel.add_button(self, "> START MATCH", func():
		get_tree().change_scene_to_file(MapCatalog.selected().path))
	start.add_theme_font_size_override("font_size", 22)
	visibility_changed.connect(func():
		if is_visible_in_tree():
			_rules.refresh())
	_refresh()


func _refresh() -> void:
	var chosen := MapCatalog.index_of(MapCatalog.selected().path)
	for i in _maps.size():
		_maps[i].text = "%s %s" % ["[x]" if i == chosen else "[ ]", MapCatalog.label(MapCatalog.MAPS[i])]
