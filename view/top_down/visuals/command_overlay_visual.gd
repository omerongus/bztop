class_name CommandOverlayVisual
extends Node2D
## Top-down feedback for CommandInput (owned by TopDownView): rings around
## selected units and their standing order (move route, colour = MoveMode;
## a tether to the unit they follow or attack; a hold bracket), fading
## markers where orders were given, order acknowledgements (a line from each
## unit to what it was told to go to / follow / attack, the order's name,
## a pulse on a followed or attacked unit; see Order.feedback), the vehicle a pilot on
## foot can get into (Crew), the structure
## being placed and the player's construction sites (with progress). The drag box
## is drawn by CommandInput itself, in screen space (view-independent).

## Selection ring colour.
const RING_COLOR := Color(0.5, 1.0, 0.6, 0.9)
## Off-screen markers stay this far (screen px) inside the screen edges, clear
## of the HUD: left, top, right, bottom (the bottom has the panels and minimap).
const EDGE_MARGINS := Vector4(40.0, 70.0, 40.0, 190.0)
## Seconds an urgent alert keeps its edge marker.
const ALERT_MARKER_TIME := 5.0
## Partner tag and pings (co-op).
const PARTNER_COLOR := Color(0.55, 0.9, 1.0)
## Rings of the mission's objective and of its side goals.
const OBJECTIVE_COLOR := Color(1.0, 0.72, 0.25)
const SIDE_GOAL_COLOR := Color(0.85, 0.85, 0.72)


