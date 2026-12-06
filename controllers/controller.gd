class_name Controller
extends Node
## Strategy base: decides what a Unit wants to do this frame.
## Subclasses (player input, AI) only fill the intent fields; the Unit and its
## components turn intent into movement and actions.

## Desired movement direction in world space (length 0..1).
var move_dir := Vector2.ZERO
## World position the turret should point at.
var aim_point := Vector2.ZERO
## True while the primary weapon should fire.
var fire_primary := false
## True while the secondary weapon should fire.
var fire_secondary := false
## True while the unit should boost (higher top speed).
var boost := false


## Called by the Unit when this controller takes over (after the Unit and its
## components are ready). Use it instead of _ready() to reach the unit.
func attach(_unit: Node2D) -> void:
	pass


## Called by the Unit once per physics frame before it acts.
func update_intent(_unit: Node2D, _delta: float) -> void:
	pass


func clear_intent() -> void:
	move_dir = Vector2.ZERO
	fire_primary = false
	fire_secondary = false
	boost = false
