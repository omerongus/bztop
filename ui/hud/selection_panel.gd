class_name SelectionPanel
extends PanelContainer
## Bottom-centre panel for commanding, three lines at most:
## - army roster, by class: a button per class (ATTACK, DEFENSE, BUILD; see
##   UnitStats.Role) that selects the whole class, then one chip per unit
##   type of that class (icon and count) that selects that type; anywhere on
##   the map (Shift adds) - remote selection. Buildings get chips only,
## - control groups F1–F8 (only the used ones; click to recall, Ctrl+click
##   on any to assign),
## - the selected units as one tile per unit, or per type when there are too
##   many for the width (click = keep only that tile's units, Shift+click =
##   drop them), and a one-line hint of the order hotkeys.
## Only its buttons and icons catch the mouse; the background lets shots through.

## Gap (px) between the unit tiles.
const TILE_GAP := 3.0
## Width (px) of one roster chip, its gap included (the chip is ~40 px).
const CHIP_WIDTH := 44.0
## Width (px) one class button takes in the roster, its gap included.
const CLASS_WIDTH := 80.0
## Gap (px) before each roster section after the first.
const SECTION_GAP := 6
## Class buttons' labels; a role missing here (BASE) gets none.
const ROLE_LABELS := {
	UnitStats.Role.ATTACK: "ATTACK",
	UnitStats.Role.DEFENSE: "DEFENSE",
	UnitStats.Role.CONSTRUCTION: "BUILD",
}
## Class buttons' tooltips.
const ROLE_TIPS := {
	UnitStats.Role.ATTACK: "Attack units",
	UnitStats.Role.DEFENSE: "Defense: Sentries, Gun Towers",
	UnitStats.Role.CONSTRUCTION: "Construction: Harvesters, Constructors",
}
## Width (px) of the roster chip icons.
const CHIP_ICON_WIDTH := 20
## Narrowest and widest hint line (px).
const FOOTER_MIN_WIDTH := 200.0
const FOOTER_MAX_WIDTH := 640.0
## Width (px) the layout keeps free around the hint line.
const FOOTER_RESERVE := 20.0
## Width (px) the tile row keeps free around its tiles.
const TILE_ROW_RESERVE := 16.0

## Row of per-type chips (rebuilt when the army composition changes).
var _roster: HBoxContainer
## One button per control group (hidden while empty, unless Ctrl is held).
var _group_buttons: Array[Button] = []
## Row of UnitIcon tiles for the selection.
var _icons: HBoxContainer
## Tile columns the tile row was built for (rebuilt when they change).
var _icon_columns := 0
## Width (px) the layout allows for the panel, from set_max_width().
var _max_width := FOOTER_MAX_WIDTH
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
		button.tooltip_text = KeyBindings.fill("Click: recall group  ·  {command_mode}+click: assign selection")
		button.pressed.connect(_on_group_pressed.bind(number))
		top.add_child(button)
		_group_buttons.append(button)
	_icons = HBoxContainer.new()
	_icons.add_theme_constant_override("separation", int(TILE_GAP))
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_icons)
	_footer = HudTheme.label("", true, HudTheme.DIM_COLOR)
	_footer.autowrap_mode = TextServer.AUTOWRAP_OFF
	_footer.clip_text = true
	_footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_footer)
	_bind_selection.call_deferred()


## Tiles per row that fit `width` px: each tile is UnitIcon.SIZE wide.
static func columns_for(width: float) -> int:
	return maxi(1, floori((width + TILE_GAP) / (UnitIcon.SIZE.x + TILE_GAP)))


## Splits `units` into the tiles shown for them, at most `columns` of them.
## Each tile is an Array of units: one tile per unit when they fit, else one
## per unit type (first-seen order), and any types beyond `columns` share the
## last tile. Units without `stats` are skipped. Pure: needs no tree.
static func tiles_for(units: Array, columns: int) -> Array:
	var known: Array = units.filter(func(u): return u.get("stats") != null)
	var cols := maxi(columns, 1)
	var tiles: Array = []
	if known.size() <= cols:
		for unit in known:
			tiles.append([unit])
		return tiles
	var groups := {}  # UnitStats -> units of that type
	for unit in known:
		var stats = unit.get("stats")
		if not groups.has(stats):
			groups[stats] = []
		groups[stats].append(unit)
	for stats in groups.keys():
		var members: Array = groups[stats]
		if tiles.size() < cols:
			tiles.append(members)
		else:
			tiles.back().append_array(members)
	return tiles


