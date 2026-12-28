@tool
class_name RunUpgrade
extends Resource
## A pick offered between waves in ENDLESS mode (see RunState.make_offer).
## Upgrades last the whole run, across sectors, and apply to every Blue unit
## and building, present and future (UpgradeApplier). None gives scrap income:
## every one is a combat, speed, sight, build or respawn trade-off.

## What an upgrade changes. Each effect is a factor on one of these.
enum Stat {
	## Max health factor (> 1 = tougher).
	HULL,
	## Weapon fire interval factor (< 1 = fires sooner).
	RELOAD,
	## Top speed factor (> 1 = faster).
	SPEED,
	## Sight radius factor (> 1 = sees farther).
	VISION,
	## Production speed factor of Foundries and Factories (> 1 = builds faster).
	BUILD,
	## Respawn delay factor of the player's tank (< 1 = respawns sooner).
	RESPAWN,
	## Fire interval factor of static defences only (UnitStats.Role.DEFENSE),
	## on top of RELOAD (< 1 = fires sooner).
	DEFENCE_RELOAD,
	## Damage factor of direct hits on an enemy's rear (> 1 = more).
	REAR_HITS,
	## Damage factor against armoured enemies (> 1 = more).
	PIERCE,
	## Mines the team may lay, and how many it gets for the price of one (> 1 = more).
	MINES,
}

## Short name of each stat in the HUD's totals (see totals()).
const STAT_NAMES := {
	Stat.HULL: "HULL", Stat.RELOAD: "RELOAD", Stat.SPEED: "SPEED",
	Stat.VISION: "SIGHT", Stat.BUILD: "BUILD", Stat.RESPAWN: "RESPAWN",
	Stat.DEFENCE_RELOAD: "DEFENCE RELOAD", Stat.REAR_HITS: "REAR HITS",
	Stat.PIERCE: "VS ARMOUR", Stat.MINES: "MINES",
}

## Player-facing name of the upgrade.
@export var display_name := ""
## What it does, shown on its card.
@export_multiline var description := ""
## Stat -> factor, e.g. {Stat.SPEED: 1.15, Stat.HULL: 0.9}. Stats it does not
## name are left as they are (factor 1.0).
@export var effects: Dictionary = {}

## Whether a factor of `stat` above 1 helps the player (HULL, SPEED, VISION,
## BUILD...) rather than hurts (RELOAD, RESPAWN: those are delays).
static func higher_is_better(stat: Stat) -> bool:
	return stat not in [Stat.RELOAD, Stat.RESPAWN, Stat.DEFENCE_RELOAD]


## What the upgrades of `run` add up to: "HULL +15%  ·  RELOAD -15%", in the
## order of Stat, without the stats left as they were ("" = none).
static func totals(run: RunState) -> String:
	var parts := PackedStringArray()
	for stat: Stat in STAT_NAMES:
		var percent := roundi((run.factor(stat) - 1.0) * 100.0)
		if percent != 0:
			parts.append("%s %+d%%" % [STAT_NAMES[stat], percent])
	return "  ·  ".join(parts)


## Whether this upgrade also makes something worse (a trade-off card).
func is_trade_off() -> bool:
	for stat in effects:
		var factor: float = effects[stat]
		if (factor < 1.0) == higher_is_better(stat) and factor != 1.0:
			return true
	return false


## Resource paths of every upgrade (listed here, not read from the folder, so
## it works in exported builds).
const POOL: Array[String] = [
	"res://data/endless/upgrades/hardened_plating.tres",
	"res://data/endless/upgrades/quick_breech.tres",
	"res://data/endless/upgrades/overdrive.tres",
	"res://data/endless/upgrades/long_glass.tres",
	"res://data/endless/upgrades/field_engineers.tres",
	"res://data/endless/upgrades/fast_drop.tres",
	"res://data/endless/upgrades/stripped_armour.tres",
	"res://data/endless/upgrades/hot_barrels.tres",
	"res://data/endless/upgrades/dug_in.tres",
	"res://data/endless/upgrades/back_stab.tres",
	"res://data/endless/upgrades/shaped_charges.tres",
	"res://data/endless/upgrades/minefield.tres",
]


## Loads every upgrade of POOL.
static func load_pool() -> Array[RunUpgrade]:
	var pool: Array[RunUpgrade] = []
	for path in POOL:
		pool.append(load(path) as RunUpgrade)
	return pool
