class_name BuildPanel
extends PanelContainer
## Top-right panel for the player's production buildings (Foundry, Factory):
## the team's scrap first (what every button below spends; a gain or a spend
## shows beside it for a moment), a tab per building (Tab cycles; selecting one of them alone switches to
## it), its health, one compact button per buildable (hotkey, name, cost;
## build time in the tooltip; disabled when unaffordable, locked by the tech
## tree or the queue is full) and the queue (click an order to cancel it with
## a full refund). B collapses it to health + queue. While a Constructor is
## selected, a row of number buttons (one per buildable) replaces the list.
## Also handles the build hotkeys (1..N), X (cancel last) and R (rally point
## at the cursor) for the building shown, so they work from anywhere on the map.

## Seconds a feedback message stays visible.
const MESSAGE_TIME := 1.5
## Font size of the scrap readout.
const SCRAP_FONT_SIZE := 16
## Seconds a scrap change ("+20") stays beside the readout.
const SCRAP_DELTA_TIME := 1.5
## Width (px) of the cost label at the right of each build button.
const COST_WIDTH := 30.0

## The team's scrap.
var _scrap: Label
## The last scrap change, shown beside the readout for a moment.
var _scrap_delta: Label
## Scrap last frame (-1: not read yet).
var _last_scrap := -1
## Seconds left for the scrap change.
var _scrap_delta_timer := 0.0
## Building health.
var _health := StatBar.new("FOUNDRY", Color(0.4, 0.9, 0.5))
## One tab button per player building (hidden while there is only one).
var _tabs: HBoxContainer
## Buildings the tabs were built for.
var _tab_buildings: Array[MobileBuilding] = []
## Building chosen by the player (Tab / tab click / selecting it).
var _chosen: MobileBuilding
## Shown while the building isn't deployed (it builds nothing then).
var _status: Label
## One button per buildable, in the Foundry's order.
var _buttons: Array[Button] = []
## Column holding the build buttons.
var _build_column: VBoxContainer
## Row of one small button per buildable, shown while Constructors are selected.
var _quick_row: HBoxContainer
## Quick buttons, in the same order as _buttons.
var _quick_buttons: Array[Button] = []
## Row of queued orders.
var _queue_row: HFlowContainer
## Feedback line ("Not enough scrap"...).
var _message: Label
## Seconds left for the message.
var _message_timer := 0.0
## Building the panel was built for (rebuilt when it changes).
var _foundry: MobileBuilding
## Structure buttons, shown while Constructors are selected.
var _construct_column: VBoxContainer
## Builder the structure buttons were built for.
var _builder: Builder
## The selected Constructor's job status.
var _job_label: Label
## True when B hid the Foundry's build list (it stays hidden until B again).
var _list_hidden := false
## Keys of the structure buttons, in order (actions construct_1 .. construct_4).
const CONSTRUCT_KEYS := ["Z", "C", "T", "U"]
## Start of the Constructor section's header line (the job follows it).
const CONSTRUCTOR_TITLE := "CONSTRUCTOR · "


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # only the buttons catch clicks
	custom_minimum_size = Vector2(170, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_child(HudHeader.new("PRODUCTION"))
	var scrap_row := HBoxContainer.new()
	scrap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(scrap_row)
	_scrap = HudTheme.label("", false, HudTheme.ACCENT)
	_scrap.add_theme_font_size_override("font_size", SCRAP_FONT_SIZE)
	scrap_row.add_child(_scrap)
	_scrap_delta = HudTheme.label("", true)
	_scrap_delta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scrap_row.add_child(_scrap_delta)
	_tabs = HBoxContainer.new()
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_tabs)
	column.add_child(_health)
	_status = HudTheme.label("", true, HudTheme.WARNING)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(160, 0)
	column.add_child(_status)
	_build_column = VBoxContainer.new()
	_build_column.add_theme_constant_override("separation", 2)
	_build_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_build_column)
	_quick_row = HBoxContainer.new()
	_quick_row.add_theme_constant_override("separation", 2)
	_quick_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_quick_row)
	_queue_row = HFlowContainer.new()
	_queue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_queue_row)
	_construct_column = VBoxContainer.new()
	_construct_column.add_theme_constant_override("separation", 2)
	_construct_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_construct_column)
	_message = HudTheme.label("", true, HudTheme.WARNING)
	column.add_child(_message)
	var hint := HudTheme.label(KeyBindings.fill("{build_cancel} cancel · {set_rally} rally · {cycle_producer} next"), true, HudTheme.DIM_COLOR)
	column.add_child(hint)
	_bind_selection.call_deferred()


