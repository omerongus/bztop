@tool
class_name Squad
extends RefCounted
## A group of units the CommanderAI runs as one task: an attack wave on the
## enemy base or a raid on the enemy's harvesting area.
## Lifecycle: GATHER (move to the objective) → ENGAGE (fight) → RETURN (go home).

enum Kind { WAVE, RAID }
enum Phase { GATHER, ENGAGE, RETURN }

## What the squad was formed for.
var kind: Kind
## Current step of the task.
var phase := Phase.GATHER
## Living members.
var members: Array[Unit] = []
## Member count when the squad was formed (to measure losses).
var size_at_start := 0
## Where the squad gathers (wave staging point / raid area).
var objective := Vector2.ZERO
## Seconds spent in the current phase.
var phase_time := 0.0


func _init(p_kind: Kind, p_members: Array[Unit], p_objective: Vector2) -> void:
	kind = p_kind
	members = p_members.duplicate()
	size_at_start = members.size()
	objective = p_objective


## Drops destroyed members.
func prune() -> void:
	var alive: Array[Unit] = []
	for unit in members:
		if is_instance_valid(unit) and not unit.is_queued_for_deletion() and unit.controller is UnitAIController:  # sniped or stolen units leave
			alive.append(unit)
	members = alive


func remove(unit: Unit) -> void:
	members.erase(unit)


func set_phase(new_phase: Phase) -> void:
	phase = new_phase
	phase_time = 0.0


## Fraction of the original members still alive (0..1).
func strength() -> float:
	return members.size() / float(size_at_start) if size_at_start > 0 else 0.0


func positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for unit in members:
		result.append(unit.global_position)
	return result


func describe() -> String:
	return "%s %d/%d %s" % [Kind.keys()[kind], members.size(), size_at_start, Phase.keys()[phase]]
