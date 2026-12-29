extends CanvasLayer
## Shows the latest alerts (EventBus.alert_raised) at the top centre of the
## screen; each fades out after a few seconds.

## Seconds an alert stays on screen (it fades during the last second).
const LIFETIME := 4.0
## Most alerts shown at once (when there are more, the one with the least time left goes).
const MAX_LINES := 4
## Width (px) of a line before it wraps: clear of the panels at both sides.
const LINE_WIDTH := 720.0

## Column of alert labels.
var _box: VBoxContainer
var _holder: CenterContainer


func _ready() -> void:
	layer = 20
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)  # full width: the CenterContainer centres the column
	holder.offset_top = 44.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_holder = holder
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_box)
	EventBus.alert_raised.connect(_on_alert)


func _on_alert(text: String, _position: Vector2, urgent: bool) -> void:
	var label := Label.new()
	label.text = KeyBindings.fill(text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = LINE_WIDTH
	label.add_theme_font_override("font", HudTheme.title_font())
	label.add_theme_font_size_override("font_size", 20 if urgent else 16)
	label.add_theme_color_override("font_color", HudTheme.WARNING if urgent else HudTheme.TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.set_meta("age", 0.0)
	# Radio lines are longer: they stay longer, a very long one until it can be read.
	label.set_meta("life", LIFETIME if text.length() < 40 else maxf(7.0, TutorialDirector.reading_time(text)))
	_box.add_child(label)
	while _box.get_child_count() > MAX_LINES:
		var shown := _box.get_children()
		shown.pop_back()  # the new one is always seen
		var ending: Node = shown.reduce(func(a: Node, b: Node) -> Node: return b if _time_left(b) < _time_left(a) else a)
		_box.remove_child(ending)
		ending.queue_free()


func _time_left(label: Node) -> float:
	return label.get_meta("life") - label.get_meta("age")


func _process(delta: float) -> void:
	# Stay below the tutorial panel and the upgrade cards, so alerts never
	# cover the instructions or a pick.
	var top := 44.0
	for group in [TutorialPanel.GROUP, UpgradePanel.GROUP]:
		var panel := get_tree().get_first_node_in_group(group) as Control
		if panel and panel.is_visible_in_tree():
			top = maxf(top, panel.get_global_rect().end.y + 6.0)
	_holder.offset_top = top
	for label in _box.get_children():
		var age: float = label.get_meta("age") + delta
		label.set_meta("age", age)
		label.modulate.a = clampf(label.get_meta("life") - age, 0.0, 1.0)
		if age >= label.get_meta("life"):
			label.queue_free()