func _bind_selection() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		selection.selection_changed.connect(_on_selection_changed)


## Selecting one of your buildings alone shows its menu.
func _on_selection_changed(_selected) -> void:
	var selection := SelectionManager.of(get_tree())
	var picked := selection.get_selected() if selection else []
	if picked.size() == 1 and picked[0] is MobileBuilding and _player_buildings().has(picked[0]):
		_chosen = picked[0]


func _unhandled_input(event: InputEvent) -> void:
	var foundry := _player_foundry()
	if foundry == null:
		return
	if event.is_action_pressed("cycle_producer"):
		var buildings := _player_buildings()
		if buildings.size() > 1:
			_chosen = buildings[(buildings.find(foundry) + 1) % buildings.size()]
		get_viewport().set_input_as_handled()  # no UI focus change
	elif event.is_action_pressed("toggle_build_menu"):
		_list_hidden = not _list_hidden
	elif event.is_action_pressed("set_rally"):
		var view := WorldView.of(get_tree())
		if view:
			foundry.set_rally_point(view.mouse_ground())
			_say("Rally point set", false)
	elif event.is_action_pressed("build_cancel"):
		var item: BuildableData = foundry.cancel_build()
		_say("Cancelled %s (+%d)" % [item.display_name, item.cost] if item else "Nothing to cancel", item == null)
	else:
		for i in foundry.buildables.size():
			if InputMap.has_action("build_%d" % (i + 1)) and event.is_action_pressed("build_%d" % (i + 1)):
				_build(i)
				return


func _process(delta: float) -> void:
	_message_timer -= delta
	_message.visible = _message_timer > 0.0
	var foundry := _player_foundry()
	visible = foundry != null
	if foundry == null:
		return
	if foundry != _foundry:
		_bind(foundry)
	_update_tabs(foundry)
	_update_constructor_buttons()
	_build_column.visible = not _list_hidden and not _construct_column.visible
	_quick_row.visible = not _list_hidden and _construct_column.visible
	_health.set_values(foundry.health.current, foundry.health.max_health)
	_status.text = status_text(foundry)
	_status.visible = _status.text != ""
	var economy := Economy.of(get_tree())
	_update_scrap(economy.get_scrap(foundry.team) if economy else 0, delta)
	var full := foundry.production.items.size() >= foundry.production.max_size
	for i in _buttons.size():
		var item := foundry.buildables[i]
		var missing := TechTree.locked_by(get_tree(), foundry.team, item)
		var affordable := economy != null and economy.can_afford(foundry.team, item.cost)
		var forbidden := TutorialDirector.forbids(get_tree(), foundry.team, item)
		_buttons[i].disabled = full or missing != null or forbidden or not affordable
		var reason := ""
		if forbidden:
			reason = "  · later"
		elif missing:
			reason = "  · needs %s" % missing.display_name
		elif not affordable:
			var have := economy.get_scrap(foundry.team) if economy else 0
			reason = "  · need %d more" % (item.cost - have)
		elif full:
			reason = "  · queue full"
		_buttons[i].text = "%d  %s%s" % [i + 1, item.display_name, reason]
		_quick_buttons[i].disabled = _buttons[i].disabled
		_quick_buttons[i].tooltip_text = "%s: %d scrap%s" % [item.display_name, item.cost, reason]
	if _queue_row.get_child_count() > 0 and foundry.production.current():
		var first := _queue_row.get_child(0) as Button
		first.text = "%s %d%%" % [foundry.production.current().display_name, roundi(foundry.production.current_ratio() * 100.0)]


## Shows `scrap` and, for a moment after it changes, by how much.
func _update_scrap(scrap: int, delta: float) -> void:
	_scrap.text = "SCRAP  %d" % scrap
	if _last_scrap >= 0 and scrap != _last_scrap:
		var change := scrap - _last_scrap
		_scrap_delta.text = "  %+d" % change
		_scrap_delta.add_theme_color_override("font_color", HudTheme.PHOSPHOR if change > 0 else HudTheme.WARNING)
		_scrap_delta_timer = SCRAP_DELTA_TIME
	_last_scrap = scrap
	_scrap_delta_timer -= delta
	_scrap_delta.visible = _scrap_delta_timer > 0.0


