class_name AlertLogPanel
extends PanelContainer
## The alert log (L): the latest alerts, newest first, each with its match
## time and where it was from you (compass direction and distance). Click an
## entry to ping it on the minimap.

## Entries shown.
const ROWS := 10

var _column: VBoxContainer
## Number of history entries last shown (rebuild only on change).
var _shown := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 1)
	add_child(_column)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("alert_log") and not event.is_echo():
		visible = not visible
		_shown = -1
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	var history := AlertHistory.of(get_tree())
	if history == null:
		return
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Node2D
	var stamp := history.entries.size() * 1000 + int(history.now() / 5.0)  # refresh on new alerts, and the distances now and then
	if stamp == _shown:
		return
	_shown = stamp
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_column.add_child(HudTheme.label(KeyBindings.fill("ALERT LOG  ·  {alert_log} to close  ·  click: ping on the minimap"), true, HudTheme.ACCENT))
	var latest := history.latest(ROWS)
	if latest.is_empty():
		_column.add_child(HudTheme.label("no alerts yet", true, HudTheme.DIM_COLOR))
	for entry in latest:
		var button := HudTheme.button(entry_text(entry, body.global_position if body else Vector2.INF))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		if entry.urgent:
			button.add_theme_color_override("font_color", HudTheme.WARNING)
		var at: Vector2 = entry.position
		var urgent: bool = entry.urgent
		button.pressed.connect(func(): Minimap.ping_at(get_tree(), at, urgent))
		_column.add_child(button)
	reset_size()


## "1:23  Harvester lost  ·  NE 240 m" (no place when it has none or you're gone).
static func entry_text(entry: Dictionary, from: Vector2) -> String:
	var seconds := int(entry.time)
	var text := "%d:%02d  %s" % [seconds / 60, seconds % 60, KeyBindings.fill(entry.text)]
	var at: Vector2 = entry.position
	if at.is_finite() and from.is_finite():
		var offset := at - from
		if offset.length() < 60.0:
			text += "  ·  here"
		else:
			text += "  ·  %s %d m" % [AlertMonitor.compass(offset).to_upper().replace("NORTH", "N").replace("SOUTH", "S").replace("EAST", "E").replace("WEST", "W").replace("-", ""),
				roundi(offset.length() * WorldView.METRES_PER_PX)]
	return text