func _bind_selection() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.selection_changed.connect(func(_s): _rebuild_icons())
	_rebuild_icons()


## Sets the width the layout allows (Hud layout): the hint line wraps nothing
## and is trimmed to fit; the tile row and roster adapt to it.
func set_max_width(width: float) -> void:
	var target := clampf(width - FOOTER_RESERVE, FOOTER_MIN_WIDTH, FOOTER_MAX_WIDTH)
	if is_equal_approx(_max_width, target):
		return
	_max_width = target
	_fit_footer()
	if columns_for(_max_width - TILE_ROW_RESERVE) != _icon_columns:
		_rebuild_icons()


func _process(_delta: float) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	var assigning := Input.is_action_pressed("command_mode")
	var groups_shown := 0
	for i in _group_buttons.size():
		var members := selection.get_group(i + 1).size()
		_group_buttons[i].text = "F%d·%d" % [i + 1, members] if members > 0 else "F%d" % (i + 1)
		_group_buttons[i].visible = members > 0 or assigning
		groups_shown += int(_group_buttons[i].visible)
	# The chips share the top row with the group buttons.
	_update_roster(selection, floori(_max_width / CHIP_WIDTH) - groups_shown)
	var count := selection.get_selected().size()
	if count == 0:
		_footer.text = KeyBindings.fill("{select_near} select near you · click a class or type · {command_mode}+drag · {order_here} order")
	else:
		var more := ""
		if count == 1:
			var only := selection.get_selected()[0] as Unit
			if only:
				more = " (%s)" % only.stats.display_name
		var input := CommandInput.of(get_tree())
		var mode := MoveMode.label(input.move_mode) if input else "?"
		var buildings := selection.get_selected().any(func(n): return n is MobileBuilding)
		var hold := "{order_hold} deploy" if buildings else "{order_hold} hold"
		_footer.text = KeyBindings.fill("%d selected%s · {order_here} order · {move_mode_toggle} %s · {order_follow} follow · %s · {order_return} home"
			% [count, more, mode, hold])
	_fit_footer()


