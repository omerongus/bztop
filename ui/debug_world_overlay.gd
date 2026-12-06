extends Node2D
## F3 world-space debug: AI state above each AI unit and its navigation path.

const FONT_SIZE := 12


func _ready() -> void:
	z_index = 100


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
		var label := String(ai.state_id())
		if ai.has_target():
			label += " → %s" % ai.target.name
			draw_line(unit.global_position, ai.aim_point, Color(color, 0.25), 1.0)
		draw_string(font, unit.global_position + Vector2(-40, 46), label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
		if unit.nav_agent and not unit.nav_agent.is_navigation_finished():
			var path := unit.nav_agent.get_current_navigation_path()
			if path.size() > 1:
				draw_polyline(path, Color(color, 0.5), 1.5)
