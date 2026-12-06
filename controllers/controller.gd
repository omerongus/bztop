class_name Controller
extends Node
## Strategy base: decides what a Unit wants to do this frame.
## Subclasses (player input, AI) only fill the intent fields; the Unit and its
## components turn intent into movement and actions.

var move_dir := Vector2.ZERO
var aim_point := Vector2.ZERO
var fire_primary := false
var fire_secondary := false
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
