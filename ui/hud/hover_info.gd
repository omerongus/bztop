class_name HoverInfo
extends PanelContainer
## A small card beside the cursor naming the unit or building under it:
## team and name, health, and for your own units what they are doing
## (their order). Top-down view only; hidden over HUD panels.

## Extra pick radius (px) around a unit's own radius.
const PICK_SLACK := 6.0

var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudTheme._box(HudTheme.PANEL_COLOR, HudTheme.ACCENT, 3.0))
	_label = HudTheme.label("", true)
	add_child(_label)
	visible = false


func _process(_delta: float) -> void:
	var unit := _unit_under_mouse()
	visible = unit != null
	if unit == null:
		return
	_label.text = describe(unit, Hud.player_team(get_tree()))
	reset_size()
	var mouse := get_parent_control().get_local_mouse_position() if get_parent_control() else get_global_mouse_position()
	position = mouse + Vector2(18, 14)
	var limit := get_parent_control().size if get_parent_control() else get_viewport_rect().size
	position = position.clamp(Vector2.ZERO, limit - size)


## Card text for `unit` as seen by `viewer` (its team).
static func describe(unit: Unit, viewer: Team.Id) -> String:
	var shown := unit.look_team()
	var side: String = "YOUR" if unit.team == viewer else Team.Id.keys()[shown]
	var lines := ["%s %s" % [side, unit.stats.display_name.to_upper()],
		"HULL %d / %d" % [ceili(unit.health.current - 0.01), roundi(unit.health.max_health)]]
	if unit.team != viewer and unit.stats.front_damage < 1.0:
		lines.append("SHIELDED FRONT")
	if unit.team != viewer and unit.stats.rear_damage > 1.0:
		lines.append("WEAK REAR")
	if unit.team == viewer:
		if unit.is_player_controlled():
			lines.append("you")
		elif unit is MobileBuilding:
			var building := unit as MobileBuilding
			var mode: String = MobileBuilding.Mode.keys()[building.mode]
			var queue := building.production.items.size()
			lines.append(mode + ("  ·  queue %d" % queue if queue > 0 else ""))
		elif unit.cockpit and unit.cockpit.is_empty():
			lines.append(KeyBindings.fill("EMPTY: {hop_out} to get in"))
		elif unit.controller is UnitAIController:
			var order := (unit.controller as UnitAIController).order_label()
			lines.append(order.to_upper() if order != "" else "IDLE")
	elif unit.cockpit and unit.cockpit.is_empty():
		lines.append(KeyBindings.fill("EMPTY: steal it ({hop_out})"))
	return "\n".join(lines)


func _unit_under_mouse() -> Unit:
	var tree := get_tree()
	if Hud.blocks_mouse(get_viewport()):
		return null
	var point := WorldView.mouse_on_ground(self)
	var best: Unit = null
	var best_distance := INF
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or not Visibility.player_sees_node(tree, unit):
			continue
		var distance := unit.global_position.distance_to(point)
		if distance <= unit.stats.radius + PICK_SLACK and distance < best_distance:
			best = unit
			best_distance = distance
	return best
