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
## Size of the impact effect in px (visual; lobbed shells use splash_radius).
@export var impact_radius := 14.0
## Splash radius, px (damage falls to half at the edge). A lobbed shell damages
## all within it where it lands; a direct shot, all around the target it hits.
## 0 = none.
@export var splash_radius := 0.0

## Sniper: a shot through a crewed vehicle's hatch (Cockpit) kills its crew,
## whatever its health, leaving it empty.
@export var snipes := false
## Damage multiplier against armored targets (UnitStats.armored): above 1
## for anti-armor weapons (rockets), below 1 for small arms.
@export var armor_multiplier := 1.0

@export_group("Lobbed")
## Lobbed shells fly over everything and land where the shooter aimed
## (between min_range and the range), then damage all within splash_radius.
@export var lobbed := false
## Closest a lobbed shell can land, px.
@export var min_range := 0.0
## Peak height of the arc as a fraction of the flight distance (presentation
## and feel only: views use Projectile.altitude()).
@export var arc_height := 0.3

@export_group("Feel")
## Velocity (px/s) pushed back onto the shooter per shot.
@export var recoil := 0.0
## Camera shake strength (px) when the player fires this weapon.
@export var fire_shake := 0.0
## Sound played when it fires (a name in audio/sound_library.tres; &"" = silent).
@export var fire_sound := &""
## Seconds the weapon visibly winds up before the shot leaves (a tell the target can read,
## e.g. a Brood bite); 0 fires at once. The unit flashes during the wind-up.
@export var windup := 0.0


## Damage this weapon deals to `target`: armored units take armor_multiplier
## times more, and a direct hit flying along `direction` counts the side of
## the hull it lands on (UnitStats.facing_multiplier; zero = an explosion).
func damage_against(target: Node, direction := Vector2.ZERO) -> float:
	var unit := target as Unit
	if unit == null or unit.stats == null:
		return damage
	var result := damage * (armor_multiplier if unit.stats.armored else 1.0)
	var heading := unit.hull.global_rotation if unit.hull else 0.0
	return result * unit.stats.facing_multiplier(heading, direction)
