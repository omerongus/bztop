extends Node2D
## Turns player input into selection changes and Orders for the selected units.
## Lives in the world (it draws selection rings, the drag box and order
## markers in world space).
##
## Hotkeys (any time):  Q select combat units near you (tap again: wider,
##                      then everything). Harvesters are selected by
##                      click/box or control groups.
##                      E move to cursor / attack the enemy under it
##                      F follow me   H hold   G return to base
##                      Esc clear selection (pauses when nothing is selected)
##                      F1..F8 recall group   Ctrl+F1..F8 assign group
## Command mode (hold Ctrl): weapons off, LMB click/drag selects
##                      (Shift adds; double-click = that type on screen),
##                      RMB = move/attack at cursor.

## Selection radii (px) for successive Q taps; the last one selects everything.
const SELECT_RADII := [450.0, 1000.0, INF]
## Seconds within which another Q tap widens the selection.
const MULTI_TAP_TIME := 0.5
## Mouse travel (screen px) before a click becomes a drag box.
const DRAG_THRESHOLD := 8.0
## Distance (px) between units in a move formation.
const FORMATION_SPACING := 70.0
## Distance (px) between units escorting the player.
const ESCORT_SPACING := 80.0
## Extra distance (px) around a unit's body that still counts as "under the cursor".
const PICK_MARGIN := 12.0
## Seconds an order marker stays visible.
const MARKER_TIME := 0.7
## Seconds between two clicks that make a double-click.
const DOUBLE_CLICK_TIME := 0.35

## Index into SELECT_RADII of the last Q tap.
var _radius_step := 0
## Time (s, engine ticks) of the last Q tap.
var _last_select_time := -10.0
## Whether the left mouse button is held in command mode.
var _pressing := false
## Screen position where the current LMB press started.
var _press_screen := Vector2.ZERO
## World position where the current LMB press started (drag box corner).
var _press_world := Vector2.ZERO
## Unit clicked last in command mode, and when (for double-clicks).
var _last_clicked: Unit
var _last_click_time := -10.0
## Fading markers for issued orders: {pos: Vector2, color: Color, t: float}.
var _markers: Array[Dictionary] = []


## Group of the CommandInput (the minimap gives orders through it).
const GROUP := "command_input"


func _ready() -> void:
	z_index = 90
	add_to_group(GROUP)


## Orders the selected units to `point` (attack what's there, or move).
func order_at(point: Vector2) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		_order_at(point, selection)


func _process(delta: float) -> void:
	for m in _markers:
		m.t -= delta
	_markers.assign(_markers.filter(func(m): return m.t > 0.0))
	if not Input.is_action_pressed("command_mode"):
		_pressing = false
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	if event is InputEventMouseButton and Input.is_action_pressed("command_mode"):
		_handle_command_mouse(event, selection)
		return
	if event.is_action_pressed("select_near"):
		_select_near(selection)
	elif event.is_action_pressed("order_here"):
		_order_at(get_global_mouse_position(), selection)
	elif event.is_action_pressed("order_follow"):
		_order_follow(selection)
	elif event.is_action_pressed("order_hold"):
		_give_all(selection, func(_i, _n): return HoldOrder.new())
	elif event.is_action_pressed("order_return"):
		_give_all(selection, func(_i, _n): return ReturnOrder.new())
	elif event.is_action_pressed("clear_selection") and not selection.get_selected().is_empty():
		selection.clear()
		get_viewport().set_input_as_handled()  # Esc cleared the selection: don't also pause
	else:
		for number in range(1, SelectionManager.GROUP_COUNT + 1):
			if event.is_action_pressed("group_%d" % number):
				if Input.is_action_pressed("command_mode"):
					selection.assign_group(number)
				else:
					selection.recall_group(number)
				return


# --- Selection --------------------------------------------------------------

func _select_near(selection: SelectionManager) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_select_time <= MULTI_TAP_TIME:
		_radius_step = mini(_radius_step + 1, SELECT_RADII.size() - 1)
	else:
		_radius_step = 0
	_last_select_time = now
	selection.select_near(_player_position(), SELECT_RADII[_radius_step], false, _is_combat_unit)


func _handle_command_mouse(event: InputEventMouseButton, selection: SelectionManager) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_press_screen = event.position
			_press_world = get_global_mouse_position()
		elif _pressing:
			_pressing = false
			if event.position.distance_to(_press_screen) < DRAG_THRESHOLD:
				var clicked := _unit_at(get_global_mouse_position(), true)
				var now := Time.get_ticks_msec() / 1000.0
				if clicked and is_instance_valid(_last_clicked) and clicked == _last_clicked \
						and now - _last_click_time <= DOUBLE_CLICK_TIME:
					_select_type_on_screen(clicked, selection, event.shift_pressed)
				else:
					selection.click_select(clicked, event.shift_pressed)
				_last_clicked = clicked
				_last_click_time = now
			else:
				selection.select_in_rect(Rect2(_press_world, get_global_mouse_position() - _press_world), event.shift_pressed)
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_order_at(get_global_mouse_position(), selection)