## Shows the structures of the selected Constructor(s), if any.
func _update_constructor_buttons() -> void:
	var input := CommandInput.of(get_tree())
	var builders := input.selected_constructors() if input else ([] as Array[Unit])
	var builder := Builder.of(builders[0]) if not builders.is_empty() else null
	_construct_column.visible = builder != null
	if builder and _job_label:
		_job_label.text = CONSTRUCTOR_TITLE + job_text(builders[0].controller as ConstructorController)
	if builder == _builder:
		return
	_builder = builder
	for child in _construct_column.get_children():
		_construct_column.remove_child(child)  # gone now, not at the end of the frame
		child.queue_free()
	if builder == null:
		return
	_job_label = HudTheme.label(CONSTRUCTOR_TITLE + job_text(builders[0].controller as ConstructorController), true, HudTheme.ACCENT)
	_construct_column.add_child(_job_label)
	for i in builder.structures.size():
		var item := builder.structures[i]
		var key: String = CONSTRUCT_KEYS[i] if i < CONSTRUCT_KEYS.size() else ""
		var button := _cost_button("%s  %s" % [key, item.display_name], item)
		button.tooltip_text = "%s: %d scrap, %d s of work on site" % [item.display_name, item.cost, roundi(item.build_time)]
		button.pressed.connect(func(): input.begin_placement(item))
		_construct_column.add_child(button)


## What the Constructor is doing: "JOB: Gun Tower 45%" (or driving to its
## site), why its last order was refused, or idle.
static func job_text(constructor: ConstructorController) -> String:
	if constructor == null:
		return ""
	if constructor.job:
		var at_site := constructor.unit.global_position.distance_to(constructor.site) <= constructor.job.footprint_radius + constructor.unit.stats.radius + 40.0
		if not at_site:
			return "JOB: %s · driving to the site" % constructor.job.display_name
		return "JOB: %s %d%%" % [constructor.job.display_name, roundi(constructor.job_ratio() * 100.0)]
	if constructor.last_error != "":
		return "REFUSED: %s" % ("not enough scrap" if constructor.last_error == "scrap" else constructor.last_error)
	return "IDLE: pick a structure"


## A left-aligned build button with the item's cost on its right; the text
## area stops short of the cost so long reasons ("needs …") never run under it.
func _cost_button(text: String, item: BuildableData) -> Button:
	var button := HudTheme.button(text)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
	for style_name in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var style := button.get_theme_stylebox(style_name)
		if style:
			style = style.duplicate()
			style.content_margin_right = COST_WIDTH + 6.0
			button.add_theme_stylebox_override(style_name, style)
	var cost := HudTheme.label("%d" % item.cost, true, Color(0.95, 0.85, 0.5))
	cost.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	cost.offset_left = -COST_WIDTH
	cost.offset_right = -6.0
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(cost)
	return button


## One tab per building; the shown one is highlighted. Hidden with a single building.
func _update_tabs(shown: MobileBuilding) -> void:
	var buildings := _player_buildings()
	if buildings != _tab_buildings:
		_tab_buildings = buildings
		for child in _tabs.get_children():
			_tabs.remove_child(child)  # gone now, not at the end of the frame
			child.queue_free()
		for building in buildings:
			var tab := HudTheme.button(building.display_name())
			tab.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
			tab.tooltip_text = "Show the %s's build menu (%s cycles)" % [building.display_name(), KeyBindings.label(&"cycle_producer")]
			tab.pressed.connect(func(): _chosen = building)
			_tabs.add_child(tab)
	_tabs.visible = buildings.size() > 1
	for i in _tabs.get_child_count():
		var tab := _tabs.get_child(i) as Button
		if i < buildings.size():
			tab.modulate = Color.WHITE if buildings[i] == shown else Color(1, 1, 1, 0.5)


