class_name SettingSlider
extends HBoxContainer
## One line of a settings menu: a name, a slider and the value in per cent.

var _slider := HSlider.new()
var _value := HudTheme.label("", false, HudTheme.ACCENT)
var _read: Callable


## `read` returns the value (1 = 100%), `write` stores a new one.
func _init(title: String, from: float, to: float, step: float, read: Callable, write: Callable, tip := "") -> void:
	_read = read
	add_theme_constant_override("separation", 8)
	var name_label := HudTheme.label(title)
	name_label.custom_minimum_size.x = 130.0
	add_child(name_label)
	_slider.min_value = from
	_slider.max_value = to
	_slider.step = step
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.tooltip_text = tip
	_slider.value_changed.connect(func(value: float):
		write.call(value)
		SettingsStore.save()
		refresh())
	add_child(_slider)
	_value.custom_minimum_size.x = 38.0
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_value)
	refresh()


func refresh() -> void:
	var value: float = _read.call()
	_slider.set_value_no_signal(value)
	_value.text = "%d%%" % roundi(value * 100.0)
