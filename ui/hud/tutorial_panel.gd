class_name TutorialPanel
extends PanelContainer
## The tutorial's instructions (replaces the old tips): under the top bar, the
## mission and step, what to do and which keys. Only shown while a
## TutorialDirector plays a mission (the tutorial map); hidden in matches.

## Group of the panel (the alert feed stays below it).
const GROUP := &"tutorial_panel"

var _header: Label
var _label: Label
var _keys: Label


func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudTheme._box(Color(HudTheme.PANEL_COLOR, 0.94), HudTheme.ACCENT, 4.0))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_header = HudTheme.label("", true, HudTheme.ACCENT)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_header)
	_label = HudTheme.label("", false, HudTheme.TEXT_COLOR)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(460, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_label)
	_keys = HudTheme.label("", true, HudTheme.PHOSPHOR)
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_keys)
	visible = false


## Narrows the text to fit in `width` px (Hud layout).
func set_max_width(width: float) -> void:
	var target := clampf(width - 20.0, 240.0, 460.0)
	if not is_equal_approx(_label.custom_minimum_size.x, target):
		_label.custom_minimum_size.x = target
		reset_size()


func _process(_delta: float) -> void:
	var director := TutorialDirector.of(get_tree())
	var step := director.current_step() if director else null
	visible = step != null
	if step == null:
		return
	_header.text = "TRAINING %d/%d  ·  %s  ·  STEP %d/%d" % [director.index + 1, TutorialCatalog.MISSIONS.size(),
		director.mission.title.to_upper(), director.step_index + 1, director.mission.steps.size()]
	_label.text = step.text
	_keys.text = "[ %s ]" % step.keys if step.keys != "" else ""
	_keys.visible = step.keys != ""
