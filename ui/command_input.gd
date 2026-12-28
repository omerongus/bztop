class_name CommandInput
extends Node
## Turns player input into selection changes and Orders for the selected units.
## View-independent: every cursor position goes through the WorldView (ground
## point under the mouse, ground -> screen for box and on-screen selection).
## It draws only the drag box, in screen space; selection rings and order
## markers (see `markers`) are drawn by the view.
##
## Hotkeys (any time):  Q select combat units near you (tap again: wider,
##                      then everything). Harvesters are selected by
##                      click/box or their squad; the Foundry by click
##                      or its tile (E = drive + deploy there,
##                      H = deploy here).
##                      E move to cursor / attack the enemy under it
##                      V switch the move mode (Rush / Sweep, see MoveMode);
##                      hold Alt while ordering to use the other one once
##                      F follow me   H hold   G return to base
##                      Esc clear selection (pauses when nothing is selected)
##                      F1..F8 select squad   Ctrl+F1..F8 make the
##                      selection a squad that stays together
## Constructors:        Z / C / T place a Gun Tower / Scrap Silo / Tech Center
##                      (LMB or E confirms, Shift keeps placing, RMB / Esc
##                      cancels; weapons hold fire meanwhile).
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
## Seconds an order acknowledgement stays visible.
const ACK_TIME := 1.2
## Seconds between two clicks that make a double-click.
const DOUBLE_CLICK_TIME := 0.35

## Emitted when the player switches the move mode.
signal move_mode_changed(mode: MoveMode.Id)

## Mode of the player's move orders (V switches; Alt = the other one, once).
var move_mode := MoveMode.Id.SWEEP

## Index into SELECT_RADII of the last Q tap.
var _radius_step := 0
## Time (s, engine ticks) of the last Q tap.
var _last_select_time := -10.0
## Whether the left mouse button is held in command mode.
var _pressing := false
## Screen position where the current LMB press started (drag box corner).
var _press_screen := Vector2.ZERO
## Screen-space layer showing the drag box.
var _box_layer: CanvasLayer
var _box: Control
## Unit clicked last in command mode, and when (for double-clicks).
var _last_clicked: Unit
var _last_click_time := -10.0
## Fading markers for issued orders: {pos: Vector2 (ground), color: Color,
## t: float seconds left}. Drawn by the view.
var markers: Array[Dictionary] = []
## Order acknowledgements, one per unit that took an order (drawn by the
## view as a fading line from the unit to what it was told to go to,
## follow or attack, plus the order's name): {unit: Node2D, label: String,
## color: Color, target: Node2D, Vector2 or null, t: float seconds left}.
## See Order.feedback().
var acks: Array[Dictionary] = []
## Structure being placed with the cursor for the selected Constructor(s)
## (null = not placing). The view draws it at `placement_point`.
var placing: BuildableData
## Ground point under the cursor while placing.
var placement_point := Vector2.ZERO
## Why the structure can't go at placement_point ("" = it can).
var placement_problem := ""


## Group of the CommandInput (the minimap gives orders through it).
const GROUP := "command_input"


func _ready() -> void:
	add_to_group(GROUP)
	_box_layer = CanvasLayer.new()
	_box_layer.layer = 8  # the drag box stays sharp, above the screen effects
	add_child(_box_layer)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.draw.connect(_draw_box)
	_box_layer.add_child(_box)


static func of(tree: SceneTree) -> CommandInput:
	return tree.get_first_node_in_group(GROUP) as CommandInput if tree else null


## Whether the player is placing a structure (weapons hold fire meanwhile).
static func is_placing(tree: SceneTree) -> bool:
	var input := of(tree)
	return input != null and input.placing != null


## Starts placing `item` for the selected Constructors (LMB / E places it,
## Shift keeps placing, RMB / Esc stops).
func begin_placement(item: BuildableData) -> void:
	if selected_constructors().is_empty():
		return
	placing = item
	_update_placement()


func cancel_placement() -> void:
	placing = null


## Constructors in the selection.
func selected_constructors() -> Array[Unit]:
	var result: Array[Unit] = []
	var selection := SelectionManager.of(get_tree())
	if selection:
		for node in selection.get_selected():
			var unit := node as Unit
			if unit and (unit.controller is ConstructorController or (NetSession.is_guest(get_tree()) and Builder.of(unit) != null)):
				result.append(unit)  # (online guest: copies have no controller)
	return result


func _update_placement() -> void:
	var builders := selected_constructors()
	if builders.is_empty():
		placing = null
		return
	placement_point = _mouse_ground()
	placement_problem = Builder.site_problem(builders[0], placing, placement_point)
	if TutorialDirector.forbids(get_tree(), _player_team(), placing):
		placement_problem = "not yet in this mission"
	if placement_problem == "" and not Visibility.player_explored(get_tree(), placement_point):
		placement_problem = "unexplored ground"
	var economy := Economy.of(get_tree())
	if placement_problem == "" and economy and not economy.can_afford(_player_team(), placing.cost):
		placement_problem = "not enough scrap"