## Double-click: every unit of the clicked unit's type currently on screen.
func _select_type_on_screen(clicked: Unit, selection: SelectionManager, additive: bool) -> void:
	var view := get_viewport().get_visible_rect()
	var to_world := get_viewport().get_canvas_transform().affine_inverse()
	var area := Rect2(to_world * view.position, Vector2.ZERO).expand(to_world * view.end)
	selection.select_where(func(n): return (n as Unit).stats == clicked.stats and area.has_point(n.global_position), additive)


# --- Orders -----------------------------------------------------------------

## Attack the enemy under `point`, or move there in formation.
func _order_at(point: Vector2, selection: SelectionManager) -> void:
	var enemy: Node2D = _unit_at(point, false)
	if enemy == null:
		enemy = _enemy_building_at(point)
	if enemy:
		_give_all(selection, func(_i, _n): return AttackOrder.new(enemy))
		_mark(enemy.global_position, Color(1, 0.3, 0.3))
		return
	var units := selection.get_selected()
	# Closest unit takes the closest slot, so paths cross less.
	units.sort_custom(func(a, b): return a.global_position.distance_squared_to(point) < b.global_position.distance_squared_to(point))
	var slots := Formation.grid(point, units.size(), FORMATION_SPACING)
	for i in units.size():
		_give(units[i], MoveOrder.new(slots[i]))
	if not units.is_empty():
		_mark(point, Color(0.4, 1, 0.5))


func _order_follow(selection: SelectionManager) -> void:
	var player := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Node2D
	if player == null:
		return
	var slots := Formation.escort(Vector2.ZERO, selection.get_selected().size(), ESCORT_SPACING)
	_give_all(selection, func(i, _n): return FollowOrder.new(player, slots[i]))


## Gives each selected unit the order returned by `make_order(index, unit)`.
func _give_all(selection: SelectionManager, make_order: Callable) -> void:
	var units := selection.get_selected()
	for i in units.size():
		_give(units[i], make_order.call(i, units[i]))


func _give(node: Node2D, order: Order) -> void:
	var ai := (node as Unit).controller as UnitAIController if node is Unit else null
	if ai and ai.accepts_orders():
		ai.give_order(order)


# --- Helpers ----------------------------------------------------------------

## Armed units (Q selects only these, so harvesters aren't pulled off work).
func _is_combat_unit(node: Node2D) -> bool:
	var unit := node as Unit
	return unit != null and (unit.primary != null or unit.secondary != null)


## The unit under `point`: one of ours (`own_team`) or an enemy.
func _unit_at(point: Vector2, own_team: bool) -> Unit:
	var team := _player_team()
	var best: Unit = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or (unit.team == team) != own_team or (not own_team and unit.team == Team.Id.NEUTRAL):
			continue
		var dist := unit.global_position.distance_to(point)
		if dist <= unit.stats.radius + PICK_MARGIN and dist < best_dist:
			best = unit
			best_dist = dist
	return best


## The enemy building under `point`, or null.
func _enemy_building_at(point: Vector2) -> Node2D:
	for node in get_tree().get_nodes_in_group(Foundry.GROUP):
		var foundry := node as Foundry
		if foundry and foundry.team != _player_team() and foundry.contains_point(point):
			return foundry
	return null


func _player_team() -> Team.Id:
	var selection := SelectionManager.of(get_tree())
	return selection.team if selection else Team.Id.BLUE


## The player's tank position, or the screen centre while the player is dead.
func _player_position() -> Vector2:
	var player := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Node2D
	if player:
		return player.global_position
	return get_viewport().get_camera_2d().get_screen_center_position()


func _mark(pos: Vector2, color: Color) -> void:
	_markers.append({pos = pos, color = color, t = MARKER_TIME})


func _draw() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		for node in selection.get_selected():
			var unit := node as Unit
			var r := (unit.stats.radius if unit else 18.0) + 8.0
			draw_arc(node.global_position, r, 0.0, TAU, 24, Color(0.5, 1.0, 0.6, 0.9), 2.0)
	if _pressing:
		var rect := Rect2(_press_world, get_global_mouse_position() - _press_world).abs()
		draw_rect(rect, Color(0.5, 1.0, 0.6, 0.12))
		draw_rect(rect, Color(0.5, 1.0, 0.6, 0.8), false, 1.5)
	for m in _markers:
		var k: float = m.t / MARKER_TIME
		var c: Color = m.color
		c.a = k
		draw_arc(m.pos, lerpf(26.0, 8.0, k), 0.0, TAU, 20, c, 2.0)
