@tool
class_name BuildableData
extends Resource
## Something a Foundry can produce. One .tres per buildable; the Foundry's
## `buildables` list decides what it offers and in which order (hotkeys 1..N).

## Name shown in the build menu.
@export var display_name := "Unit"
## Scene to spawn when finished; its root must be a Unit.
@export var scene: PackedScene
## Scrap paid when the order is queued (refunded if cancelled).
@export var cost := 50
## Seconds of production once the order reaches the front of the queue.
@export var build_time := 10.0
## Behaviour profile for the AI that drives the unit. Empty = the Foundry's default.
@export var ai_profile: AIProfile
## Structures only (built in the field by a Constructor): radius (px) of
## clear, firm ground the structure needs.
@export var footprint_radius := 0.0