## Gives the BuildOrder to the free selected Constructor closest to the site.
func _confirm_placement(keep_placing: bool) -> void:
	_update_placement()
	if placing == null:
		return
	if placement_problem != "":
		EventBus.alert_raised.emit("Can't build here: " + placement_problem, Vector2.INF, true)
		return
	var builders := selected_constructors()
	if NetSession.is_guest(get_tree()):  # the host's Constructor takes the job
		builders.sort_custom(func(a: Unit, b: Unit):
			return a.global_position.distance_squared_to(placement_point) < b.global_position.distance_squared_to(placement_point))
		var sync := NetSync.of(get_tree())
		if sync:
			sync.send_order(builders[0], BuildOrder.new(placing, placement_point))
		_mark(placement_point, Color(0.95, 0.8, 0.3))
		if not keep_placing:
			placing = null
		return
	builders.sort_custom(func(a: Unit, b: Unit):
		var a_busy := (a.controller as ConstructorController).job != null
		var b_busy := (b.controller as ConstructorController).job != null
		if a_busy != b_busy:
			return b_busy
		return a.global_position.distance_squared_to(placement_point) < b.global_position.distance_squared_to(placement_point))
	var ai := builders[0].controller as ConstructorController
	var build := BuildOrder.new(placing, placement_point)
	ai.give_order(build)
	if ai.job == placing:
		_acknowledge(builders[0], ai, build)
	if ai.job == placing and ai.site == placement_point:
		_mark(placement_point, Color(0.95, 0.8, 0.3))
	else:
		EventBus.alert_raised.emit("Can't build here: " + ai.last_error, Vector2.INF, true)
	if not keep_placing:
		placing = null


func set_move_mode(mode: MoveMode.Id) -> void:
	move_mode = mode
	move_mode_changed.emit(mode)


## The mode for an order given now: `move_mode`, or the other one while Alt is held.
func order_mode() -> MoveMode.Id:
	return MoveMode.other(move_mode) if Input.is_key_pressed(KEY_ALT) else move_mode


## Orders the selected units to `point` (attack what's there, or move).
func order_at(point: Vector2) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		_order_at(point, selection)


func _process(delta: float) -> void:
	for m in markers:
		m.t -= delta
	markers.assign(markers.filter(func(m): return m.t > 0.0))
	for a in acks:
		a.t -= delta
	acks.assign(acks.filter(func(a): return a.t > 0.0 and is_instance_valid(a.unit)))
	if not Input.is_action_pressed("command_mode"):
		_pressing = false
	if placing:
		_update_placement()
	_box.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return
	if placing and _handle_placement_input(event):
		get_viewport().set_input_as_handled()
		return
	for number in range(1, 5):
		if event.is_action_pressed("construct_%d" % number):
			_start_construct(number - 1)
			return
	if event is InputEventMouseButton and Input.is_action_pressed("command_mode"):
		_handle_command_mouse(event, selection)
		return
	if event.is_action_pressed("select_near"):
		_select_near(selection)
	elif event.is_action_pressed("order_here"):
		_order_at(_mouse_ground(), selection)
	elif event.is_action_pressed("move_mode_toggle"):
		set_move_mode(MoveMode.other(move_mode))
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
					selection.recall_group(number, event.shift_pressed)
				return


