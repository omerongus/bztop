class_name TopBar
extends PanelContainer
## Thin bar across the top: scrap, scrap left on the map, match time, unit count, game speed.

## Team scrap.
var _scrap: Label
## Scrap still lying on the map (fields and wrecks).
var _field: Label
## Match clock.
var _time: Label
## Own unit count.
var _units: Label
## Game speed (shown only when not x1).
var _speed: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color(HudTheme.METAL_DARK, 0.94)
	strip.border_color = HudTheme.METAL_LIGHT
	strip.border_width_bottom = 2
	strip.content_margin_left = 10.0
	strip.content_margin_right = 10.0
	strip.content_margin_top = 2.0
	strip.content_margin_bottom = 3.0
	add_theme_stylebox_override("panel", strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_scrap = HudTheme.label("", false, HudTheme.ACCENT)
	_field = HudTheme.label("", false, HudTheme.DIM_COLOR)
	_time = HudTheme.label()
	_units = HudTheme.label()
	_speed = HudTheme.label("", false, HudTheme.WARNING)
	var help := HudTheme.label("L  LOG    ?  CONTROLS", true, HudTheme.DIM_COLOR)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in [_scrap, _divider(), _field, _divider(), _units, spacer, _speed, help, _divider(), _time]:
		row.add_child(child)


## A slanted separator between readouts.
func _divider() -> Label:
	return HudTheme.label("//", true, Color(HudTheme.METAL_LIGHT, 0.9))


func _process(_delta: float) -> void:
	var tree := get_tree()
	var team := Hud.player_team(tree)
	var economy := Economy.of(tree)
	_scrap.text = "SCRAP  %d" % economy.get_scrap(team) if economy else ""
	var on_map := ScrapPickup.total_on_map(tree)
	_field.text = "ON MAP  %d" % on_map
	_field.add_theme_color_override("font_color", HudTheme.WARNING if on_map < 100 else HudTheme.DIM_COLOR)
	var count := 0
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		if (node as Unit).team == team:
			count += 1
	_units.text = "UNITS  %d" % count
	var match_controller := MatchController.of(tree)
	var elapsed := int(match_controller.elapsed) if match_controller else 0
	_time.text = "%d:%02d" % [elapsed / 60, elapsed % 60]
	_speed.text = "SPEED x%d" % int(Engine.time_scale) if Engine.time_scale != 1.0 else ""
