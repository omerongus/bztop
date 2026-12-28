class_name Minimap
extends CanvasLayer
## Tactical radar map (bottom-right), in its own bezel with a sweep: obstacles, scrap, Foundries, units,
## the camera's view and pings at alert positions.
## Left-click selects your units around that spot, left-drag box-selects
## (Shift adds): remote selection. Right-click orders the selection there. Reads everything from
## groups, so it needs no wiring beyond the map bounds.

## Minimap width in px (height follows the map's aspect ratio).
const WIDTH := 180.0
## Gap to the screen edges.
const MARGIN := 8.0
## Seconds an alert ping stays visible.
const PING_TIME := 3.0
## Bezel (px) around the map and the header strip above it.
const FRAME := 7.0
const HEADER := HudHeader.HEIGHT + 2.0
## Seconds the radar sweep takes to cross the map.
const SWEEP_TIME := 4.0
## Seconds between redraws: the map draws every unit and scrap piece.
const REDRAW_INTERVAL := 0.06

## World area shown (set from MatchSystems.map_bounds).
@export var map_bounds := Rect2(-2000, -1200, 4000, 2400)

## Drawing surface.
## Fog of war drawn over the map.
var _fog := FogTexture.new()
## Set when Visibility finished a pass (the fog texture is rebuilt only then).
var _fog_dirty := true
var _canvas: Control
## Bezel drawn behind the map.
var _frame: Panel
var _title := HudHeader.new("TACMAP")
## World radius (px) a minimap click selects around.
const CLICK_SELECT_RADIUS := 300.0
## Minimap px of drag before a click becomes a box.
const DRAG_THRESHOLD := 4.0

## Active pings: [{position, age, urgent}].
var _pings: Array[Dictionary] = []
## Seconds until the next redraw.
var _redraw_wait := 0.0
## Whether the left button is held on the minimap.
var _dragging := false
## Minimap position where the left press started.
var _drag_start := Vector2.ZERO
## Current minimap mouse position during a drag.
var _drag_end := Vector2.ZERO


func _ready() -> void:
	layer = 15
	add_to_group(&"minimap")
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", HudTheme._box(Color(HudTheme.INK, 0.95), Color(0, 0, 0, 0)))
	add_child(_frame)
	add_child(_title)
	_canvas = Control.new()
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_to_group(Hud.BLOCKING_GROUP)
	_canvas.draw.connect(_draw_map)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	(func():
		var visibility := Visibility.of(get_tree())
		if visibility:
			visibility.updated.connect(func(team): _fog_dirty = _fog_dirty or team == Visibility.player_team(get_tree()))).call_deferred()
	_canvas.gui_input.connect(_on_gui_input)
	add_child(_canvas)
	EventBus.alert_raised.connect(_on_alert)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	var size := Vector2(WIDTH, WIDTH * map_bounds.size.y / map_bounds.size.x)
	var screen := get_viewport().get_visible_rect().size
	_canvas.position = screen - size - Vector2.ONE * (MARGIN + FRAME)
	_canvas.size = size
	_frame.position = _canvas.position - Vector2(FRAME, FRAME + HEADER)
	_frame.size = size + Vector2(FRAME * 2.0, FRAME * 2.0 + HEADER)
	_title.position = _canvas.position - Vector2(0, HEADER)
	_title.size = Vector2(size.x, HudHeader.HEIGHT)


## Pings `position` on the minimap of `tree` (e.g. from the alert log).
static func ping_at(tree: SceneTree, position: Vector2, urgent: bool) -> void:
	for node in tree.get_nodes_in_group(&"minimap"):
		(node as Minimap)._on_alert("", position, urgent)


## World position under the mouse when it is over the minimap, else
## Vector2.INF.
static func world_under_mouse(tree: SceneTree) -> Vector2:
	var minimap := tree.get_first_node_in_group(&"minimap") as Minimap
	if minimap == null:
		return Vector2.INF
	var point := minimap._canvas.get_local_mouse_position()
	return minimap._to_world(point) if Rect2(Vector2.ZERO, minimap._canvas.size).has_point(point) else Vector2.INF


func _on_alert(_text: String, position: Vector2, urgent: bool) -> void:
	if position.is_finite():
		_pings.append({"position": position, "age": 0.0, "urgent": urgent})


