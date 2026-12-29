class_name TutorialPanel
extends PanelContainer
## The tutorial's instructions (replaces the old tips): under the top bar, the
## mission and step, what to do and which keys, a countdown or a count for timed and hunting steps, and the time left while a time limit runs. Under it, small, the side goals with a tick when done. Only shown while a TutorialDirector plays a mission (tutorial or campaign maps); hidden in matches.

## Group of the panel (the alert feed stays below it).
const GROUP := &"tutorial_panel"

var _header: Label
var _label: Label
var _keys: Label
var _time: Label
## One label per side goal that has appeared.
var _side: VBoxContainer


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
	_time = HudTheme.label("", true, HudTheme.WARNING)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_time)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 0)
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_side)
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
	_header.text = "%s  ·  %s  ·  STEP %d/%d" % [director.mission_label(), director.mission.title.to_upper(),
		director.step_index + 1, director.mission.steps.size()]
	_label.text = KeyBindings.fill(step.text)
	var progress := _progress(director, step)
	var keys := progress if progress != "" else KeyBindings.fill(step.keys)
	_keys.text = "[ %s ]" % keys if keys != "" else ""
	_keys.visible = keys != ""
	var time_left := director.time_left()
	_time.visible = is_finite(time_left)
	if _time.visible:
		_time.text = "TIME LEFT  %s" % MatchSummary.clock(ceilf(time_left))
	_show_side_goals(director)


## How far a goal is, for those that count something; "" for the others.
func _progress(director: TutorialDirector, step: TutorialStep) -> String:
	match step.goal:
		&"survive":
			var left := maxi(ceili(step.goal_count - director.time_in(step)), 0)
			return "HOLD  %d:%02d" % [left / 60, left % 60]
		&"destroyed_named":
			return "%s LEFT: %d" % [step.goal_arg.to_upper(), TutorialChecks.targets(director, step).size()]
		&"scrap_delivered":
			return "DELIVERED: %d / %d" % [TutorialChecks.delivered(director, step), step.goal_count]
	return ""


func _show_side_goals(director: TutorialDirector) -> void:
	var goals := director.side_goals()
	_side.visible = not goals.is_empty()
	for i in goals.size():
		if i == _side.get_child_count():
			_side.add_child(HudTheme.label("", true))
			(_side.get_child(i) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var done := goals[i] in director.side_done
		var label := _side.get_child(i) as Label
		var progress := "" if done else _progress(director, goals[i])
		label.text = side_text(goals[i], done) + ("  ·  " + progress if progress != "" else "")
		label.add_theme_color_override("font_color", HudTheme.DIM_COLOR if done else HudTheme.TEXT_COLOR)


## "[✓] Optional: burn the old pit", also for the end screen.
static func side_text(goal: SideGoal, done: bool) -> String:
	return "[%s] Optional: %s" % ["✓" if done else " ", KeyBindings.fill(goal.text)]
