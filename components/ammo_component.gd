@tool
class_name AmmoComponent
extends Node
## Shared ammo pool for all of a unit's weapons. Regenerates slowly.

## Emitted whenever the ammo amount changes.
signal changed(current: float, maximum: float)

## Capacity of the pool (set from UnitStats.max_ammo by the Unit).
@export var max_ammo := 200.0
## Ammo regained per second, everywhere on the map.
@export var regen_per_second := 4.0
## Ammo available right now.
var current := 200.0


func setup(new_max: float, regen: float) -> void:
	max_ammo = new_max
	regen_per_second = regen
	current = new_max


func has(amount: float) -> bool:
	return current >= amount


func try_consume(amount: float) -> bool:
	if not has(amount):
		return false
	current -= amount
	changed.emit(current, max_ammo)
	return true


func refill(amount: float) -> void:
	var before := current
	current = minf(current + amount, max_ammo)
	if current != before:
		changed.emit(current, max_ammo)


func regenerate(delta: float) -> void:
	if regen_per_second > 0.0:
		refill(regen_per_second * delta)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	regenerate(delta)
