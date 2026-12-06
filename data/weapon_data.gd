@tool
class_name WeaponData
extends Resource
## Tuning data for a weapon. One .tres per weapon type.

## Name shown in the UI.
@export var display_name := "Weapon"
## Damage per projectile hit.
@export var damage := 10.0
## Seconds between shots.
@export var fire_interval := 0.5
## Ammo consumed per shot.
@export var ammo_cost := 1.0
## Random deviation of each shot, ± degrees. 0 = perfectly accurate.
@export var spread_deg := 0.0
## Projectile speed in px/s. Slower shots are easier to dodge.
@export var projectile_speed := 1000.0
## Distance in px a shot flies before it disappears.
@export var projectile_range := 800.0
## Placeholder color of the projectile and its impact.
@export var projectile_color := Color(1, 0.9, 0.5)
## Placeholder thickness of the projectile line, in px.
@export var projectile_width := 3.0
## Size of the impact effect in px (visual only; no splash damage yet).
@export var impact_radius := 14.0

@export_group("Feel")
## Velocity (px/s) pushed back onto the shooter per shot.
@export var recoil := 0.0
## Camera shake strength (px) when the player fires this weapon.
@export var fire_shake := 0.0
