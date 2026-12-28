@tool
class_name UnitStats
extends Resource
## Tuning data for a unit type. Edit the .tres files to balance the game.

## Name shown in the HUD.
@export var display_name := "Unit"
## 1-2 letter tag on selection icons.
@export var short_name := "U"

@export_group("Movement")
## Top speed in px/s without boost.
@export var max_speed := 320.0
## Top speed multiplier while boosting (1.6 = 60% faster).
@export var boost_multiplier := 1.6
## How fast velocity changes toward the input direction, in px/s².
## Lower = more slide when changing direction.
@export var acceleration := 900.0
## How quickly the unit glides to a stop with no input (exponential decay per second).
## Lower = longer glide.
@export var glide_drag := 1.2
## How fast the hull turns to face the movement direction, in rad/s (visual only).
@export var hull_turn_speed := 8.0
## How fast the turret turns toward the aim point, in rad/s. Lower = harder to aim.
@export var turret_turn_speed := 6.0

@export_group("Body")
## Body radius in px (used for visuals and explosion size).
@export var radius := 18.0
## Health when fully repaired.
@export var max_health := 100.0
## Heavy plating: weapons deal WeaponData.armor_multiplier times their damage
## (rockets more, see WeaponData.damage_against).
@export var armored := false
## Damage factor of direct hits on the front and on the rear of the hull (1 =
## the same as the sides): below 1 for a thick shield, above 1 for a weak
## point. Explosions (splash) ignore it. See facing_multiplier().
@export var front_damage := 1.0
@export var rear_damage := 1.0
## A person, not a vehicle: a pilot who got out (Crew). The view frames it
## closer.
@export var on_foot := false

## Which side of the hull a shot hits (side_hit()).
enum HullSide { FRONT, FLANK, REAR }
## Half the angle (radians) that counts as the front, and as the rear.
const FACING_ARC := deg_to_rad(55.0)


## Damage factor of a shot flying along `direction` that hits a hull turned to
## `heading` (radians). A zero `direction` (an explosion) has no side: 1.
func facing_multiplier(heading: float, direction: Vector2) -> float:
	match side_hit(heading, direction):
		HullSide.FRONT:
			return front_damage
		HullSide.REAR:
			return rear_damage
	return 1.0


## Side of a hull turned to `heading` (radians) that a shot flying along
## `direction` lands on. A zero `direction` (an explosion) counts as FLANK.
static func side_hit(heading: float, direction: Vector2) -> HullSide:
	if direction == Vector2.ZERO:
		return HullSide.FLANK
	# The angle between where the hull looks and where the shot came from.
	var off := absf(angle_difference(heading, (-direction).angle()))
	if off <= FACING_ARC:
		return HullSide.FRONT
	return HullSide.REAR if off >= PI - FACING_ARC else HullSide.FLANK


@export_group("Ammo")
## Capacity of the shared ammo pool.
@export var max_ammo := 200.0
## Ammo regained per second, everywhere on the map (service bays come later).
@export var ammo_regen := 4.0

@export_group("Vision")
## How far (px) this unit reveals the fog of war for its team (scaled by the
## ground it stands on). AI targeting uses AIProfile perception instead.
@export var vision_radius := 550.0

@export_group("Economy")
## What this unit is worth in scrap: its build cost (kept equal; a test checks
## it). A wreck drops this times the salvage multiplier rule (GameRules), plus
## any carried cargo. At the default x1 scrap is conserved: destroying units is
## how a team gets scrap once the fields run dry.
@export var scrap_value := 20

## What a unit is for, as the HUD files it (SelectionPanel's class buttons
## select a whole class at once). BASE: buildings, no class button.
enum Role { ATTACK, DEFENSE, CONSTRUCTION, BASE }

@export_group("Command")
## ATTACK: combat units. DEFENSE: units that guard a spot (Sentry, Gun
## Tower). CONSTRUCTION: workers (Harvester, Constructor). BASE: buildings.
@export var role := Role.ATTACK

## Hull silhouette, independent of how it is drawn (every view mode reads it).
enum HullShape { WEDGE, BOX, PAD, PERSON }
## What sits on top of the hull.
enum TopPart { TURRET, HOPPER, NONE, ARTILLERY, CRANE, ROCKETS, TWIN, DISH, RIFLE }

@export_group("Look")
@export var hull_shape := HullShape.WEDGE
@export var top_part := TopPart.TURRET
