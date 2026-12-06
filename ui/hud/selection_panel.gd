class_name SelectionPanel
extends PanelContainer
## Bottom-centre panel: control groups (F1–F8; click to recall, Ctrl+click
## to assign), the selected units (icon + health; click to select only that
## unit, Shift+click to drop it) and the order hotkeys.

## Most unit icons shown; the rest are summarised as "+N".
const MAX_ICONS := 24
## Icons per row.
const COLUMNS := 12

## One button per control group.
var _group_buttons: Array[Button] = []
## Header: selection count and command-mode indicator.
var _header: Label
## Grid of UnitIcons.
var _icons: GridContainer
## "+N more" / hint line.
var _footer: Label


func _ready() -> void:
	add_to_group(Hud.BLOCKING_GROUP)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var groups := HBoxContainer.new()
	column.add_child(groups)
	for number in range(1, SelectionManager.GROUP_COUNT + 1):
		var button := HudTheme.button("F%d" % number)
		button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		button.custom_minimum_size = Vector2(52, 0)
		button.pressed.connect(_on_group_pressed.bind(number))
		groups.add_child(button)
		_group_buttons.append(button)
	_header = HudTheme.label("", true)
	column.add_child(_header)
	_icons = GridContainer.new()
	_icons.columns = COLUMNS
	column.add_child(_icons)
	_footer = HudTheme.label("", true, HudTheme.DIM_COLOR)
	column.add_child(_footer)
	_bind_selection.call_deferred()


func _bind_selection() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.selection_changed.connect(func(_s): _rebuild_icons())
	_rebuild_icons()


func _process(_delta: float) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	for i in _group_buttons.size():
		var members := selection.get_group(i + 1).size()
		_group_buttons[i].text = "F%d  %d" % [i + 1, members] if members > 0 else "F%d" % (i + 1)
		_group_buttons[i].modulate.a = 1.0 if members > 0 else 0.45
	var count := selection.get_selected().size()
	var mode := "   [COMMAND MODE: click/drag select · RMB order]" if Input.is_action_pressed("command_mode") else ""
	_header.text = ("SELECTED %d" % count if count > 0 else "NO SELECTION") + mode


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
	if units.is_empty():
		_footer.text = "Q select nearby  ·  Ctrl+click/drag select  ·  F1–F8 groups"
	else:
		var more := "+%d more   " % (units.size() - MAX_ICONS) if units.size() > MAX_ICONS else ""
		_footer.text = more + "E move/attack   F follow   H hold   G return   Esc clear"


func _on_group_pressed(number: int) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	if Input.is_action_pressed("command_mode"):
		selection.assign_group(number)
	else:
		selection.recall_group(number)