func _process(delta: float) -> void:
	for ping in _pings:
		ping.age += delta
	_pings = _pings.filter(func(p): return p.age < PING_TIME)
	_redraw_wait -= delta
	if _redraw_wait <= 0.0:
		_redraw_wait = REDRAW_INTERVAL
		_canvas.queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _dragging:
		_drag_end = event.position
		_canvas.accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		var world := _to_world(click.position)
		var command_input := get_tree().get_first_node_in_group("command_input")
		if command_input:
			command_input.order_at(world)
			_pings.append({"position": world, "age": 0.0, "urgent": false})
	elif click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_dragging = true
			_drag_start = click.position
			_drag_end = click.position
		elif _dragging:
			_dragging = false
			_select(click.position, click.shift_pressed)
	_canvas.accept_event()


## Selects own units around the clicked spot, or inside the dragged box.
func _select(release: Vector2, additive: bool) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	if release.distance_to(_drag_start) < DRAG_THRESHOLD:
		selection.select_near(_to_world(release), CLICK_SELECT_RADIUS, additive)
	else:
		var a := _to_world(_drag_start)
		selection.select_in_rect(Rect2(a, _to_world(release) - a), additive)


## Minimap position -> world position.
func _to_world(point: Vector2) -> Vector2:
	return map_bounds.position + point / _canvas.size * map_bounds.size


## World position -> minimap position.
func _to_map(point: Vector2) -> Vector2:
	return (point - map_bounds.position) / map_bounds.size * _canvas.size


## Hill shading of the whole map (null while flat or not built).
var _relief: Texture2D
var _relief_checked := false


func _relief_texture() -> Texture2D:
	if _relief_checked:
		return _relief
	var field := Terrain.heights(get_tree())
	if field == null:
		return null
	_relief_checked = true
	if field.is_flat():
		return null
	var picture := Image.create(field.size.x, field.size.y, false, Image.FORMAT_RGBA8)
	for y in field.size.y:
		for x in field.size.x:
			var p := field.origin + Vector2(x, y) * Heightfield.CELL
			var rise := field.gradient_at(p)
			var shade := clampf((rise.x + rise.y) * 0.7 + field.height_at(p) / 300.0, -0.6, 0.6)
			var color := Color(1, 1, 0.85, shade * 0.6) if shade > 0.0 else Color(0, 0, 0, -shade)
			if field.blocked[y * field.size.x + x] == 1:  # wall
				color = Color(0.55, 0.78, 0.55, 0.95).darkened(maxf(-shade, 0.0) * 0.5)
			elif rise.length() > Heightfield.CLIMB_SLOPE:  # slow climb
				color = Color(0.62, 0.45, 0.16, 0.75)
			picture.set_pixel(x, y, color)
	_relief = ImageTexture.create_from_image(picture)
	return _relief


