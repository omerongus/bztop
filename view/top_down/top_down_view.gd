@tool
class_name TopDownView
extends WorldView
## Straight-down presentation: the ground plane is the canvas, one ground px
## is one screen px at zoom 1. Visuals are Node2D children of their entities
## (so they follow them for free) and hide what the fog of war hides; effects
## live under the view; FogVisual darkens unseen ground; a CameraRig follows
## the player's unit.

## Camera following the player (created in _ready).
var camera: CameraRig
## World-space labels, bars and order markers, above the screen effects.
var _marks: CanvasLayer


## Factory shared by the running view and the editor (WorldView.attach()):
## builds the top-down visual of `entity` as its child.
static func build_visual(entity: Node, kind: StringName) -> void:
	var visual: Node2D
	match kind:
		KIND_UNIT: visual = UnitVisual.new()
		KIND_MOBILE_BUILDING: visual = MobileBuildingVisual.new()
		KIND_BLOCK: visual = BlockVisual.new()
		KIND_TERRAIN_ZONE: visual = TerrainZoneVisual.new()
		KIND_SCRAP_FIELD: visual = ScrapFieldVisual.new()
		KIND_SCRAP: visual = ScrapVisual.new()
		KIND_PROJECTILE: visual = ProjectileVisual.new()
		KIND_GROUND: visual = GroundVisual.new()
		KIND_MINE: visual = MineVisual.new()
		KIND_LIFT_POINT: visual = LiftPointVisual.new()
		_:
			push_error("TopDownView: unknown visual kind '%s'" % kind)
			return
	visual.name = "Visual"
	var old := entity.get_node_or_null("Visual")
	if old:
		old.free()  # editor: rebuilt after a script reload
	entity.add_child(visual)  # not owned: built at runtime, never saved


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	name = "View"
	camera = CameraRig.new()
	add_child(camera)
	camera.make_current()
	add_child(FogVisual.new())
	marks_layer().add_child(CommandOverlayVisual.new())
	marks_layer().add_child(DebugOverlayVisual.new())


## The layer for marks: it follows the camera but isn't touched by the screen
## effects (ScreenEffects is on layer 6).
func marks_layer() -> CanvasLayer:
	if _marks == null:
		_marks = CanvasLayer.new()
		_marks.name = "Marks"
		_marks.layer = 7
		_marks.follow_viewport_enabled = true
		add_child(_marks)
	return _marks


func _process(_delta: float) -> void:
	if _marks:
		_marks.visible = not FirstPersonView.is_on(get_tree())  # it would cover the 3D view


func make_visual(entity: Node, kind: StringName) -> void:
	build_visual(entity, kind)


func spawn_effect(kind: StringName, ground_pos: Vector2, params: Dictionary) -> void:
	match kind:
		EFFECT_EXPLOSION:
			if not Visibility.player_sees(get_tree(), ground_pos):
				return  # hidden by the fog of war
			var radius: float = params.get("radius", 20.0)
			if radius >= ScorchVisual.MIN_RADIUS and get_tree().get_nodes_in_group(ScorchVisual.GROUP).size() < ScorchVisual.MAX_MARKS:
				var scorch := ScorchVisual.new()
				scorch.radius = radius * 0.8
				scorch.position = ground_pos
				add_child(scorch)
			ExplosionVisual.spawn(self, ground_pos, radius)
		_:
			push_error("TopDownView: unknown effect '%s'" % kind)


func screen_to_ground(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


func ground_to_screen(ground: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * ground


func set_bounds(area: Rect2, margin: float) -> void:
	var limits := area.grow(margin)
	camera.limit_left = int(limits.position.x)
	camera.limit_top = int(limits.position.y)
	camera.limit_right = int(limits.end.x)
	camera.limit_bottom = int(limits.end.y)
