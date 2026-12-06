@tool
class_name WeaponData
extends Resource
## Tuning data for a weapon. One .tres per weapon type.

@export var display_name := "Weapon"
@export var damage := 10.0
@export var fire_interval := 0.5        ## seconds between shots
@export var ammo_cost := 1.0
@export var spread_deg := 0.0           ## random deviation, +/- degrees
@export var projectile_speed := 1000.0  ## px/s
@export var projectile_range := 800.0   ## px before the shot expires
@export var projectile_color := Color(1, 0.9, 0.5)
@export var projectile_width := 3.0
@export var impact_radius := 14.0       ## visual only (no splash damage yet)

@export_group("Feel")
@export var recoil := 0.0               ## px/s pushed back on the shooter
@export var fire_shake := 0.0           ## camera shake when the player fires
