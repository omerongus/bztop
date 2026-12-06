@tool
class_name TerrainType
extends Resource
## A kind of ground (rubble, swamp, high ground, lake, mountains...) with its
## effect on units inside it. Painted onto maps with TerrainZone polygons.
## Tune in data/terrain/*.tres.

## What a zone of this terrain blocks.
enum Passability {
	## Units drive through it (possibly slowed).
	OPEN,
	## Units can't enter, but shots and sight pass over it (e.g. water).
	BLOCKS_MOVEMENT,
	## Solid: blocks movement, shots and sight (e.g. mountains).
	BLOCKS_ALL,
}
## Placeholder fill pattern drawn over the zone.
enum Pattern { NONE, DOTS, DASHES, CONTOURS, PEAKS, WAVES }

## Name shown in the HUD.
@export var display_name := "Terrain"
## Fill color of the zone (alpha = opacity).
@export var color := Color(0.3, 0.3, 0.3, 0.5)
## Placeholder pattern drawn over the fill.
@export var pattern := Pattern.NONE
## What the terrain blocks.
@export var passability := Passability.OPEN
## When zones overlap, the higher priority wins.
@export var priority := 0

@export_group("Effects on units inside")
## Top speed multiplier (0.5 = half speed).
@export_range(0.1, 2.0, 0.05) var speed_multiplier := 1.0
## Degrees added to (or, if negative, removed from) the spread of every shot
## fired from here. A steady platform aims better.
@export var spread_penalty_deg := 0.0
## Range multiplier for shots fired from here (high ground shoots farther).
@export_range(0.5, 2.0, 0.05) var range_multiplier := 1.0
## AI sight range multiplier for units standing here.
@export_range(0.5, 2.0, 0.05) var sight_multiplier := 1.0


## True when units can't drive into it.
func blocks_movement() -> bool:
	return passability != Passability.OPEN


## Short effect summary for the HUD, e.g. "speed 50% · spread +7°".
func describe() -> String:
	var parts: Array[String] = []
	if speed_multiplier != 1.0:
		parts.append("speed %d%%" % roundi(speed_multiplier * 100.0))
	if spread_penalty_deg != 0.0:
		parts.append("spread %+d°" % roundi(spread_penalty_deg))
	if range_multiplier != 1.0:
		parts.append("range %+d%%" % roundi((range_multiplier - 1.0) * 100.0))
	if sight_multiplier != 1.0:
		parts.append("sight %+d%%" % roundi((sight_multiplier - 1.0) * 100.0))
	return " · ".join(parts)