## Placement mode input. Returns true when the event was used.
func _handle_placement_input(event: InputEvent) -> bool:
	var mouse := event as InputEventMouseButton
	if (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("order_here"):
		_confirm_placement(Input.is_key_pressed(KEY_SHIFT))
		return true
	if (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT) or event.is_action_pressed("clear_selection"):
		cancel_placement()
		return true
	return false


## Z / C / T: place the selected Constructor's first / second / third structure.
func _start_construct(index: int) -> void:
	var builders := selected_constructors()
	if builders.is_empty():
		return
	var builder := Builder.of(builders[0])
	if builder and index < builder.structures.size():
		begin_placement(builder.structures[index])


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
			_press_screen = _mouse_screen()
		elif _pressing:
			_pressing = false
			if _mouse_screen().distance_to(_press_screen) < DRAG_THRESHOLD:
				var clicked := _unit_at(_mouse_ground(), true)
				var now := Time.get_ticks_msec() / 1000.0
				if clicked and is_instance_valid(_last_clicked) and clicked == _last_clicked \
						and now - _last_click_time <= DOUBLE_CLICK_TIME:
					_select_type_on_screen(clicked, selection, event.shift_pressed)
				else:
					selection.click_select(clicked, event.shift_pressed)
				_last_clicked = clicked
				_last_click_time = now
			else:
				# The Foundry is only selected on purpose (click it or its
				# tile), so a box over the army never drags the base along.
				_select_on_screen(Rect2(_press_screen, Vector2.ZERO).expand(_mouse_screen()), selection, event.shift_pressed,
					func(n): return not n is MobileBuilding)
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_order_at(_mouse_ground(), selection)


## Double-click: every unit of the clicked unit's type currently on screen.
func _select_type_on_screen(clicked: Unit, selection: SelectionManager, additive: bool) -> void:
	_select_on_screen(get_viewport().get_visible_rect(), selection, additive,
		func(n): return (n as Unit).stats == clicked.stats)


## Selects the units shown inside the screen rectangle `screen_rect` that pass
## `accept(unit)`. Works in any view: positions are projected to the screen.
func _select_on_screen(screen_rect: Rect2, selection: SelectionManager, additive: bool, accept: Callable) -> void:
	var view := WorldView.of(get_tree())
	if view == null:
		return
	selection.select_where(func(n): return accept.call(n) and screen_rect.has_point(view.ground_to_screen(n.global_position)), additive)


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
	var mode := order_mode()
	for i in units.size():
		_give(units[i], MoveOrder.new(slots[i], mode))
	if not units.is_empty():
		_mark(point, MoveMode.color(mode))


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
	if NetSession.is_guest(get_tree()):  # the host's unit takes the order
		var sync := NetSync.of(get_tree())
		if sync and node is Unit and (node as Unit).net_commandable:
			sync.send_order(node as Unit, order)
		return
	var ai := (node as Unit).controller as UnitAIController if node is Unit else null
	if ai and ai.accepts_orders():
		ai.give_order(order)
		_acknowledge(node, ai, order)


## Records the feedback of `order`, just given to `node` (replaces the unit's previous one).
func _acknowledge(node: Node2D, ai: UnitAIController, order: Order) -> void:
	acks.assign(acks.filter(func(a): return a.unit != node))
	var info := order.feedback(ai)
	info.unit = node
	info.t = ACK_TIME
	info.pointed = info.target != null  # stays true if the target dies meanwhile
	acks.append(info)


# --- Helpers ----------------------------------------------------------------

## Armed, mobile units (Q selects only these, so harvesters, constructors and
## gun towers aren't pulled along).
func _is_combat_unit(node: Node2D) -> bool:
	var unit := node as Unit
	return unit != null and unit.is_armed() and unit.is_mobile()


## The unit under `point`: one of ours (`own_team`) or an enemy.
func _unit_at(point: Vector2, own_team: bool) -> Unit:
	var team := _player_team()
	var best: Unit = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or (unit.team == team) != own_team or (not own_team and unit.team == Team.Id.NEUTRAL):
			continue
		if not own_team and not Visibility.team_sees(get_tree(), team, unit.global_position):
			continue  # hidden by the fog of war
		var dist := unit.global_position.distance_to(point)
		if dist <= unit.stats.radius + PICK_MARGIN and dist < best_dist:
			best = unit
			best_dist = dist
	return best


## The enemy building under `point`, or null.
func _enemy_building_at(point: Vector2) -> Node2D:
	for node in get_tree().get_nodes_in_group(MobileBuilding.GROUP):
		var building := node as MobileBuilding
		if building and building.team != _player_team() and building.contains_point(point) \
				and Visibility.team_explored(get_tree(), _player_team(), building.global_position):
			return building
	return null


func _player_team() -> Team.Id:
	var selection := SelectionManager.of(get_tree())
	return selection.team if selection else Team.Id.BLUE


## The player's tank position, or the screen centre while the player is dead.
func _player_position() -> Vector2:
	var player := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Node2D
	if player:
		return player.global_position
	var view := WorldView.of(get_tree())
	return view.screen_to_ground(get_viewport().get_visible_rect().get_center()) if view else Vector2.ZERO


func _mark(pos: Vector2, color: Color) -> void:
	markers.append({pos = pos, color = color, t = MARKER_TIME})


func _mouse_screen() -> Vector2:
	return get_viewport().get_mouse_position()


func _mouse_ground() -> Vector2:
	var view := WorldView.of(get_tree())
	return view.mouse_ground() if view else Vector2.ZERO


## Drag box, in screen space.
func _draw_box() -> void:
	if not _pressing:
		return
	var rect := Rect2(_press_screen, Vector2.ZERO).expand(_mouse_screen())
	_box.draw_rect(rect, Color(0.5, 1.0, 0.6, 0.12))
	_box.draw_rect(rect, Color(0.5, 1.0, 0.6, 0.8), false, 1.5)
