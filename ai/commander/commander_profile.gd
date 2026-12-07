@tool
class_name CommanderProfile
extends Resource
## Tuning for a CommanderAI (one .tres per difficulty/personality).
## Times in seconds, distances in px.

@export_group("Build")
## Harvester to build (must be in the Foundry's `buildables`, like the items below).
@export var harvester_item: BuildableData
## Basic combat unit.
@export var light_item: BuildableData
## Heavy combat unit, built every `heavy_every` combat units.
@export var heavy_item: BuildableData
## Defensive unit posted around the Foundry.
@export var sentry_item: BuildableData
## Harvesters to keep alive while there is scrap on the map (queued ones count).
@export var desired_harvesters := 2
## Sentries to keep guarding the Foundry (queued ones count).
@export var desired_sentries := 2
## Every Nth combat unit built is a Heavy Tank (0 = never).
@export var heavy_every := 3
## Long-range support unit, built every `artillery_every` combat units.
@export var artillery_item: BuildableData
## Every Nth combat unit built is Artillery, unless it's a Heavy's turn (0 = never).
@export var artillery_every := 5
## Most orders the commander keeps in each building's queue at once.
@export var max_queue := 2

@export_group("Tech")
## Second production building (the Foundry builds it; it makes every
## combat tank: Light, Heavy, Artillery and the tech units).
@export var factory_item: BuildableData
## Build the Factory once this many combat units have been built (0 = right
## after the harvesters and sentries: the Foundry builds no tanks).
@export var factory_after_combat := 0
## Fast spotter the Foundry builds before the Factory is up.
@export var scout_item: BuildableData
## Scouts to keep (queued ones count).
@export var desired_scouts := 1
## The Factory deploys this far (px) from the Foundry, beside the rally line.
@export var factory_distance := 260.0
## Structure unlocking the tech units (BuildableData.requires).
@export var tech_item: BuildableData
## The Constructor builds the Tech Center once this many waves have been sent.
@export var tech_after_wave := 1
## Anti-armor unit, built every `rocket_every` combat units once unlocked.
@export var rocket_item: BuildableData
@export var rocket_every := 4
## Heaviest unit, built every `assault_every` combat units once unlocked
## (its turn beats every other).
@export var assault_item: BuildableData
@export var assault_every := 7

@export_group("Construction")
## Field builder (needs a Builder offering tower_item and silo_item).
@export var constructor_item: BuildableData
## Constructors to keep (queued ones count).
@export var desired_constructors := 1
## Build the constructor once this many combat units have been built.
@export var constructor_after_combat := 4
## Defensive structure built by the constructor.
@export var tower_item: BuildableData
## Gun towers to keep, posted in front of the Foundry.
@export var desired_towers := 2
## Towers only once this many attack waves have been sent (army first).
@export var towers_after_wave := 1
## Distance (px) from the Foundry of the tower posts, toward the map centre.
@export var tower_distance := 420.0
## Drop-off built near a distant scrap field on our side.
@export var silo_item: BuildableData
## A field this far (px) from the Foundry or more is worth a silo.
@export var silo_min_distance := 700.0
## Forward repair point the constructor builds toward the map centre.
@export var depot_item: BuildableData
## Repair depots to keep.
@export var desired_depots := 1
## Depots only once this many attack waves have been sent.
@export var depot_after_wave := 2
## Distance (px) from the Foundry of the depot, toward the map centre.
@export var depot_distance := 900.0

@export_group("Attack")
## How waves advance on the enemy base: SWEEP clears what it meets on the
## way; RUSH races there (see MoveMode).
@export var wave_move_mode := MoveMode.Id.SWEEP
## How raids reach their hunting ground (RUSH: get in fast, around slow terrain).
@export var raid_move_mode := MoveMode.Id.RUSH
## No attack waves before this many seconds into the match (time to build up).
@export var first_wave_delay := 75.0
## Combat units needed for the first wave.
@export var first_wave_size := 3
## Each later wave needs this many more units than the previous one.
@export var wave_growth := 1
## Wave size never exceeds this.
@export var max_wave_size := 8
## When the map holds this many scrap pieces or fewer, scrap must come from
## wrecks: waves go out with only `starved_wave_size` units to start a fight.
@export var starved_scrap_pieces := 10
## Wave size while the map is starved of scrap.
@export var starved_wave_size := 2
## Waves gather this far in front of the enemy Foundry, then fight their way in.
@export var assault_standoff := 320.0
## Seconds a squad may spend gathering (or returning) before it acts anyway.
@export var gather_timeout := 35.0
## A wave retreats home when fewer than this fraction of its units are left.
@export var wave_retreat_strength := 0.34
## Squad members attack enemy units within this distance (px) before
## anything else; waves hit the Foundry when no enemy unit is that close.
@export var engage_radius := 550.0
## Combat units always kept at home (not sent on waves or raids).
@export var home_guard := 1

@export_group("Raids")
## First raid after this many seconds.
@export var raid_start := 55.0
## Seconds between raids.
@export var raid_interval := 50.0
## Units per raid.
@export var raid_size := 2
## Seconds a raid stays in the target area before heading home.
@export var raid_duration := 25.0
## A raid heads home when fewer than this fraction of its units are left.
@export var raid_retreat_strength := 0.5
## Raids target scrap at least this far (px) from the enemy Foundry (its
## defences), the closest such scrap being where enemy harvesters work.
@export var raid_min_base_distance := 450.0
## Raiders hunt enemy harvesters within this distance (px) of the raid area.
@export var raid_hunt_radius := 800.0

@export_group("Defense")
## Enemy units closer than this to the Foundry trigger a defense.
@export var defense_radius := 700.0
## Sentries are posted this far from the Foundry, toward the map centre.
@export var sentry_distance := 300.0
## Enemies closer than this to one of our harvesters trigger a response.
@export var harvester_defense_radius := 450.0
## Units sent to protect a harvester.
@export var harvester_responders := 2

@export_group("Upkeep")
## Combat units below this health ratio go back to the Foundry for repairs.
@export var repair_ratio := 0.4
## Repaired units are available again above this health ratio.
@export var repaired_ratio := 0.9
## Idle units farther than this (px) from the rally point walk back to it.
@export var regroup_distance := 500.0

@export_group("Timing")
## Seconds between commander decisions.
@export var think_interval := 1.0
