@tool
class_name UnitStats
extends Resource
## Tuning data for a unit type. Edit the .tres files to balance the game.

@export_group("Movement")
@export var max_speed := 320.0          ## px/s at normal thrust
@export var boost_multiplier := 1.6     ## max speed multiplier while boosting
@export var acceleration := 900.0       ## px/s² toward the desired velocity
@export var glide_drag := 1.2           ## exponential decay per second with no input (low = slidey)
@export var hull_turn_speed := 8.0      ## rad/s, visual hull orientation
@export var turret_turn_speed := 6.0    ## rad/s

@export_group("Body")
@export var radius := 18.0
@export var max_health := 100.0

@export_group("Ammo")
@export var max_ammo := 200.0
@export var ammo_regen := 4.0           ## per second, everywhere (service bays come later)
