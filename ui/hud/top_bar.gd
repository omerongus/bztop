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
	add_theme_stylebox_override("panel", HudTheme._box(HudTheme.PANEL_COLOR, Color(0, 0, 0, 0), 3.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	add_child(row)
	_scrap = HudTheme.label("", false, Color(0.95, 0.85, 0.5))
	_field = HudTheme.label("", false, HudTheme.DIM_COLOR)
	_time = HudTheme.label()
	_units = HudTheme.label()
	_speed = HudTheme.label("", false, HudTheme.WARNING)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in [_scrap, _field, _units, spacer, _speed, _time]:
		row.add_child(child)


func _process(_delta: float) -> void:
	var tree := get_tree()
	var team := Hud.player_team(tree)
	var economy := Economy.of(tree)
	_scrap.text = "SCRAP  %d" % economy.get_scrap(team) if economy else ""
	var on_map := 0
	for node in tree.get_nodes_in_group(ScrapPickup.GROUP):
		on_map += (node as ScrapPickup).value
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
