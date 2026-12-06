class_name DebugOverlayVisual
extends Node2D
## Top-down F12 world-space debug (owned by TopDownView): for each AI unit,
## its state, target, aim line, view cone, awareness radius, last known target
## position and nav path.

## Label font size in pixels.
const FONT_SIZE := 12
## Points used to draw the view-cone arc.
const ARC_POINTS := 24


func _ready() -> void:
	z_index = 100
	visible = false  # F12 shows it together with the debug HUD


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		visible = not visible


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		var ai := unit.controller as UnitAIController if unit else null
		if ai == null:
			continue
		var color := Team.color_of(unit.team).lightened(0.5)
		var pos := unit.global_position
		_draw_perception(ai, pos, color)
		var label := String(ai.state_id())
		if ai.order_label() != "":
			label += " {%s}" % ai.order_label()
		if ai.has_target():
			label += " → %s%s" % [ai.target.name, "" if ai.target_visible else " (lost)"]
			draw_line(pos, ai.aim_point, Color(color, 0.25), 1.0)
			if not ai.target_visible:
				draw_circle(ai.last_known_position, 8.0, Color(color, 0.6), false, 1.5)
		if unit.cargo and not unit.cargo.direct_deposit:
			label += " [%d/%d]" % [unit.cargo.amount, unit.cargo.capacity]
			var harvester := ai as HarvesterController
			if harvester and is_instance_valid(harvester.scrap_target):
				draw_line(pos, harvester.scrap_target.global_position, Color(0.8, 0.75, 0.55, 0.4), 1.0)
		draw_string(font, pos + Vector2(-40, 46), label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
		if unit.nav_agent and not unit.nav_agent.is_navigation_finished():
			var path := unit.nav_agent.get_current_navigation_path()
			if path.size() > 1:
				draw_polyline(path, Color(color, 0.5), 1.5)


func _draw_perception(ai: UnitAIController, pos: Vector2, color: Color) -> void:
	var p := ai.profile
	var cone_color := Color(color, 0.18)
	if p.awareness_radius > 0.0:
		draw_arc(pos, p.awareness_radius, 0.0, TAU, ARC_POINTS, cone_color, 1.0)
	var facing := ai.unit.turret.global_rotation
	if p.view_angle_deg >= 360.0:
		draw_arc(pos, p.sight_range, 0.0, TAU, ARC_POINTS * 2, cone_color, 1.0)
		return
	var half := deg_to_rad(p.view_angle_deg) * 0.5
	draw_arc(pos, p.sight_range, facing - half, facing + half, ARC_POINTS, cone_color, 1.0)
	draw_line(pos, pos + Vector2.from_angle(facing - half) * p.sight_range, cone_color, 1.0)
	draw_line(pos, pos + Vector2.from_angle(facing + half) * p.sight_range, cone_color, 1.0)
