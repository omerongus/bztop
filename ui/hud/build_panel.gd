class_name BuildPanel
extends PanelContainer
## Top-right panel for the player's Foundry: health, one compact button per
## buildable (hotkey, name, cost; build time in the tooltip; disabled when
## unaffordable or the queue is full) and the queue (click an order to cancel
## it with a full refund). B collapses it to health + queue.
## Also handles the build hotkeys (1..N), X (cancel last) and R (rally point
## at the cursor), so they work from anywhere on the map.

## Seconds a feedback message stays visible.
const MESSAGE_TIME := 1.5

## Foundry health.
var _health := StatBar.new("FOUNDRY", Color(0.4, 0.9, 0.5))
## Shown while the Foundry isn't deployed (it builds nothing then).
var _status: Label
## One button per buildable, in the Foundry's order.
var _buttons: Array[Button] = []
## Column holding the build buttons.
var _build_column: VBoxContainer
## Row of queued orders.
var _queue_row: HFlowContainer
## Feedback line ("Not enough scrap"...).
var _message: Label
## Seconds left for the message.
var _message_timer := 0.0
## Foundry the panel was built for (rebuilt when it changes).
var _foundry: Foundry
## Structure buttons, shown while Constructors are selected.
var _construct_column: VBoxContainer
## Builder the structure buttons were built for.
var _builder: Builder
## Keys of the structure buttons, in order (actions construct_1, construct_2).
const CONSTRUCT_KEYS := ["Z", "C"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # only the buttons catch clicks
	custom_minimum_size = Vector2(170, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_child(_health)
	_status = HudTheme.label("", true, HudTheme.WARNING)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(160, 0)
	column.add_child(_status)
	_build_column = VBoxContainer.new()
	_build_column.add_theme_constant_override("separation", 2)
	_build_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_build_column)
	_queue_row = HFlowContainer.new()
	_queue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_queue_row)
	_construct_column = VBoxContainer.new()
	_construct_column.add_theme_constant_override("separation", 2)
	_construct_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_construct_column)
	_message = HudTheme.label("", true, HudTheme.WARNING)
	column.add_child(_message)
	var hint := HudTheme.label("X cancel · R rally · B hide", true, HudTheme.DIM_COLOR)
	column.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	var foundry := _player_foundry()
	if foundry == null:
		return
	if event.is_action_pressed("toggle_build_menu"):
		_build_column.visible = not _build_column.visible
	elif event.is_action_pressed("set_rally"):
		var view := WorldView.of(get_tree())
		if view:
			foundry.set_rally_point(view.mouse_ground())
			_say("Rally point set", false)
	elif event.is_action_pressed("build_cancel"):
		var item: BuildableData = foundry.production.cancel_last()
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
	_update_constructor_buttons()
	_health.set_values(foundry.health.current, foundry.health.max_health)
	_status.text = status_text(foundry)
	_status.visible = _status.text != ""
	var economy := Economy.of(get_tree())
	var full := foundry.production.items.size() >= foundry.production.max_size
	for i in _buttons.size():
		var item := foundry.buildables[i]
		_buttons[i].disabled = full or economy == null or not economy.can_afford(foundry.team, item.cost)
	if _queue_row.get_child_count() > 0 and foundry.production.current():
		var first := _queue_row.get_child(0) as Button
		first.text = "%s %d%%" % [foundry.production.current().display_name, roundi(foundry.production.current_ratio() * 100.0)]


## Shows the structures of the selected Constructor(s), if any.
func _update_constructor_buttons() -> void:
	var input := CommandInput.of(get_tree())
	var builders := input.selected_constructors() if input else ([] as Array[Unit])
	var builder := Builder.of(builders[0]) if not builders.is_empty() else null
	_construct_column.visible = builder != null
	if builder == _builder:
		return
	_builder = builder
	for child in _construct_column.get_children():
		child.queue_free()
	if builder == null:
		return
	_construct_column.add_child(HudTheme.label("CONSTRUCTOR: place with LMB / E", true, HudTheme.ACCENT))
	for i in builder.structures.size():
		var item := builder.structures[i]
		var key: String = CONSTRUCT_KEYS[i] if i < CONSTRUCT_KEYS.size() else ""
		var button := HudTheme.button("%s  %s" % [key, item.display_name])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = "%s: %d scrap, %d s of work on site" % [item.display_name, item.cost, roundi(item.build_time)]
		var cost := HudTheme.label("%d" % item.cost, true, Color(0.95, 0.85, 0.5))
		cost.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		cost.offset_left = -30.0
		cost.offset_right = -6.0
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.add_child(cost)
		button.pressed.connect(func(): input.begin_placement(item))
		_construct_column.add_child(button)


## Why `foundry` isn't building ("" when deployed).
static func status_text(foundry: Foundry) -> String:
	match foundry.mode:
		Foundry.Mode.PACKED:
			return "PACKED: not building. Select it, then H = deploy here, E = drive + deploy"
		Foundry.Mode.DEPLOYING:
			return "Clearing the site..." if foundry.clearing_site else "Deploying %d%%" % roundi(foundry.mode_progress * 100.0)
		Foundry.Mode.PACKING:
			return "Packing up %d%%" % roundi(foundry.mode_progress * 100.0)
	return ""


## (Re)builds the buttons for `foundry`.
func _bind(foundry: Foundry) -> void:
	_foundry = foundry
	for child in _build_column.get_children():
		child.queue_free()
	_buttons.clear()
	for i in foundry.buildables.size():
		var item := foundry.buildables[i]
		var button := HudTheme.button("%d  %s" % [i + 1, item.display_name])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = "%s: %d scrap, %d s" % [item.display_name, item.cost, roundi(item.build_time)]
		var cost := HudTheme.label("%d" % item.cost, true, Color(0.95, 0.85, 0.5))
		cost.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		cost.offset_left = -30.0
		cost.offset_right = -6.0
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.add_child(cost)
		button.pressed.connect(_build.bind(i))
		_build_column.add_child(button)
		_buttons.append(button)
	foundry.production.queue_changed.connect(_refresh_queue)
	_refresh_queue()


func _refresh_queue() -> void:
	for child in _queue_row.get_children():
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
		_say({"scrap": "Not enough scrap", "full": "Queue is full"}.get(foundry.production.last_error, "Can't build"), true)


func _cancel(index: int) -> void:
	if is_instance_valid(_foundry):
		var item: BuildableData = _foundry.production.cancel_at(index)
		if item:
			_say("Cancelled %s (+%d)" % [item.display_name, item.cost], false)


func _player_foundry() -> Foundry:
	return Foundry.nearest(get_tree(), Hud.player_team(get_tree()), Vector2.ZERO)


func _say(text: String, warning: bool) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", HudTheme.WARNING if warning else HudTheme.ACCENT)
	_message_timer = MESSAGE_TIME
