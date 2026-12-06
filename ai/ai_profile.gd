@tool
class_name AIProfile
extends Resource
## Behaviour tuning for AI-driven units (one .tres per difficulty/personality).
## All distances are in pixels, times in seconds, angles in degrees.

@export_group("Perception")
## How far the unit can see, measured from the unit's centre.
@export var sight_range := 750.0
## Width of the view cone, centred on the turret's facing. 360 = sees all around.
@export_range(10.0, 360.0) var view_angle_deg := 120.0
## Enemies closer than this are noticed in any direction (as if heard).
## Line of sight is still required. 0 disables it.
@export var awareness_radius := 180.0
## After losing sight of its target, the unit searches the last known position
## for this long before forgetting the target.
@export var memory_duration := 5.0
## Seconds between perception updates. Higher = slower to react.
@export var reaction_time := 0.35
## Turret sweep speed (radians/s) while idle, so the view cone scans around. 0 = no sweep.
@export var idle_scan_speed := 1.2

@export_group("Combat")
## Switch from chasing to attacking when the target is visible and this close.
@export var attack_range := 560.0
## Distance the unit tries to keep while strafing around its target.
@export var preferred_distance := 340.0
## Back off hard if the target gets closer than this.
@export var min_distance := 190.0
## Also fire the secondary weapon when the target is within this distance.
@export var secondary_range := 420.0
## Random aim offset (± degrees), re-rolled every perception update. 0 = perfect aim.
@export var aim_error_deg := 4.0
## Fire only when the turret points within this many degrees of the aim point.
@export var fire_angle_tolerance_deg := 8.0
## Aim where a moving target will be when the shot arrives (see AimMath).
@export var lead_targets := true

@export_group("Movement")
## Shortest time before the unit flips its strafing direction.
@export var strafe_interval_min := 0.8
## Longest time before the unit flips its strafing direction.
@export var strafe_interval_max := 2.2
## Steer away from allies closer than this, so groups don't clump together.
@export var separation_radius := 90.0

@export_group("Retreat")
## Retreat when health falls below this fraction of max health (once per life). 0 = never.
@export var retreat_health_ratio := 0.3
## How long a retreat lasts before the unit fights again.
@export var retreat_duration := 4.0
