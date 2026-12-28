class_name HitMarker
extends CanvasLayer
## Shows where hits on the player's body come from: a red arc round it, on the
## side of the shooter, that fades in LIFETIME seconds. It points at the place
## the shot came from, also when the shooter is hidden by the fog. Offline and
## on the online host it follows the body's health; the guest is told by the
## host (NetSync), because its copies don't know who hit them.

## Group of the marker (see show_from()).
const GROUP := "hit_marker"
## Seconds an arc stays on screen.
const LIFETIME := 1.0
## Distance of the arc from the body's centre, and its thickness (screen px).
const RADIUS := 62.0
const THICKNESS := 5.0
## Angle the arc covers (radians).
const SPREAD := deg_to_rad(44.0)
## Hits from places closer together than this (px) share one arc.
const MERGE_DISTANCE := 60.0

## Arcs shown: [{from: Vector2 (ground px), age: float (s)}].
var hits: Array[Dictionary] = []
var _canvas: Control
var _body: Unit


## Shows a hit on the player's body that came from `from` (ground px).
static func show_from(tree: SceneTree, from: Vector2) -> void:
	var marker := tree.get_first_node_in_group(GROUP) as HitMarker
	if marker:
		marker.add(from)


func _ready() -> void:
	layer = 9  # over the world and its effects, under the HUD
	add_to_group(GROUP)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hits)
	add_child(_canvas)


## Adds an arc for a hit from `from`, or renews the one already there.
func add(from: Vector2) -> void:
	for hit in hits:
		if (hit.from as Vector2).distance_to(from) <= MERGE_DISTANCE:
			hit.from = from
			hit.age = 0.0
			return
	hits.append({from = from, age = 0.0})


## Ages the arcs by `delta` seconds and drops the old ones.
func fade(delta: float) -> void:
	for hit in hits:
		hit.age += delta
	hits.assign(hits.filter(func(hit) -> bool: return hit.age < LIFETIME))


func _process(delta: float) -> void:
	_follow_body()
	if hits.is_empty():
		return
	fade(delta)
	_canvas.queue_redraw()


func _follow_body() -> void:
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	if body == _body:
		return
	_body = body
	hits.clear()
	_canvas.queue_redraw()
	if body and not body.health.damaged.is_connected(_on_damaged):
		body.health.damaged.connect(_on_damaged.bind(body))


func _on_damaged(_amount: float, source: Node, body: Unit) -> void:
	if body == _body and is_instance_valid(source) and source is Node2D and source != body:
		add((source as Node2D).global_position)


func _draw_hits() -> void:
	var view := WorldView.of(get_tree())
	if view == null or not is_instance_valid(_body):
		return
	var center := view.ground_to_screen(_body.global_position)
	for hit in hits:
		var angle := (view.ground_to_screen(hit.from) - center).angle()
		var color := Color(HudTheme.WARNING, 1.0 - hit.age / LIFETIME)
		_canvas.draw_arc(center, RADIUS, angle - SPREAD * 0.5, angle + SPREAD * 0.5, 16, color, THICKNESS)
		var out := Vector2.from_angle(angle)
		var side := out.orthogonal() * 7.0
		var tip := center + out * (RADIUS + 15.0)
		var base := center + out * (RADIUS + 4.0)
		_canvas.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)