## Why `foundry` isn't building ("" when deployed).
static func status_text(foundry: MobileBuilding) -> String:
	match foundry.mode:
		MobileBuilding.Mode.PACKED:
			return KeyBindings.fill("PACKED · {order_hold} deploy · {order_here} drive there")
		MobileBuilding.Mode.DEPLOYING:
			return "Clearing the site..." if foundry.clearing_site else "Deploying %d%%" % roundi(foundry.mode_progress * 100.0)
		MobileBuilding.Mode.PACKING:
			return "Packing up %d%%" % roundi(foundry.mode_progress * 100.0)
	return ""


## (Re)builds the buttons for `foundry`.
func _bind(foundry: MobileBuilding) -> void:
	if is_instance_valid(_foundry) and _foundry.production.queue_changed.is_connected(_refresh_queue):
		_foundry.production.queue_changed.disconnect(_refresh_queue)
	_foundry = foundry
	_health.title = foundry.display_name().to_upper()
	for child in _build_column.get_children():
		_build_column.remove_child(child)  # gone now, not at the end of the frame
		child.queue_free()
	for child in _quick_row.get_children():
		_quick_row.remove_child(child)  # gone now, not at the end of the frame
		child.queue_free()
	_buttons.clear()
	_quick_buttons.clear()
	for i in foundry.buildables.size():
		var item := foundry.buildables[i]
		var button := _cost_button("%d  %s" % [i + 1, item.display_name], item)
		button.tooltip_text = "%s: %d scrap, %d s" % [item.display_name, item.cost, roundi(item.build_time)]
		button.pressed.connect(_build.bind(i))
		_build_column.add_child(button)
		_buttons.append(button)
		var quick := HudTheme.button("%d" % (i + 1))
		quick.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		quick.pressed.connect(_build.bind(i))
		_quick_row.add_child(quick)
		_quick_buttons.append(quick)
	foundry.production.queue_changed.connect(_refresh_queue)
	_refresh_queue()


func _refresh_queue() -> void:
	for child in _queue_row.get_children():
		_queue_row.remove_child(child)  # gone now, not at the end of the frame
		child.queue_free()
	if not is_instance_valid(_foundry):
		return
	var items := _foundry.production.items
	if items.is_empty():
		_queue_row.add_child(HudTheme.label("queue empty", true, HudTheme.DIM_COLOR))
		return
	for i in items.size():
		var button := HudTheme.button(items[i].display_name)
		button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		button.tooltip_text = "Click to cancel (refund %d)" % items[i].cost
		button.pressed.connect(_cancel.bind(i))
		_queue_row.add_child(button)


func _build(index: int) -> void:
	var foundry := _player_foundry()
	if foundry == null:
		return
	if foundry.build(index):
		_say("Queued %s" % foundry.buildables[index].display_name, false)
	else:
		_say(build_error(foundry, index), true)


## Why `building` didn't queue its item `index` (after build() refused it).
static func build_error(building: MobileBuilding, index: int) -> String:
	var missing: BuildableData = null
	if index >= 0 and index < building.buildables.size():
		missing = TechTree.locked_by(building.get_tree(), building.team, building.buildables[index])
	if missing:
		return "Needs a %s (Constructor builds it)" % missing.display_name
	return {"scrap": "Not enough scrap", "full": "Queue is full", "mission": "Not yet in this mission"}.get(building.production.last_error, "Can't build")


func _cancel(index: int) -> void:
	if is_instance_valid(_foundry):
		var item: BuildableData = _foundry.cancel_build(index)
		if item:
			_say("Cancelled %s (+%d)" % [item.display_name, item.cost], false)


## The building whose menu is shown: the chosen one, else the Foundry.
func _player_foundry() -> MobileBuilding:
	var buildings := _player_buildings()
	if is_instance_valid(_chosen) and buildings.has(_chosen):
		return _chosen
	var foundry := Foundry.nearest(get_tree(), Hud.player_team(get_tree()), Vector2.ZERO)
	return foundry if foundry else (buildings[0] if not buildings.is_empty() else null)


## The player's Foundries and Factories, Foundries first.
func _player_buildings() -> Array[MobileBuilding]:
	var result := MobileBuilding.of_team_all(get_tree(), Hud.player_team(get_tree()))
	result.sort_custom(func(a: MobileBuilding, b: MobileBuilding): return a is Foundry and not b is Foundry)
	return result


func _say(text: String, warning: bool) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", HudTheme.WARNING if warning else HudTheme.ACCENT)
	_message_timer = MESSAGE_TIME
