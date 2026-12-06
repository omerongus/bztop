extends CanvasLayer
## Placeholder minimap (bottom-right): obstacles, scrap, Foundries, units,
## the camera's view and pings at alert positions. Right-click orders the
## selected units there (move, or attack what's there). Reads everything from
## groups, so it needs no wiring beyond the map bounds.

## Minimap width in px (height follows the map's aspect ratio).
const WIDTH := 220.0
## Gap to the screen edges.
const MARGIN := 12.0
## Seconds an alert ping stays visible.
const PING_TIME := 3.0

## World area shown (set from MatchSystems.map_bounds).
@export var map_bounds := Rect2(-2000, -1200, 4000, 2400)

## Drawing surface.
var _canvas: Control
## Active pings: [{position, age, urgent}].
var _pings: Array[Dictionary] = []


func _ready() -> void:
	layer = 15
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_to_group(Hud.BLOCKING_GROUP)
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_gui_input)
	add_child(_canvas)
	EventBus.alert_raised.connect(_on_alert)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	var size := Vector2(WIDTH, WIDTH * map_bounds.size.y / map_bounds.size.x)
	var screen := get_viewport().get_visible_rect().size
	_canvas.position = screen - size - Vector2(MARGIN, MARGIN)
	_canvas.size = size


func _on_alert(_text: String, position: Vector2, urgent: bool) -> void:
	if position.is_finite():
		_pings.append({"position": position, "age": 0.0, "urgent": urgent})


func _process(delta: float) -> void:
	for ping in _pings:
		ping.age += delta
	_pings = _pings.filter(func(p): return p.age < PING_TIME)
	_canvas.queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		var world := map_bounds.position + click.position / _canvas.size * map_bounds.size
		var command_input := get_tree().get_first_node_in_group("command_input")
		if command_input:
			command_input.order_at(world)
			_pings.append({"position": world, "age": 0.0, "urgent": false})
		_canvas.accept_event()


## World position -> minimap position.
func _to_map(point: Vector2) -> Vector2:
	return (point - map_bounds.position) / map_bounds.size * _canvas.size


func _draw_map() -> void:
	var tree := get_tree()
	var area := Rect2(Vector2.ZERO, _canvas.size)
	_canvas.draw_rect(area, Color(0.05, 0.06, 0.05, 0.85))
	var to_map_scale := _canvas.size / map_bounds.size
	for node in tree.get_nodes_in_group(Block.GROUP):
		var block := node as Block
		var rect := Rect2(_to_map(block.global_position - block.size * 0.5), block.size * to_map_scale)
		_canvas.draw_rect(rect.intersection(area), Color(0.45, 0.42, 0.38))
	for node in tree.get_nodes_in_group(ScrapPickup.GROUP):
		_canvas.draw_rect(Rect2(_to_map((node as Node2D).global_position) - Vector2.ONE * 0.5, Vector2.ONE * 1.5), Color(0.9, 0.8, 0.4, 0.7))
	for node in tree.get_nodes_in_group(Foundry.GROUP):
		var foundry := node as Foundry
		var center := _to_map(foundry.global_position)
		_canvas.draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), Team.color_of(foundry.team))
		_canvas.draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), Color.WHITE, false, 1.0)
	var selection := SelectionManager.of(tree)
	var selected: Array = selection.get_selected() if selection else []
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null:
			continue
		var point := _to_map(unit.global_position)
		if unit.is_in_group(Unit.PLAYER_GROUP):
			_canvas.draw_circle(point, 3.5, Color.WHITE)
		else:
			_canvas.draw_circle(point, 2.0, Team.color_of(unit.team).lightened(0.2))
		if selected.has(unit):
			_canvas.draw_arc(point, 4.0, 0.0, TAU, 12, Color(0.4, 1, 0.4), 1.0)
	var camera := get_viewport().get_camera_2d()
	if camera:
		var view_size := get_viewport().get_visible_rect().size / camera.zoom
		var view := Rect2(_to_map(camera.get_screen_center_position() - view_size * 0.5), view_size * to_map_scale)
		_canvas.draw_rect(view.intersection(area), Color(1, 1, 1, 0.5), false, 1.0)
	for ping in _pings:
		var t: float = ping.age / PING_TIME
		var color := Color(1, 0.35, 0.3) if ping.urgent else Color(0.6, 0.85, 1)
		_canvas.draw_arc(_to_map(ping.position), 4.0 + 14.0 * t, 0.0, TAU, 20, Color(color, 1.0 - t), 1.5)
	_canvas.draw_rect(area, Color(1, 1, 1, 0.4), false, 1.0)
