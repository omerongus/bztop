@tool
class_name WorldView
extends Node2D
## How the game world is presented: the boundary between simulation and
## presentation (Strategy + Abstract Factory).
##
## The simulation always runs on a flat 2D ground plane: Node2D positions are
## ground coordinates (px), rotations are headings on that plane, physics is
## 2D. Nothing in the simulation draws itself or reads the mouse in screen
## space. A WorldView turns that plane into pixels and back:
##   * make_visual(): builds the visual for an entity (unit, building, scrap,
##     terrain...) when the entity calls WorldView.attach(self, kind);
##   * spawn_effect(): plays transient effects (explosions) at a ground point;
##   * screen_to_ground() / ground_to_screen() / mouse_ground(): every
##     conversion between the screen and the plane (aiming, clicks, boxes);
##   * visible_ground_area(): what the camera shows (minimap frame).
##
## Implementations: TopDownView (now). An isometric view would project the
## plane with an iso transform and depth-sort visuals; a 3D view would mirror
## entities as Node3Ds over the plane and raycast the mouse onto it. Only the
## view classes change; the simulation and the HUD don't.
##
## The mode comes from the project setting gameplay/view/mode (see
## configured_mode()); MatchSystems creates the view at match start.

## Group of the active view (see of()).
const GROUP := "world_view"
## Group of entities that called attach() before the view existed.
const PENDING_GROUP := "world_view_pending"
## Project setting key: presentation mode (Mode).
const MODE_SETTING := "gameplay/view/mode"

## Presentation modes. TOP_DOWN is the default and THREE_D a test (ThreeDView);
## ISOMETRIC falls back to the default with a warning.
enum Mode { TOP_DOWN, ISOMETRIC, THREE_D }

## Visual kinds entities register with (see attach()).
const KIND_UNIT := &"unit"
const KIND_MOBILE_BUILDING := &"mobile_building"
const KIND_BLOCK := &"block"
const KIND_TERRAIN_ZONE := &"terrain_zone"
const KIND_SCRAP_FIELD := &"scrap_field"
const KIND_SCRAP := &"scrap"
const KIND_PROJECTILE := &"projectile"
const KIND_GROUND := &"ground"
const KIND_COMMAND_OVERLAY := &"command_overlay"
const KIND_DEBUG_OVERLAY := &"debug_overlay"
const KIND_MINE := &"mine"
## Effect kinds (see effect()).
const EFFECT_EXPLOSION := &"explosion"


# --- Static entry points (safe to call with no view, e.g. in tests) ---------

## The active view, or null.
static func of(tree: SceneTree) -> WorldView:
	return tree.get_first_node_in_group(GROUP) as WorldView if tree else null


## Presentation mode chosen in the project settings.
static func configured_mode() -> Mode:
	return ProjectSettings.get_setting(MODE_SETTING, Mode.TOP_DOWN)


## Creates the view for `mode` (TOP_DOWN when the mode isn't implemented yet).
static func create(mode: Mode) -> WorldView:
	if mode == Mode.THREE_D:
		return ThreeDView.new()
	if mode != Mode.TOP_DOWN:
		push_warning("WorldView: mode %s is not implemented yet, using TOP_DOWN" % Mode.keys()[mode])
	return TopDownView.new()


## Switches between the top-down view and the 3D one (from the next match).
static func set_mode(mode: Mode) -> void:
	ProjectSettings.set_setting(MODE_SETTING, mode)


## Called by an entity (in _ready) to get its visual. Without a view yet the
## entity waits in PENDING_GROUP; in the editor, levels are shown top-down.
static func attach(entity: Node, kind: StringName) -> void:
	if not entity.is_inside_tree():
		entity.tree_entered.connect(attach.bind(entity, kind), CONNECT_ONE_SHOT)
		return
	if Engine.is_editor_hint():
		TopDownView.build_visual(entity, kind)
		return
	var view := of(entity.get_tree())
	if view:
		view.make_visual(entity, kind)
	else:
		entity.set_meta(&"view_kind", kind)
		entity.add_to_group(PENDING_GROUP)


## Plays a transient effect at a ground point (no-op without a view).
static func effect(tree: SceneTree, kind: StringName, ground_pos: Vector2, params := {}) -> void:
	var sync := NetSync.of(tree)
	if sync:
		sync.forward_effect(kind, ground_pos, params)  # online: the guest sees it too
	var view := of(tree)
	if view:
		view.spawn_effect(kind, ground_pos, params)
	var first_person := FirstPersonView.of(tree)
	if first_person:
		first_person.spawn_effect(kind, ground_pos, params)
	var audio := AudioDirector.of(tree)
	if audio:
		audio.on_effect(kind, ground_pos, params)


## Ground point under the mouse (falls back to the canvas mouse without a
## view); in first person, the ground point under the crosshair.
static func mouse_on_ground(node: CanvasItem) -> Vector2:
	if FirstPersonView.is_on(node.get_tree()):
		return FirstPersonView.of(node.get_tree()).crosshair_ground()
	var view := of(node.get_tree())
	return view.mouse_ground() if view else node.get_global_mouse_position()


# --- Implemented by each mode --------------------------------------------------

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	for node in get_tree().get_nodes_in_group(PENDING_GROUP):
		node.remove_from_group(PENDING_GROUP)
		make_visual(node, node.get_meta(&"view_kind"))


## Builds and attaches the visual of `entity` (see the KIND_* constants).
func make_visual(_entity: Node, _kind: StringName) -> void:
	push_error("WorldView.make_visual() not implemented")


## Plays the effect `kind` (see EFFECT_*) at `ground_pos`.
func spawn_effect(_kind: StringName, _ground_pos: Vector2, _params: Dictionary) -> void:
	push_error("WorldView.spawn_effect() not implemented")


## Ground point shown at the screen (viewport) position `screen`.
func screen_to_ground(_screen: Vector2) -> Vector2:
	return Vector2.ZERO


## Screen (viewport) position where the ground point `ground` is shown.
func ground_to_screen(_ground: Vector2) -> Vector2:
	return Vector2.ZERO


## Ground point under the mouse cursor.
func mouse_ground() -> Vector2:
	return screen_to_ground(get_viewport().get_mouse_position())


## Ground polygon the camera currently shows (the screen corners on the plane).
func visible_ground_area() -> PackedVector2Array:
	var size := get_viewport().get_visible_rect().size
	return PackedVector2Array([screen_to_ground(Vector2.ZERO), screen_to_ground(Vector2(size.x, 0)),
		screen_to_ground(size), screen_to_ground(Vector2(0, size.y))])


## Restricts the camera to the playable area (ground rect) plus `margin`.
func set_bounds(_area: Rect2, _margin: float) -> void:
	pass
