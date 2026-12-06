@tool
class_name HealthComponent
extends Node
## Hit points. Emits `damaged` on every hit and `died` exactly once.

## Emitted on every hit, with the damage actually applied and who caused it (may be null).
signal damaged(amount: float, source: Node)
## Emitted when health is restored, with the amount actually healed.
signal healed(amount: float)
## Emitted once, when health reaches 0.
signal died

## Health when fully repaired (set from UnitStats.max_health by the Unit).
@export var max_health := 100.0
## Health right now, between 0 and max_health.
var current := 100.0
## True once health reached 0; dead components ignore damage and healing.
var is_dead := false
## True while damage is ignored (see protect()).
var invulnerable := false


func setup(new_max: float) -> void:
	max_health = new_max
	current = new_max
	is_dead = false


## Ignores all damage for `seconds` (game time), e.g. a pilot just ejected.
func protect(seconds: float) -> void:
	invulnerable = true
	await get_tree().create_timer(seconds, false).timeout
	invulnerable = false


## Returns the damage actually applied.
func take_damage(amount: float, source: Node = null) -> float:
	if is_dead or invulnerable or amount <= 0.0:
		return 0.0
	var applied := minf(amount, current)
	current -= applied
	damaged.emit(applied, source)
	if current <= 0.0:
		is_dead = true
		died.emit()
	return applied


## Returns the health actually restored.
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var applied := minf(amount, max_health - current)
	current += applied
	if applied > 0.0:
		healed.emit(applied)
	return applied


func ratio() -> float:
	return current / max_health if max_health > 0.0 else 0.0


## Convention: a unit's health lives in a child named "Health".
static func of(node: Node) -> HealthComponent:
	return node.get_node_or_null("Health") as HealthComponent if node else null
