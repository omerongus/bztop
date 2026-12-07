class_name Hud
extends CanvasLayer
## Player HUD root: lays out the panels (TopBar, TankPanel, BuildPanel,
## SelectionPanel, TipsPanel, ControlsCard, HoverInfo) with the shared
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
## UI scale steps (pause menu cycles through them).
const SCALES := [0.85, 1.0, 1.15]  # larger overlaps panels at 1152x648 (layout pass pending)

var _root: Control


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root = root
	root.theme = HudTheme.get_theme()
	add_child(root)
	var top := TopBar.new()
	top.anchor_right = 1.0
	top.offset_bottom = TOP_BAR_HEIGHT
	root.add_child(top)
	_place(root, TankPanel.new(), Vector2(0, 1), Vector2(MARGIN, -MARGIN),
		Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN)
	_place(root, BuildPanel.new(), Vector2(1, 0), Vector2(-MARGIN, TOP_BAR_HEIGHT + MARGIN),
		Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_END)
	_place(root, SelectionPanel.new(), Vector2(0.5, 1), Vector2(0, -MARGIN),
		Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN)
	_place(root, TipsPanel.new(), Vector2(0.5, 0), Vector2(0, TOP_BAR_HEIGHT + MARGIN + 40.0),
		Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_END)
	_place(root, ControlsCard.new(), Vector2(0.5, 0.5), Vector2.ZERO,
		Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BOTH)
	root.add_child(HoverInfo.new())
	_apply_scale()


func _process(_delta: float) -> void:
	_apply_scale()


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
	return ProjectSettings.get_setting(SCALE_SETTING, 1.0)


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
