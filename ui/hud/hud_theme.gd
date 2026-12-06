class_name HudTheme
## Placeholder visual style shared by the HUD and the menus, built in code
## until the UI asset pass (one place to restyle everything).

## Panel background.
const PANEL_COLOR := Color(0.06, 0.07, 0.06, 0.7)
## Panel and button borders.
const BORDER_COLOR := Color(0.45, 0.5, 0.42, 0.7)
## Default text color.
const TEXT_COLOR := Color(0.9, 0.92, 0.86)
## Dimmed text (hints, disabled entries).
const DIM_COLOR := Color(0.6, 0.62, 0.58)
## Highlight color (selection, active elements).
const ACCENT := Color(0.55, 0.8, 1.0)
## Warning text (not enough scrap, destroyed).
const WARNING := Color(1, 0.5, 0.4)
## Base font size.
const FONT_SIZE := 12
## Font size of hints and secondary text.
const SMALL_FONT_SIZE := 11

## The shared Theme, built on first use.
static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## A themed label (`small` = hint text).
static func label(text := "", small := false, color := TEXT_COLOR) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if small:
		l.add_theme_font_size_override("font_size", SMALL_FONT_SIZE)
	l.add_theme_color_override("font_color", color)
	return l


## A HUD button that never takes keyboard focus (so WASD/Space keep driving)
## and blocks firing while the mouse is over it (Hud.BLOCKING_GROUP).
static func button(text := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group(Hud.BLOCKING_GROUP)
	return b


static func _box(bg: Color, border: Color, margin := 5.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(margin)
	return box


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	t.set_stylebox("panel", "PanelContainer", _box(PANEL_COLOR, BORDER_COLOR))
	t.set_color("font_color", "Label", TEXT_COLOR)
	t.set_stylebox("normal", "Button", _box(Color(0.14, 0.16, 0.14, 0.95), BORDER_COLOR, 3.0))
	t.set_stylebox("hover", "Button", _box(Color(0.2, 0.24, 0.2, 0.95), ACCENT, 3.0))
	t.set_stylebox("pressed", "Button", _box(Color(0.1, 0.2, 0.28, 0.95), ACCENT, 3.0))
	t.set_stylebox("disabled", "Button", _box(Color(0.1, 0.1, 0.1, 0.8), Color(BORDER_COLOR, 0.3), 3.0))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT_COLOR)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", DIM_COLOR.darkened(0.3))
	return t
