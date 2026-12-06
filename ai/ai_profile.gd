@tool
class_name AIProfile
extends Resource
## Behaviour tuning for AI-driven units (one .tres per difficulty/personality).

@export_group("Senses")
@export var sight_range := 750.0
@export var lose_target_range := 1100.0     ## keep chasing a known target until this far
@export var reaction_time := 0.35           ## seconds between target re-evaluations

@export_group("Combat")
@export var attack_range := 560.0           ## start attacking inside this (with line of sight)
@export var preferred_distance := 340.0
@export var min_distance := 190.0
@export var secondary_range := 420.0        ## also use the secondary weapon inside this
@export var aim_error_deg := 4.0            ## random aim offset, re-rolled each reaction tick
@export var fire_angle_tolerance_deg := 8.0 ## fire only when the turret is this close to aim
@export var lead_targets := true

@export_group("Movement")
@export var strafe_interval_min := 0.8
@export var strafe_interval_max := 2.2
@export var separation_radius := 90.0       ## keep this far from allies

@export_group("Retreat")
@export var retreat_health_ratio := 0.3     ## 0 disables retreating
@export var retreat_duration := 4.0
