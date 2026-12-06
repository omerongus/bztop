class_name ServiceAura
extends Node2D
## Repairs and rearms friendly units inside `radius` (team taken from the
## parent, e.g. a Foundry). Later reusable for service bays.

## Units within this distance (px) of the aura's centre are serviced.
@export var radius := 220.0
## Health restored per second to each unit inside.
@export var repair_per_second := 6.0
## Ammo restored per second to each unit inside.
@export var rearm_per_second := 25.0


func _physics_process(delta: float) -> void:
	var team = get_parent().get("team")
	if team == null:
		return
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or unit.team != team or unit.global_position.distance_to(global_position) > radius:
			continue
		unit.health.heal(repair_per_second * delta)
		if unit.ammo:
			unit.ammo.refill(rearm_per_second * delta)


func _draw() -> void:
	var color := Color(0.4, 1.0, 0.6, 0.12)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, color, 2.0)
	var font := ThemeDB.fallback_font
	var text := "REPAIR + REARM"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, Vector2(-width * 0.5, radius + 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(color, 0.4))
