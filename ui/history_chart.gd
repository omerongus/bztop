class_name HistoryChart
extends Control
## End-screen graph: army value (scrap) of the two sides over the match, one
## line each in its team colour, named at its end. The mouse shows the values
## at a moment.

const CHART_SIZE := Vector2(420, 118)
## Room (px) for the scale at the left, the names at the right and the time
## below.
const LEFT := 34.0
const RIGHT := 62.0
const BOTTOM := 16.0
const LINE_WIDTH := 2.0
## Least distance (px) between the two names.
const NAME_GAP := 13.0

## Seconds between samples.
var step := 1.0
## One line each: {name: String, color: Color, values: PackedInt32Array}.
var series: Array[Dictionary] = []


func _init(p_series: Array[Dictionary], p_step: float) -> void:
	series = p_series
	step = p_step
	custom_minimum_size = CHART_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		queue_redraw()


## The top of the scale: the first round number not below `value`.
static func scale_top(value: int) -> int:
	var unit := 50
	while unit * 10 < value:
		unit *= 10
	for factor in [1, 2, 4, 6, 10]:
		if unit * factor >= value:
			return unit * factor
	return value


func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := HudTheme.SMALL_FONT_SIZE
	var plot := Rect2(LEFT, 4.0, size.x - LEFT - RIGHT, size.y - BOTTOM - 4.0)
	var samples: int = series[0].values.size()
	var highest := 0
	for line in series:
		for value: int in line.values:
			highest = maxi(highest, value)
	var top := scale_top(highest)
	for share: float in [0.0, 0.5, 1.0]:
		var y := plot.end.y - plot.size.y * share
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(HudTheme.DIM_COLOR, 0.3), 1.0)
		draw_string(font, Vector2(0, y + 4.0), str(roundi(top * share)), HORIZONTAL_ALIGNMENT_RIGHT,
			LEFT - 6.0, font_size, HudTheme.DIM_COLOR)
	draw_string(font, Vector2(plot.position.x, size.y - 2.0), "0:00", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HudTheme.DIM_COLOR)
	draw_string(font, Vector2(plot.position.x, size.y - 2.0), MatchSummary.clock((samples - 1) * step),
		HORIZONTAL_ALIGNMENT_RIGHT, plot.size.x, font_size, HudTheme.DIM_COLOR)
	var name_y: Array[float] = []
	for line in series:
		var points := PackedVector2Array()
		for i in samples:
			points.append(_point(plot, i, samples, line.values[i], top))
		draw_polyline(points, line.color, LINE_WIDTH, true)
		name_y.append(points[-1].y)
	# Keep the names apart when the lines end together.
	if series.size() == 2 and absf(name_y[0] - name_y[1]) < NAME_GAP:
		var upper := 0 if name_y[0] <= name_y[1] else 1
		var middle := clampf((name_y[0] + name_y[1]) * 0.5, NAME_GAP * 0.5, plot.end.y - NAME_GAP * 0.5)
		name_y[upper] = middle - NAME_GAP * 0.5
		name_y[1 - upper] = middle + NAME_GAP * 0.5
	for i in series.size():
		draw_circle(Vector2(plot.end.x + 7.0, name_y[i]), 3.0, series[i].color)
		draw_string(font, Vector2(plot.end.x + 14.0, name_y[i] + 4.0), series[i].name, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, HudTheme.TEXT_COLOR)
	_draw_reading(plot, samples, top, font, font_size)


## The values under the mouse.
func _draw_reading(plot: Rect2, samples: int, top: int, font: Font, font_size: int) -> void:
	var mouse := get_local_mouse_position()
	if not plot.has_point(mouse):
		return
	var index := roundi((mouse.x - plot.position.x) / plot.size.x * (samples - 1))
	var x := _point(plot, index, samples, 0, top).x
	draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), Color(HudTheme.TEXT_COLOR, 0.5), 1.0)
	var parts := [MatchSummary.clock(index * step)]
	for line in series:
		draw_circle(_point(plot, index, samples, line.values[index], top), 4.0, line.color)
		parts.append("%s %d" % [line.name, line.values[index]])
	var text := "  ".join(parts)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(clampf(x - width * 0.5, plot.position.x, plot.end.x - width), plot.position.y + 11.0)
	draw_rect(Rect2(at.x - 3.0, at.y - 11.0, width + 6.0, 15.0), Color(HudTheme.PANEL_COLOR, 0.95))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HudTheme.TEXT_COLOR)


func _point(plot: Rect2, index: int, samples: int, value: int, top: int) -> Vector2:
	return Vector2(plot.position.x + plot.size.x * index / maxi(samples - 1, 1),
		plot.end.y - plot.size.y * value / float(top))
