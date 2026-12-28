class_name Hud
extends CanvasLayer
## Player HUD root: lays out the panels (TopBar, TankPanel, BuildPanel,
## SelectionPanel, TutorialPanel, ControlsCard, HoverInfo, AlertLogPanel) with the shared
## HudTheme, scaled by the UI scale setting (pause menu). Only interactive controls
## (buttons, unit icons, the minimap) are in BLOCKING_GROUP: clicking them
## never fires the tank's weapons (see PlayerController and blocks_mouse()),
## while panel backgrounds let shots and world clicks through.

## Group of HUD controls that take mouse clicks (and block firing).
const BLOCKING_GROUP := "hud_blocking"
## Gap (px) between panels and the screen edges.
const MARGIN := 8.0
## Height (px) of the top bar; panels below it start lower.
const TOP_BAR_HEIGHT := 24.0
## Project setting key: HUD scale.
const SCALE_SETTING := "gameplay/ui/scale"
## UI scale steps (pause menu cycles through them). The canvas is 1152x648
## logical px and stretched to the window, so on 1080p a scale of 1.0 shows
## as 1.67 screen px per logical px.
const SCALES := [0.6, 0.7, 0.85, 1.0, 1.15]

## Project setting key: how solid the panels are (0..1), and its lowest value.
const OPACITY_SETTING := "gameplay/ui/opacity"
const MIN_OPACITY := 0.2

## Screen px kept free at the bottom right for the minimap (its own layer, unscaled).
const MINIMAP_SPACE := 210.0
## Width (px) of the upgrade totals before they wrap.
const TOTALS_WIDTH := 300.0

var _root: Control
var _tank: TankPanel
var _build: BuildPanel
var _selection: SelectionPanel
var _tips: TutorialPanel
var _log: AlertLogPanel
## ENDLESS: what the run's upgrades add up to (hidden under the alert log).
var _totals: Label


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root = root
	root.theme = HudTheme.get_hud_theme()
	add_child(root)
	var top := TopBar.new()
	top.anchor_right = 1.0
	top.offset_bottom = TOP_BAR_HEIGHT
	root.add_child(top)
	_tank = TankPanel.new()
	_place(root, _tank, Vector2(0, 1), Vector2(MARGIN, -MARGIN),
		Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN)
	_build = BuildPanel.new()
	_place(root, _build, Vector2(1, 0), Vector2(-MARGIN, TOP_BAR_HEIGHT + MARGIN),
		Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_END)
	# Selection and tips are positioned each frame by _layout() (centred, but
	# never over the tank panel, the build panel or the minimap).
	_selection = SelectionPanel.new()
	_place(root, _selection, Vector2(0, 1), Vector2(0, -MARGIN),
		Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN)
	_tips = TutorialPanel.new()
	_place(root, _tips, Vector2(0, 0), Vector2(0, TOP_BAR_HEIGHT + MARGIN + 40.0),
		Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_END)
	root.add_child(HoverInfo.new())
	_totals = HudTheme.label("", true, HudTheme.DIM_COLOR)
	_totals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_totals.custom_minimum_size.x = TOTALS_WIDTH
	_totals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(root, _totals, Vector2(0, 0), Vector2(MARGIN, TOP_BAR_HEIGHT + MARGIN),
		Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_END)
	_log = AlertLogPanel.new()
	_place(root, _log, Vector2(0, 0), Vector2(MARGIN, TOP_BAR_HEIGHT + MARGIN),
		Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_END)
	# Last, so the card covers every other panel.
	_place(root, ControlsCard.new(), Vector2(0.5, 0.5), Vector2.ZERO,
		Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BOTH)
	_apply_scale()


func _process(_delta: float) -> void:
	_apply_scale()
	_layout()
	var run := RunState.current if SiegeDirector.of(get_tree()) else null
	_totals.text = RunUpgrade.totals(run) if run else ""
	_totals.visible = _totals.text != "" and not _log.visible