func _draw_map() -> void:
	var tree := get_tree()
	var area := Rect2(Vector2.ZERO, _canvas.size)
	_canvas.draw_rect(area, Color(0.025, 0.075, 0.04, 0.95))
	var to_map_scale := _canvas.size / map_bounds.size
	for node in tree.get_nodes_in_group(TerrainZone.GROUP):
		var zone := node as TerrainZone
		if zone.type == null or zone.polygon.size() < 3:
			continue
		var points := PackedVector2Array()
		for p in zone.polygon:
			points.append(_to_map(zone.global_position + p))
		var color := zone.type.color
		color.a = maxf(color.a, 0.6)
		_canvas.draw_colored_polygon(points, color)
	if _relief_texture():
		var field := Terrain.heights(tree)
		var corner := _to_map(field.origin - Vector2.ONE * Heightfield.CELL * 0.5)
		_canvas.draw_texture_rect(_relief, Rect2(corner, Vector2(field.size) * Heightfield.CELL * to_map_scale), false)
	for node in tree.get_nodes_in_group(Block.GROUP):
		var block := node as Block
		var rect := Rect2(_to_map(block.global_position - block.size * 0.5), block.size * to_map_scale)
		_canvas.draw_rect(rect.intersection(area), Color(0.3, 0.46, 0.3))
	var fog_on := GameRules.fog_of_war()
	var visibility := Visibility.of(tree)
	if fog_on and visibility:
		var grid := visibility.grid(Visibility.player_team(tree))
		if _fog_dirty or _fog.texture == null:
			_fog.update(grid)
			_fog_dirty = false
		var fog_area := FogTexture.area_of(grid)
		_canvas.draw_texture_rect(_fog.texture, Rect2(_to_map(fog_area.position), fog_area.size * to_map_scale), false)
	for node in tree.get_nodes_in_group(ScrapPickup.GROUP):
		if fog_on and not Visibility.player_sees(tree, (node as Node2D).global_position):
			continue
		_canvas.draw_rect(Rect2(_to_map((node as Node2D).global_position) - Vector2.ONE * 0.5, Vector2.ONE * 1.5), Color(0.9, 0.8, 0.4, 0.7))
	for node in tree.get_nodes_in_group(MobileBuilding.GROUP):
		var building := node as MobileBuilding
		if not building.is_players() and not Visibility.player_explored(tree, building.global_position):
			continue  # not found yet
		var half := Vector2(5, 5) if building is Foundry else Vector2(4, 4)
		var center := _to_map(building.global_position)
		_canvas.draw_rect(Rect2(center - half, half * 2.0), Team.color_of(building.team))
		_canvas.draw_rect(Rect2(center - half, half * 2.0), Color.WHITE, false, 1.0)
	var selection := SelectionManager.of(tree)
	var sync := NetSync.of(tree)
	var partner := sync.partner() if sync else null
	var selected: Array = selection.get_selected() if selection else []
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or unit is MobileBuilding or not Visibility.player_sees_node(tree, unit):
			continue  # Foundries and Factories are drawn above
		var point := _to_map(unit.global_position)
		if unit.is_in_group(Unit.PLAYER_GROUP):
			_canvas.draw_circle(point, 3.5, Color.WHITE)
		elif unit == partner:  # co-op: the other player, a ring
			_canvas.draw_circle(point, 3.5, Color.WHITE)
			_canvas.draw_circle(point, 2.0, Team.color_of(unit.team))
		else:
			_canvas.draw_circle(point, 2.0, Team.color_of(unit.team).lightened(0.2))
		if selected.has(unit):
			_canvas.draw_arc(point, 4.0, 0.0, TAU, 12, Color(0.4, 1, 0.4), 1.0)
	var view := WorldView.of(get_tree())
	if view:
		# What the camera shows, as a ground polygon (a rectangle top-down, a
		# trapezoid or diamond in other views).
		var frame := PackedVector2Array()
		for corner in view.visible_ground_area():
			if not corner.is_finite():  # e.g. the window minimised: no view to show
				frame.clear()
				break
			frame.append(_to_map(corner).clamp(Vector2.ZERO, _canvas.size))
		if frame.size() >= 3:
			frame.append(frame[0])
			_canvas.draw_polyline(frame, Color(1, 1, 1, 0.5), 1.0)
	for ping in _pings:
		var t: float = ping.age / PING_TIME
		var color := Color(1, 0.35, 0.3) if ping.urgent else Color(0.6, 0.85, 1)
		_canvas.draw_arc(_to_map(ping.position), 4.0 + 14.0 * t, 0.0, TAU, 20, Color(color, 1.0 - t), 1.5)
	if _dragging and _drag_start.distance_to(_drag_end) >= DRAG_THRESHOLD:
		var box := Rect2(_drag_start, _drag_end - _drag_start).abs()
		_canvas.draw_rect(box, Color(0.4, 1, 0.4, 0.15))
		_canvas.draw_rect(box, Color(0.4, 1, 0.4, 0.8), false, 1.0)
	_draw_scope(area)
	_canvas.draw_rect(area, Color(HudTheme.PHOSPHOR, 0.5), false, 1.0)


## Grid and sweep line of the radar, over everything.
func _draw_scope(area: Rect2) -> void:
	var line := Color(HudTheme.PHOSPHOR, 0.1)
	for i in range(1, 4):
		var x := area.size.x * i / 4.0
		var y := area.size.y * i / 4.0
		_canvas.draw_line(Vector2(x, 0), Vector2(x, area.size.y), line, 1.0)
		_canvas.draw_line(Vector2(0, y), Vector2(area.size.x, y), line, 1.0)
	var sweep := fmod(Time.get_ticks_msec() / 1000.0 / SWEEP_TIME, 1.0) * area.size.x
	for i in 12:
		_canvas.draw_rect(Rect2(sweep - i * 2.0, 0, 2.0, area.size.y), Color(HudTheme.PHOSPHOR, 0.11 * (1.0 - i / 12.0)))
