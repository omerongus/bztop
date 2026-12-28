class_name HudTheme
## The visual style shared by the HUD and the menus, built in code (one place
## to restyle everything). A salvage army's field console: riveted gunmetal
## bezels with cut corners around dark phosphor screens (BracketStyleBox),
## monospace terminal text with a faint glow, amber stencil header strips
## (HudHeader) and inverse-video menu selection.

## Screen background inside a panel.
const PANEL_COLOR := Color(0.015, 0.045, 0.025, 0.9)
## Panel and button borders.
const BORDER_COLOR := Color(0.35, 0.7, 0.42, 0.6)
## Default text color (pale phosphor).
const TEXT_COLOR := Color(0.76, 0.97, 0.78)
## Dimmed text (hints, disabled entries).
const DIM_COLOR := Color(0.45, 0.65, 0.49)
## Highlight color (selection, active elements): amber.
const ACCENT := Color(1.0, 0.74, 0.26)
## Bright phosphor green (brackets, ready states).
const PHOSPHOR := Color(0.45, 1.0, 0.56)
## Warning text (not enough scrap, destroyed).
const WARNING := Color(1.0, 0.42, 0.32)
## Near-black used for text on lit (inverse-video) surfaces.
const INK := Color(0.015, 0.04, 0.02)
## Painted metal of the panel bezels.
const METAL := Color(0.19, 0.21, 0.16)
## Lit edge of the bezels.
const METAL_LIGHT := Color(0.42, 0.45, 0.34)
## Shadowed edge of the bezels.
const METAL_DARK := Color(0.05, 0.06, 0.045)
## Base font size.
const FONT_SIZE := 12
## Font size of hints and secondary text.
const SMALL_FONT_SIZE := 11
## Theme type variation of the menu buttons (inverse video on hover).
const MENU_BUTTON := &"TerminalButton"
## Terminal text face (SIL OFL, see assets/fonts/OFL.txt).
const FONT_PATH := "res://assets/fonts/IBMPlexMono-Medium.ttf"
## Condensed face for titles and headers (SIL OFL).
const TITLE_FONT_PATH := "res://assets/fonts/IBMPlexSansCondensed-Bold.ttf"

## The shared Theme, built on first use.
static var _theme: Theme
static var _hud_theme: Theme
static var _font: Font
static var _title_font: Font


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## The theme of the match HUD: the shared one with see-through panels.
static func get_hud_theme() -> Theme:
	if _hud_theme == null:
		_hud_theme = get_theme().duplicate()
		_hud_theme.set_stylebox("panel", "PanelContainer", _box(PANEL_COLOR, PHOSPHOR, 4.0))
	apply_opacity()
	return _hud_theme


## Gives the HUD panels the opacity of the settings.
static func apply_opacity() -> void:
	if _hud_theme:
		(_hud_theme.get_stylebox("panel", "PanelContainer") as BracketStyleBox).opacity = Hud.opacity()


## The HUD's monospace font.
static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


## The stencil-like header font (widely spaced).
static func title_font() -> Font:
	if _title_font == null:
		var spaced := FontVariation.new()
		spaced.base_font = load(TITLE_FONT_PATH)
		spaced.spacing_glyph = 2
		_title_font = spaced
	return _title_font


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


## A panel style: the bezelled screen (`bg` fill, `border` brackets).
static func _box(bg: Color, border: Color, margin := 5.0) -> StyleBox:
	return BracketStyleBox.new(bg, border, margin)


## A flat, square button style with a thicker left edge (a key cap lamp).
static func _flat(bg: Color, border: Color, margin := 2.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.border_width_left = 3
	box.set_corner_radius_all(0)
	box.set_content_margin_all(margin)
	box.content_margin_left = margin + 5.0
	box.content_margin_right = margin + 3.0
	return box


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT_SIZE
	t.set_stylebox("panel", "PanelContainer", _box(PANEL_COLOR, PHOSPHOR, 4.0))
	t.set_color("font_color", "Label", TEXT_COLOR)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	# Phosphor bloom: a soft halo around every glyph.
	t.set_color("font_shadow_color", "Label", Color(PHOSPHOR, 0.13))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 0)
	t.set_constant("shadow_outline_size", "Label", 4)
	t.set_stylebox("normal", "Button", _flat(Color(0.04, 0.1, 0.055, 0.94), Color(BORDER_COLOR, 0.5)))
	t.set_stylebox("hover", "Button", _flat(Color(0.12, 0.27, 0.14, 0.97), PHOSPHOR))
	t.set_stylebox("pressed", "Button", _flat(Color(0.25, 0.18, 0.04, 0.97), ACCENT))
	t.set_stylebox("disabled", "Button", _flat(Color(0.03, 0.045, 0.035, 0.85), Color(BORDER_COLOR, 0.15)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT_COLOR)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", DIM_COLOR.darkened(0.3))
	_build_menu_button(t)
	t.set_stylebox("normal", "TextEdit", _flat(Color(0.01, 0.03, 0.018, 0.98), Color(BORDER_COLOR, 0.5), 5.0))
	t.set_stylebox("read_only", "TextEdit", _flat(Color(0.02, 0.05, 0.03, 0.9), Color(BORDER_COLOR, 0.25), 5.0))
	t.set_stylebox("focus", "TextEdit", StyleBoxEmpty.new())
	t.set_color("font_color", "TextEdit", PHOSPHOR)
	t.set_color("font_readonly_color", "TextEdit", DIM_COLOR)
	t.set_color("font_placeholder_color", "TextEdit", Color(DIM_COLOR, 0.6))
	t.set_color("caret_color", "TextEdit", PHOSPHOR)
	t.set_stylebox("panel", "TooltipPanel", _box(Color(PANEL_COLOR, 0.97), ACCENT, 3.0))
	t.set_color("font_color", "TooltipLabel", TEXT_COLOR)
	return t


## Menu entries read like a terminal list: the one under the mouse lights up
## in inverse video; the keyboard focus is outlined in amber.
static func _build_menu_button(t: Theme) -> void:
	t.set_type_variation(MENU_BUTTON, "Button")
	t.set_stylebox("normal", MENU_BUTTON, _flat(Color(0.03, 0.09, 0.048, 0.92), Color(BORDER_COLOR, 0.45), 4.0))
	t.set_stylebox("hover", MENU_BUTTON, _flat(PHOSPHOR, PHOSPHOR, 4.0))
	t.set_stylebox("pressed", MENU_BUTTON, _flat(ACCENT, ACCENT, 4.0))
	var focus := _flat(Color(0, 0, 0, 0), ACCENT, 4.0)
	focus.draw_center = false
	focus.border_width_left = 6
	t.set_stylebox("focus", MENU_BUTTON, focus)
	t.set_color("font_color", MENU_BUTTON, TEXT_COLOR)
	t.set_color("font_focus_color", MENU_BUTTON, ACCENT)
	t.set_color("font_hover_color", MENU_BUTTON, INK)
	t.set_color("font_pressed_color", MENU_BUTTON, INK)
	t.set_color("font_hover_pressed_color", MENU_BUTTON, INK)
