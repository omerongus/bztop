class_name SectorModifier
## What makes an endless sector different from the last one. Every sector after
## the first has one, chosen by the run's seed: a run goes through all of them,
## in its own order, before one comes back. SiegeDirector applies it.

enum Id {
	## A sector with no modifier (the first one).
	NONE,
	## Everybody of the player's team sees less.
	NIGHT,
	## Bigger scrap fields, bigger waves.
	RICH_VEIN,
	## Pits send units and spread faster, and Brood wrecks leave more.
	NEST,
	## Waves are announced late, but are a little smaller.
	SILENCE,
}

## Shown in the top bar and in the alert on arrival.
const NAMES := {
	Id.NIGHT: "NIGHT", Id.RICH_VEIN: "RICH VEIN", Id.NEST: "NEST", Id.SILENCE: "SILENCE",
}
const DESCRIPTIONS := {
	Id.NIGHT: "you see 35% less far.",
	Id.RICH_VEIN: "50% more scrap in the fields, 25% bigger waves.",
	Id.NEST: "the pits breed and spread faster, but Brood wrecks leave more scrap.",
	Id.SILENCE: "waves are announced late, and 15% smaller.",
}

const NIGHT_SIGHT := 0.65
## Tint of the ground at night (the HUD keeps its colours).
const NIGHT_TINT := Color(0.62, 0.68, 0.86)
const RICH_SCRAP := 1.5
const RICH_WAVES := 1.25
const NEST_INTERVAL := 0.65
const NEST_SALVAGE := 0.6
const SILENCE_WARNING := 8.0
const SILENCE_WAVES := 0.85


## The modifier of the sector at `depth` (0 = the first) of the run `run_seed`.
static func of(run_seed: int, depth: int) -> Id:
	if depth <= 0:
		return Id.NONE
	var order: Array = NAMES.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "modifiers"])
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Id = order[i]
		order[i] = order[j]
		order[j] = swap
	return order[(depth - 1) % order.size()]


## The modifier of the sector being played (NONE outside a run).
static func current() -> Id:
	var run := RunState.current
	return of(run.run_seed, run.depth) if run else Id.NONE


## Changes `profile` (a copy only this sector uses) for the modifier `id`.
static func apply_to(profile: SiegeProfile, id: Id) -> void:
	match id:
		Id.RICH_VEIN:
			profile.wave_scale *= RICH_WAVES
		Id.NEST:
			profile.pit_interval *= NEST_INTERVAL
			profile.expansion_interval *= NEST_INTERVAL
			profile.brood_salvage = maxf(profile.brood_salvage, NEST_SALVAGE)
		Id.SILENCE:
			profile.warning_time = minf(profile.warning_time, SILENCE_WARNING)
			profile.wave_scale *= SILENCE_WAVES


## Pieces of a scrap field that normally holds `pieces`.
static func scrap_pieces(pieces: int, id: Id) -> int:
	return roundi(pieces * RICH_SCRAP) if id == Id.RICH_VEIN else pieces
