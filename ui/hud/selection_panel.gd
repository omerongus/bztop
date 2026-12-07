class_name SelectionPanel
extends PanelContainer
## Bottom-centre panel for commanding:
## - army roster: one button per unit type you own, with a count; click to
##   select all of that type anywhere on the map (Shift adds) — remote selection,
## - control groups F1–F8 (only the used ones; click to recall, Ctrl+click
##   on any to assign),
## - the selected units (icon + health; click = keep only that unit,
##   Shift+click = drop it) and the order hotkeys.
## Only its buttons and icons catch the mouse; the background lets shots through.

## Most unit icons shown; the rest are summarised as "+N".
const MAX_ICONS := 32
## Icons per row.
const COLUMNS := 16

## Row of per-type buttons (rebuilt when the army composition changes).
var _roster: HBoxContainer
## One button per control group (hidden while empty, unless Ctrl is held).
var _group_buttons: Array[Button] = []
## Grid of UnitIcons.
var _icons: GridContainer
## Selection count and order hints.
var _footer: Label
## Army composition the roster was built for ("Light Tank:3|..."), to rebuild only on change.
var _roster_key := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	_roster = HBoxContainer.new()
	_roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_roster)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(12, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	for number in range(1, SelectionManager.GROUP_COUNT + 1):
		var button := HudTheme.button("F%d" % number)
		button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		button.tooltip_text = "Click: recall group  ·  Ctrl+click: assign selection"
		button.pressed.connect(_on_group_pressed.bind(number))
		top.add_child(button)
		_group_buttons.append(button)
	_icons = GridContainer.new()
	_icons.columns = COLUMNS
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_icons)
	_footer = HudTheme.label("", true, HudTheme.DIM_COLOR)
	column.add_child(_footer)
	_bind_selection.call_deferred()


## Wraps the hint line to fit in `width` px (Hud layout).
func set_max_width(width: float) -> void:
	var target := clampf(width - 20.0, 220.0, 640.0)
	if not is_equal_approx(_footer.custom_minimum_size.x, target):
		_footer.custom_minimum_size.x = target
		_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reset_size()


func _bind_selection() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.selection_changed.connect(func(_s): _rebuild_icons())
	_rebuild_icons()


func _process(_delta: float) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	_update_roster(selection)
	var assigning := Input.is_action_pressed("command_mode")
	for i in _group_buttons.size():
		var members := selection.get_group(i + 1).size()
		_group_buttons[i].text = "F%d·%d" % [i + 1, members] if members > 0 else "F%d" % (i + 1)
		_group_buttons[i].visible = members > 0 or assigning
	var count := selection.get_selected().size()
	if count == 0:
		_footer.text = "Q select your units near you (never your own tank) · click a type above · Ctrl+drag · then E"
	else:
		var more := "  (+%d)" % (count - MAX_ICONS) if count > MAX_ICONS else ""
		if count == 1:
			var only := selection.get_selected()[0] as Unit
			if only:
				more = " (%s)" % only.stats.display_name
		var input := CommandInput.of(get_tree())
		var mode := MoveMode.label(input.move_mode) if input else "?"
		var buildings := selection.get_selected().any(func(n): return n is MobileBuilding)
		var hold := "H hold / deploy" if buildings else "H hold"
		_footer.text = "%d selected%s · E move/attack · V mode: %s (Alt: other) · F follow · %s · G return · Esc clear" \
			% [count, more, mode, hold]


## Rebuilds the per-type buttons when the army changes.
func _update_roster(selection: SelectionManager) -> void:
	var counts := {}  # UnitStats -> count
	for node in selection.commandable_units():
		var unit := node as Unit
		if unit:
			counts[unit.stats] = counts.get(unit.stats, 0) + 1
	var types := counts.keys()
	types.sort_custom(func(a: UnitStats, b: UnitStats): return a.display_name < b.display_name)
	var key := "|".join(types.map(func(t: UnitStats): return "%s:%d" % [t.display_name, counts[t]]))
	if key == _roster_key:
		return
	_roster_key = key
	for child in _roster.get_children():
		child.queue_free()
	for stats in types:
		var button := HudTheme.button("%s ×%d" % [stats.display_name, counts[stats]])
		button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		button.tooltip_text = "Select all %ss (Shift adds)" % stats.display_name
		button.pressed.connect(_select_type.bind(stats))
		_roster.add_child(button)


func _select_type(stats: UnitStats) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.select_where(func(n): return (n as Unit).stats == stats, Input.is_key_pressed(KEY_SHIFT))


func _rebuild_icons() -> void:
	for child in _icons.get_children():
		child.queue_free()
	var selection := SelectionManager.of(get_tree())
	var units: Array = selection.get_selected() if selection else []
	for i in mini(units.size(), MAX_ICONS):
		var icon := UnitIcon.new()
		icon.unit = units[i] as Unit
		_icons.add_child(icon)
	_icons.visible = not units.is_empty()


func _on_group_pressed(number: int) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	if Input.is_action_pressed("command_mode"):
		selection.assign_group(number)
	else:
		selection.recall_group(number)
