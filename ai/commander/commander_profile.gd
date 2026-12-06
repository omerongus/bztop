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
## Most orders the commander keeps in its Foundry's queue at once.
@export var max_queue := 2

@export_group("Attack")
## No attack waves before this many seconds into the match (time to build up).
@export var first_wave_delay := 90.0
## Combat units needed for the first wave.
@export var first_wave_size := 3
## Each later wave needs this many more units than the previous one.
@export var wave_growth := 1
## Wave size never exceeds this.
@export var max_wave_size := 8
## Waves gather this far in front of the enemy Foundry, then fight their way in.
@export var assault_standoff := 320.0

@export_group("Defense")
## Enemy units closer than this to the Foundry trigger a defense.
@export var defense_radius := 700.0
## Sentries are posted this far from the Foundry, toward the map centre.
@export var sentry_distance := 300.0

@export_group("Timing")
## Seconds between commander decisions.
@export var think_interval := 1.0
