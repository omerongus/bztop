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
}

## Player-facing name of the upgrade.
@export var display_name := ""
## What it does, shown on its card.
@export_multiline var description := ""
## Stat -> factor, e.g. {Stat.SPEED: 1.15, Stat.HULL: 0.9}. Stats it does not
## name are left as they are (factor 1.0).
@export var effects: Dictionary = {}

## Whether a factor of `stat` above 1 helps the player (HULL, SPEED, VISION,
## BUILD) rather than hurts (RELOAD, RESPAWN: those are delays).
static func higher_is_better(stat: Stat) -> bool:
	return stat != Stat.RELOAD and stat != Stat.RESPAWN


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
]


## Loads every upgrade of POOL.
static func load_pool() -> Array[RunUpgrade]:
	var pool: Array[RunUpgrade] = []
	for path in POOL:
		pool.append(load(path) as RunUpgrade)
	return pool
