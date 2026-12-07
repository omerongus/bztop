class_name HudTheme
## The visual style shared by the HUD and the menus, built in code (one place
## to restyle everything). Military retro-futurism, like a vector display:
## a monospace font, phosphor-green text, amber highlights, dark panels framed
## by corner brackets (BracketStyleBox). The first-person overlay uses the
## same palette (FirstPersonLook).

## Panel background.
const PANEL_COLOR := Color(0.02, 0.05, 0.03, 0.82)
## Panel and button borders.
const BORDER_COLOR := Color(0.35, 0.7, 0.42, 0.6)
## Default text color (pale phosphor).
const TEXT_COLOR := Color(0.78, 0.96, 0.8)
## Dimmed text (hints, disabled entries).
const DIM_COLOR := Color(0.47, 0.62, 0.5)
## Highlight color (selection, active elements): amber.
const ACCENT := Color(1.0, 0.76, 0.3)
## Bright phosphor green (brackets, ready states).
const PHOSPHOR := Color(0.5, 1.0, 0.6)
## Warning text (not enough scrap, destroyed).
const WARNING := Color(1.0, 0.42, 0.32)
## Base font size.
const FONT_SIZE := 12
## Font size of hints and secondary text.
const SMALL_FONT_SIZE := 11
## Monospace fonts tried in order (the system's first match is used).
const FONT_NAMES := ["DejaVu Sans Mono", "Consolas", "Menlo", "Liberation Mono", "Courier New", "monospace"]

## The shared Theme, built on first use.
static var _theme: Theme
static var _font: Font


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## The HUD's monospace font.
static func font() -> Font:
	if _font == null:
		var system := SystemFont.new()
		system.font_names = PackedStringArray(FONT_NAMES)
		system.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font = system
	return _font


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


## A panel style: the bracketed frame (`bg` fill, `border` brackets).
static func _box(bg: Color, border: Color, margin := 5.0) -> StyleBox:
	return BracketStyleBox.new(bg, border, margin)


## A flat, square button style.
static func _flat(bg: Color, border: Color, margin := 3.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(0)
	box.set_content_margin_all(margin)
	box.content_margin_left = margin + 3.0
	return box


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT_SIZE
	t.set_stylebox("panel", "PanelContainer", _box(PANEL_COLOR, PHOSPHOR))
	t.set_color("font_color", "Label", TEXT_COLOR)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	t.set_stylebox("normal", "Button", _flat(Color(0.05, 0.1, 0.06, 0.92), Color(BORDER_COLOR, 0.45)))
	t.set_stylebox("hover", "Button", _flat(Color(0.09, 0.17, 0.1, 0.95), PHOSPHOR))
	t.set_stylebox("pressed", "Button", _flat(Color(0.2, 0.15, 0.04, 0.95), ACCENT))
	t.set_stylebox("disabled", "Button", _flat(Color(0.03, 0.05, 0.04, 0.8), Color(BORDER_COLOR, 0.15)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT_COLOR)
	t.set_color("font_hover_color", "Button", PHOSPHOR)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", DIM_COLOR.darkened(0.35))
	t.set_stylebox("panel", "TooltipPanel", _box(PANEL_COLOR, ACCENT, 4.0))
	t.set_color("font_color", "TooltipLabel", TEXT_COLOR)
	return t
