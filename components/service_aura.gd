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
## Off = no repairs (e.g. while the Foundry is packed).
var enabled := true


func _physics_process(delta: float) -> void:
	if not enabled or NetSession.is_guest(get_tree()):
		return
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
