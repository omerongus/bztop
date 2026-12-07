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
	add_child(CommandOverlayVisual.new())
	add_child(DebugOverlayVisual.new())


func make_visual(entity: Node, kind: StringName) -> void:
	build_visual(entity, kind)


func spawn_effect(kind: StringName, ground_pos: Vector2, params: Dictionary) -> void:
	match kind:
		EFFECT_EXPLOSION:
			if not Visibility.player_sees(get_tree(), ground_pos):
				return  # hidden by the fog of war
			var e := ExplosionVisual.new()
			e.radius = params.get("radius", 20.0)
			e.color = params.get("color", Color.ORANGE)
			e.duration = params.get("duration", 0.3)
			e.position = ground_pos
			if e.radius >= ScorchVisual.MIN_RADIUS and get_tree().get_nodes_in_group(ScorchVisual.GROUP).size() < ScorchVisual.MAX_MARKS:
				var scorch := ScorchVisual.new()
				scorch.radius = e.radius * 0.8
				scorch.position = ground_pos
				add_child(scorch)
			add_child(e)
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
