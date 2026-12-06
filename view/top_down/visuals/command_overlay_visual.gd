class_name CommandOverlayVisual
extends Node2D
## Top-down feedback for CommandInput (owned by TopDownView): rings around
## selected units and the route of their move orders (colour = MoveMode),
## fading markers where orders were given, the structure
## being placed and the player's construction sites (with progress). The drag box
## is drawn by CommandInput itself, in screen space (view-independent).

## Selection ring colour.
const RING_COLOR := Color(0.5, 1.0, 0.6, 0.9)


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
				_draw_route(unit)
	_draw_construction_sites()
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