func _ready() -> void:
	z_index = 90


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var selection := SelectionManager.of(get_tree())
	if selection:
		for node in selection.get_selected():
			var unit := node as Unit
			var r := (unit.stats.radius if unit else 18.0) + 8.0
			draw_arc(node.global_position, r, 0.0, TAU, 24, RING_COLOR, 2.0)
			if unit:
				_draw_standing_order(unit)
	_draw_tutorial_objective()
	_draw_offscreen_selection(selection)
	_draw_offscreen_alerts()
	_draw_construction_sites()
	_draw_board_prompt()
	_draw_partner()
	var input := CommandInput.of(get_tree())
	if input == null:
		return
	if input.placing:
		var ok := input.placement_problem == ""
		var color := Color(0.4, 1.0, 0.5) if ok else Color(1.0, 0.35, 0.3)
		var radius := input.placing.footprint_radius
		draw_circle(input.placement_point, radius, Color(color, 0.18))
		draw_arc(input.placement_point, radius, 0.0, TAU, 32, color, 2.0)
		var label := "%s  %d" % [input.placing.display_name, input.placing.cost]
		if not ok:
			label += "  ·  " + input.placement_problem
		draw_string(ThemeDB.fallback_font, input.placement_point + Vector2(-radius, -radius - 8.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
	for marker in input.markers:
		var k: float = marker.t / CommandInput.MARKER_TIME
		var c: Color = marker.color
		c.a = k
		draw_arc(marker.pos, lerpf(26.0, 8.0, k), 0.0, TAU, 20, c, 2.0)
	_draw_acks(input)


## A fresh order: a line from each unit to its target that fades out, a
## bracket on units told to hold, a pulse on a followed / attacked unit and
## the order's name once per target.
func _draw_acks(input: CommandInput) -> void:
	var font := ThemeDB.fallback_font
	var labelled := {}
	for ack in input.acks:
		var unit: Node2D = ack.unit
		var k: float = ack.t / CommandInput.ACK_TIME
		var color: Color = ack.color
		var target = ack.target
		var target_pos: Variant = null
		if target is Node2D and is_instance_valid(target):
			target_pos = (target as Node2D).global_position
		elif target is Vector2:
			target_pos = target
		var label_at: Vector2 = unit.global_position + Vector2(0, -_radius(unit) - 18.0)
		if target_pos != null:
			_draw_arrow(unit.global_position, target_pos, Color(color, 0.85 * k), _radius(unit))
			var target_radius := 0.0
			if target is Node2D:
				target_radius = _radius(target)
				draw_arc(target_pos, target_radius + 10.0 + (1.0 - k) * 30.0, 0.0, TAU, 32, Color(color, k), 2.5)
			if not ack.get("label_on_unit", false):
				label_at = target_pos + Vector2(0, -target_radius - 22.0)
			_draw_offscreen_marker(target_pos, color)
		elif ack.pointed:
			continue  # its target is gone
		else:
			_draw_bracket(unit.global_position, _radius(unit) + 6.0 + (1.0 - k) * 8.0, Color(color, k))
		var key := "%s@%s" % [ack.label, (label_at / 160.0).round()]  # one name per group
		if not labelled.has(key):
			labelled[key] = true
			_centered(font, label_at, ack.label, 13, Color(color, minf(1.0, k * 1.5)))


## Line from `from` (leaving a unit of radius `skip`) to `to`, with a head at `to`.
func _draw_arrow(from: Vector2, to: Vector2, color: Color, skip: float) -> void:
	var dir := to - from
	var length := dir.length()
	if length < skip + 8.0:
		return
	dir /= length
	draw_line(from + dir * skip, to, color, 2.0)
	var side := dir.orthogonal() * 6.0
	draw_colored_polygon(PackedVector2Array([to, to - dir * 12.0 + side, to - dir * 12.0 - side]), color)


## Co-op: the partner's name tag over their body, and both players' pings (a
## ring on the ground, or an edge marker while it is off-screen).
func _draw_partner() -> void:
	var sync := NetSync.of(get_tree())
	if sync == null:
		return
	var partner := sync.partner()
	if partner:
		_centered(ThemeDB.fallback_font, partner.global_position + Vector2(0, -_radius(partner) - 26.0),
			"PARTNER", 12, PARTNER_COLOR)
	for ping in sync.pings:
		var left: float = 1.0 - ping.age / NetSync.PING_TIME
		var wave := fmod(float(ping.age), 1.0)
		draw_arc(ping.at, 10.0 + 34.0 * wave, 0.0, TAU, 32, Color(PARTNER_COLOR, left * (1.0 - wave)), 3.0)
		draw_circle(ping.at, 5.0, Color(PARTNER_COLOR, left))
		_draw_offscreen_marker(ping.at, PARTNER_COLOR, "PING")


## The objective of the mission's step (amber) and of its open side goals (pale).
func _draw_tutorial_objective() -> void:
	var director := TutorialDirector.of(get_tree())
	if director == null or director.current_step() == null:
		return
	for goal in director.side_goals():
		if not goal in director.side_done:
			_draw_objective(director.marker_named(goal.marker), SIDE_GOAL_COLOR, "OPTIONAL")
	_draw_objective(director.marker_position(), OBJECTIVE_COLOR, "OBJECTIVE")


## A pulsing ring with a name, and an edge marker while it is off-screen.
func _draw_objective(at: Vector2, color: Color, title: String) -> void:
	if not at.is_finite():
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)
	draw_arc(at, 60.0 + pulse * 10.0, 0.0, TAU, 40, Color(color, 0.5 + 0.4 * pulse), 3.0)
	draw_arc(at, TutorialChecks.REACH_RADIUS, 0.0, TAU, 40, Color(color, 0.2), 1.5)
	_centered(ThemeDB.fallback_font, at + Vector2(0, -80), title, 13, color)
	var view := WorldView.of(get_tree())
	var on_screen := view != null and get_viewport().get_visible_rect().grow(-30.0).has_point(view.ground_to_screen(at))
	if not on_screen:
		_draw_offscreen_marker(at, color, title)  # edge marker only when the ring is out of sight


## Selected units off-screen: one edge marker per direction (16 sectors),
## pointing at their middle, labelled with the unit or the count.
func _draw_offscreen_selection(selection: SelectionManager) -> void:
	var inner := _marker_area()
	if selection == null or inner.size.x <= 0.0:
		return
	var sectors := {}  # sector -> [units]
	for node in selection.get_selected():
		var unit := node as Unit
		if unit == null or inner.has_point(unit.global_position):
			continue
		var sector := wrapi(roundi((unit.global_position - inner.get_center()).angle() / (TAU / 16.0)), 0, 16)
		if not sectors.has(sector):
			sectors[sector] = []
		sectors[sector].append(unit)
	for units in sectors.values():
		var middle := Vector2.ZERO
		for unit in units:
			middle += unit.global_position
		middle /= units.size()
		var tag: String = units[0].stats.display_name.to_upper() if units.size() == 1 else "%d UNITS" % units.size()
		_draw_offscreen_marker(middle, RING_COLOR, tag)


## Urgent alerts of the last few seconds that happened off-screen.
func _draw_offscreen_alerts() -> void:
	var history := AlertHistory.of(get_tree())
	if history == null:
		return
	for entry in history.recent(ALERT_MARKER_TIME, true):
		var at: Vector2 = entry.position
		if at.is_finite():
			_draw_offscreen_marker(at, Color(1.0, 0.35, 0.28), "!")


## The ground area markers stay inside (the screen minus the HUD margins).
func _marker_area() -> Rect2:
	var view := WorldView.of(get_tree())
	if view == null:
		return Rect2()
	var area := view.visible_ground_area()
	var rect := Rect2(area[0], Vector2.ZERO)
	for point in area:
		rect = rect.expand(point)
	var per_pixel := rect.size.x / maxf(get_viewport().get_visible_rect().size.x, 1.0)
	return rect.grow_individual(-EDGE_MARGINS.x * per_pixel, -EDGE_MARGINS.y * per_pixel,
		-EDGE_MARGINS.z * per_pixel, -EDGE_MARGINS.w * per_pixel)


## When `target` is off-screen: an arrowhead at the screen edge pointing at
## it, with `label` (or the distance), so far-away things can be found.
func _draw_offscreen_marker(target: Vector2, color: Color, label := "") -> void:
	var inner := _marker_area()
	if inner.has_point(target) or inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	var center := inner.get_center()
	var dir := target - center
	var tx := INF if is_zero_approx(dir.x) else inner.size.x * 0.5 / absf(dir.x)
	var ty := INF if is_zero_approx(dir.y) else inner.size.y * 0.5 / absf(dir.y)
	var at := center + dir * minf(tx, ty)
	var forward := dir.normalized()
	var side := forward.orthogonal() * 9.0
	draw_colored_polygon(PackedVector2Array([at + forward * 14.0, at - forward * 6.0 + side, at - forward * 6.0 - side]), Color(color, 0.9))
	var distance := "%d m" % roundi(target.distance_to(center) * WorldView.METRES_PER_PX)
	var text := distance if label == "" else "%s  %s" % [label, distance]
	_centered(ThemeDB.fallback_font, at - forward * 26.0 + Vector2(0, 4), text, 11, Color(color, 0.9))


## Four corner marks around `center` (the "hold here" sign).
func _draw_bracket(center: Vector2, half: float, color: Color) -> void:
	var arm := half * 0.45
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c: Vector2 = center + corner * half
		draw_line(c, c - Vector2(corner.x, 0) * arm, color, 2.0)
		draw_line(c, c - Vector2(0, corner.y) * arm, color, 2.0)


## Body radius of a unit (or a deployed building), for spacing the marks.
func _radius(node: Node2D) -> float:
	if node is MobileBuilding and (node as MobileBuilding).is_deployed():
		return (node as MobileBuilding).size.x * 0.5
	var unit := node as Unit
	return unit.stats.radius if unit and unit.stats else 18.0


func _centered(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## What a selected unit is doing on orders: its move route, a tether to the
## unit it follows or the target it was told to attack, or a hold bracket.
func _draw_standing_order(unit: Unit) -> void:
	var ai := unit.controller as UnitAIController
	if ai == null:
		return
	if ai.move_active:
		_draw_route(unit)
		_draw_offscreen_marker(ai.move_goal, MoveMode.color(ai.move_mode))
	elif ai.leader and is_instance_valid(ai.leader):
		draw_dashed_line(unit.global_position, ai.leader.global_position, Color(Order.FOLLOW_COLOR, 0.4), 1.5, 8.0)
	elif ai.target_locked and ai.has_target():
		draw_dashed_line(unit.global_position, ai.target_position(), Color(Order.ATTACK_COLOR, 0.5), 1.5, 8.0)
	elif ai.hold_override:
		_draw_bracket(unit.global_position, unit.stats.radius + 6.0, Color(Order.HOLD_COLOR, 0.6))


## Where a selected unit is heading: its fastest route (RUSH) or a line to
## the goal (SWEEP), dashed in the mode's colour.
func _draw_route(unit: Unit) -> void:
	var ai := unit.controller as UnitAIController
	if ai == null or not ai.move_active:
		return
	var points := PackedVector2Array([unit.global_position])
	var route := ai.current_route() if ai.move_mode == MoveMode.Id.RUSH else PackedVector2Array()
	points.append_array(route if not route.is_empty() else PackedVector2Array([ai.move_goal]))
	var color := Color(MoveMode.color(ai.move_mode), 0.55)
	for i in points.size() - 1:
		draw_dashed_line(points[i], points[i + 1], color, 1.5, 10.0)
	draw_circle(points[points.size() - 1], 4.0, color)


## The player's Constructors' jobs: a dashed footprint and a progress arc.
func _draw_construction_sites() -> void:
	var team := Visibility.player_team(get_tree())
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		var ai := unit.controller as ConstructorController if unit else null
		if ai == null or ai.job == null or unit.team != team:
			continue
		var radius := ai.job.footprint_radius
		var color := Color(0.95, 0.8, 0.3)
		var segments := 16
		for i in segments:
			if i % 2 == 0:
				draw_arc(ai.site, radius, TAU * i / segments, TAU * (i + 1) / segments, 4, Color(color, 0.7), 1.5)
		if ai.progress > 0.0:
			draw_arc(ai.site, radius + 5.0, -PI / 2, -PI / 2 + TAU * ai.job_ratio(), 32, color, 3.0)


## On foot: a pulsing ring and "Space: get in" on the vehicle the pilot would board.
func _draw_board_prompt() -> void:
	var pilot := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	if pilot == null or not pilot.stats.on_foot:
		return
	var vehicle := Crew.nearest_boardable(pilot)
	if vehicle == null:
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
	var color := Color(0.5, 1.0, 0.6, 0.6 + 0.4 * pulse)
	draw_arc(vehicle.global_position, vehicle.stats.radius + 10.0 + pulse * 4.0, 0.0, TAU, 28, color, 2.0)
	_centered(ThemeDB.fallback_font, vehicle.global_position + Vector2(0, -vehicle.stats.radius - 22.0), KeyBindings.fill("{hop_out}: get in"), 12, color)
