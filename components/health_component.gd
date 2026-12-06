@tool
class_name HealthComponent
extends Node
## Hit points. Emits `damaged` on every hit and `died` exactly once.

signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died

@export var max_health := 100.0
var current := 100.0
var is_dead := false


func setup(new_max: float) -> void:
	max_health = new_max
	current = new_max
	is_dead = false


## Returns the damage actually applied.
func take_damage(amount: float, source: Node = null) -> float:
	if is_dead or amount <= 0.0:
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
