class_name ColorPickerRow
extends HBoxContainer
## The player's team colour: a button that steps through the presets, a hue
## slider for anything else, and a tank painted in the pick.

var _button: Button
var _hue := HSlider.new()
var _preview := TextureRect.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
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
	add_child(_preview)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(column)
	_button = MenuPanel.add_button(column, "", func():
		var next := (TeamPalette.choice_index(Team.player_color()) + 1) % TeamPalette.CHOICES.size()
		_pick(TeamPalette.CHOICES[next].color))
	_button.tooltip_text = "Your team's paint. The other side gets a colour that stands out."
	_hue.max_value = 1.0
	_hue.step = 0.005
	_hue.tooltip_text = "Any hue"
	_hue.value_changed.connect(func(hue: float): _pick(TeamPalette.hue_color(hue)))
	column.add_child(_hue)
	refresh()


func _pick(color: Color) -> void:
	Team.set_player_color(color, get_tree())
	SettingsStore.save()
	refresh()


func refresh() -> void:
	if _button == null:
		return
	var color := Team.player_color()
	var index := TeamPalette.choice_index(color)
	_button.text = "Team colour: %s" % (TeamPalette.CHOICES[index].name if index >= 0 else "Custom")
	_hue.set_value_no_signal(color.h)
	_preview.material = SpriteCatalog.paint_material(color)