## Keeps the centred panels clear of their neighbours at any UI scale: the
## selection bar sits between the tank panel and the minimap (its hint text
## wraps to fit), the tutorial panel left of the build panel.
func _layout() -> void:
	var width := _root.size.x
	var minimap := MINIMAP_SPACE / _root.scale.x
	var left := _tank.get_rect().end.x + MARGIN
	var right := width - minimap - MARGIN
	_selection.set_max_width(right - left)
	_selection.offset_left = centred_x(_selection.size.x, width, left, right)
	_selection.offset_right = _selection.offset_left
	pin_bottom(_selection, MARGIN)
	var build_left := _build.get_rect().position.x if _build.visible else width
	var log_right := _log.get_rect().end.x + MARGIN if _log.visible else MARGIN
	_tips.set_max_width(build_left - log_right - 2.0 * MARGIN)
	_tips.offset_left = centred_x(_tips.size.x, width, log_right, build_left - MARGIN)
	_tips.offset_right = _tips.offset_left


## Keeps `control` (anchored to the bottom edge) sitting `margin` px above
## it, as tall as its content. Its own reset_size() keeps the top edge and
## moves the bottom up when it shrinks; without this, every shrink and grow
## would leave the panel a little higher up the screen.
static func pin_bottom(control: Control, margin: float) -> void:
	control.offset_bottom = -margin
	control.offset_top = -margin - control.get_combined_minimum_size().y


## Left edge for a panel `size` wide: centred on the screen, pushed into
## [left, right] when it would overlap a neighbour.
static func centred_x(size: float, screen: float, left: float, right: float) -> float:
	var x := (screen - size) * 0.5
	if x + size > right:
		x = right - size
	return maxf(x, left)


## Scales the HUD: the root is shrunk by the scale and then scaled up, so the
## anchored panels keep to the screen edges at any scale.
func _apply_scale() -> void:
	var factor := ui_scale()
	var screen := get_viewport().get_visible_rect().size
	if _root.scale.x == factor and _root.size.is_equal_approx(screen / factor):
		return
	_root.scale = Vector2(factor, factor)
	_root.position = Vector2.ZERO
	_root.size = screen / factor


static func ui_scale() -> float:
	return ProjectSettings.get_setting(SCALE_SETTING, 0.85)


static func opacity() -> float:
	return ProjectSettings.get_setting(OPACITY_SETTING, 0.6)


static func set_opacity(value: float) -> void:
	ProjectSettings.set_setting(OPACITY_SETTING, clampf(value, MIN_OPACITY, 1.0))
	HudTheme.apply_opacity()


## Next UI scale step (wraps around).
static func cycle_ui_scale() -> void:
	var current := ui_scale()
	var index := 0
	for i in SCALES.size():
		if is_equal_approx(SCALES[i], current):
			index = (i + 1) % SCALES.size()
	ProjectSettings.set_setting(SCALE_SETTING, SCALES[index])


## True when the mouse is over a HUD control that takes clicks.
static func blocks_mouse(viewport: Viewport) -> bool:
	if viewport == null:
		return false
	for node in viewport.get_tree().get_nodes_in_group(BLOCKING_GROUP):
		var control := node as Control
		# Compare in the control's own canvas space: the window may be scaled
		# (e.g. 1920x1080 showing the 1152x648 layout).
		if control and control.is_visible_in_tree() \
				and control.get_global_rect().has_point(control.get_global_mouse_position()):
			return true
	return false


## The team the human plays.
static func player_team(tree: SceneTree) -> Team.Id:
	var match_controller := MatchController.of(tree)
	return match_controller.player_team if match_controller else Team.Id.BLUE


## Anchors `control` to the point `anchor` (0..1 of the screen) at `offset`,
## growing in the given directions as its content changes size.
func _place(root: Control, control: Control, anchor: Vector2, offset: Vector2,
		grow_h: Control.GrowDirection, grow_v: Control.GrowDirection) -> void:
	root.add_child(control)
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = offset.x
	control.offset_right = offset.x
	control.offset_top = offset.y
	control.offset_bottom = offset.y
	control.grow_horizontal = grow_h
	control.grow_vertical = grow_v