## Sizes the hint line to its text, at most _max_width (then it is trimmed),
## so the panel is no wider than what it shows.
func _fit_footer() -> void:
	var font := _footer.get_theme_font("font")
	var font_size := _footer.get_theme_font_size("font_size")
	var width := minf(_max_width, ceilf(font.get_string_size(_footer.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x))
	if not is_equal_approx(_footer.custom_minimum_size.x, width):
		_footer.custom_minimum_size.x = width
		var bottom := offset_bottom
		reset_size()  # keeps the top edge: put the bottom back (the bar sits on the screen's bottom edge)
		offset_top += bottom - offset_bottom
		offset_bottom = bottom


## Splits the army into the roster's sections: one per role that has units,
## in Role order, each {role, count, types} with its types sorted by name.
## `counts`: UnitStats -> how many units of that type. Pure: needs no tree.
static func roster_sections(counts: Dictionary) -> Array:
	var sections: Array = []
	for role in UnitStats.Role.values():
		var types: Array = counts.keys().filter(func(t: UnitStats): return t.role == role)
		if types.is_empty():
			continue
		types.sort_custom(func(a: UnitStats, b: UnitStats): return a.display_name < b.display_name)
		var total := 0
		for stats in types:
			total += counts[stats]
		sections.append({role = role, count = total, types = types})
	return sections


## How many type chips each section gets out of `room`: one each in turn,
## so every class shows some of its types. `sizes`: types per section.
## Pure: needs no tree.
static func chip_quota(sizes: Array, room: int) -> Array:
	var quota: Array = sizes.map(func(_n): return 0)
	var left := room
	var given := true
	while left > 0 and given:
		given = false
		for i in sizes.size():
			if left > 0 and quota[i] < sizes[i]:
				quota[i] += 1
				left -= 1
				given = true
	return quota


## Rebuilds the roster when the army changes: per section, its class button
## then its type chips. The row has room for `max_chips` chips, shared out
## by chip_quota(); class buttons always show (they select every unit of
## the class), and types that don't fit are summed into a "+N" label after
## their section.
func _update_roster(selection: SelectionManager, max_chips: int) -> void:
	var counts := {}  # UnitStats -> count
	var samples := {}  # UnitStats -> one unit of that type
	for node in selection.commandable_units():
		var unit := node as Unit
		if unit:
			counts[unit.stats] = counts.get(unit.stats, 0) + 1
			samples[unit.stats] = unit
	var sections := roster_sections(counts)
	var buttons := sections.filter(func(s): return ROLE_LABELS.has(s.role)).size()
	var room := maxi(max_chips - ceili(buttons * CLASS_WIDTH / CHIP_WIDTH), 0)
	var key := "%d#" % room
	for section in sections:
		key += "|".join(section.types.map(func(t: UnitStats): return "%s:%d" % [t.display_name, counts[t]])) + "/"
	if key == _roster_key:
		return
	_roster_key = key
	for child in _roster.get_children():
		_roster.remove_child(child)  # gone now, not at the end of the frame
		child.queue_free()
	var quota := chip_quota(sections.map(func(s): return s.types.size()), room)
	for index in sections.size():
		var section: Dictionary = sections[index]
		if _roster.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(SECTION_GAP, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_roster.add_child(gap)
		if ROLE_LABELS.has(section.role):
			_roster.add_child(_class_button(section.role, section.count))
		var hidden := 0
		for i in section.types.size():
			var stats: UnitStats = section.types[i]
			if i < quota[index]:
				_roster.add_child(_type_chip(stats, counts[stats], samples[stats]))
			else:
				hidden += counts[stats]
		if hidden > 0:
			_roster.add_child(HudTheme.label("+%d" % hidden, true, HudTheme.DIM_COLOR))


## The button that selects every unit of class `role` (`count` of them).
func _class_button(role: UnitStats.Role, count: int) -> Button:
	var button := HudTheme.button("%s %d" % [ROLE_LABELS[role], count])
	button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
	button.add_theme_color_override("font_color", HudTheme.ACCENT)
	button.tooltip_text = "%s ×%d · click: select all (Shift adds)" % [ROLE_TIPS[role], count]
	button.pressed.connect(_select_role.bind(role))
	return button


## The chip that selects every unit of type `stats` (`count` of them;
## `sample` is one of them, for the icon).
func _type_chip(stats: UnitStats, count: int, sample: Unit) -> Button:
	var chip := HudTheme.button("%d" % count)
	chip.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
	chip.tooltip_text = "%s ×%d · click: select all (Shift adds)" % [stats.display_name, count]
	var icon := SpriteCatalog.unit_icon(SpriteCatalog.key_of(sample))
	if icon:
		chip.icon = icon
		chip.expand_icon = false
		chip.add_theme_constant_override("icon_max_width", CHIP_ICON_WIDTH)
	else:
		chip.text = "%s %d" % [stats.short_name, count]
	chip.pressed.connect(_select_type.bind(stats))
	return chip


func _select_type(stats: UnitStats) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.select_where(func(n): return (n as Unit).stats == stats, Input.is_key_pressed(KEY_SHIFT))


func _select_role(role: UnitStats.Role) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.select_where(func(n): return (n as Unit).stats.role == role, Input.is_key_pressed(KEY_SHIFT))


## Rebuilds the tiles for the selection, as many per row as the width allows.
func _rebuild_icons() -> void:
	for child in _icons.get_children():
		child.queue_free()
	var selection := SelectionManager.of(get_tree())
	var units: Array = selection.get_selected() if selection else []
	_icon_columns = columns_for(_max_width - TILE_ROW_RESERVE)
	for tile in tiles_for(units, _icon_columns):
		var icon := UnitIcon.new()
		icon.unit = tile[0] as Unit
		if tile.size() > 1:
			icon.units = tile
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
