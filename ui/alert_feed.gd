extends CanvasLayer
## Shows the latest alerts (EventBus.alert_raised) at the top centre of the
## screen; each fades out after a few seconds.

## Seconds an alert stays on screen (it fades during the last second).
const LIFETIME := 4.0
## Most alerts shown at once (oldest dropped).
const MAX_LINES := 4
## Text color of urgent alerts.
const URGENT_COLOR := Color(1, 0.45, 0.35)

## Column of alert labels.
var _box: VBoxContainer


func _ready() -> void:
	layer = 20
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.offset_top = 16.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_box)
	EventBus.alert_raised.connect(_on_alert)


func _on_alert(text: String, _position: Vector2, urgent: bool) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20 if urgent else 16)
	label.add_theme_color_override("font_color", URGENT_COLOR if urgent else Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.set_meta("age", 0.0)
	_box.add_child(label)
	while _box.get_child_count() > MAX_LINES:
		var oldest := _box.get_child(0)
		_box.remove_child(oldest)
		oldest.queue_free()


func _process(delta: float) -> void:
	for label in _box.get_children():
		var age: float = label.get_meta("age") + delta
		label.set_meta("age", age)
		label.modulate.a = clampf(LIFETIME - age, 0.0, 1.0)
		if age >= LIFETIME:
			label.queue_free()
