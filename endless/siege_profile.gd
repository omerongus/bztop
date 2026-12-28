@tool
class_name SiegeProfile
extends Resource
## Tuning of the endless siege (SiegeDirector): when Brood waves come, how
## big they grow, what they hold, and how the Spawning Pits behave. Waves are
## priced in scrap value (UnitStats.scrap_value); their wrecks leave only
## brood_salvage of it, so fighting pays a little and scrap stays scarce.

## Seconds before wave 1 (time to deploy the Foundry and get a Harvester out).
@export var first_delay := 75.0
## Seconds between waves.
@export var interval := 55.0
## Seconds before a wave when its Maw is announced (alert and minimap ping).
@export var warning_time := 20.0
## Scrap value of wave 1.
@export var base_budget := 60
## Scrap value added per wave.
@export var budget_per_wave := 30
## Scrap value added per sector already crossed.
@export var budget_per_sector := 60
## Budget factor per difficulty level (index GameRules.difficulty(): easy, normal, hard).
@export var difficulty_scale := PackedFloat32Array([0.7, 1.0, 1.35])
## Budget factor of every wave (sector modifiers change it).
@export var wave_scale := 1.0
## Every this many waves comes a special one, all of one kind (0 = never)...
@export var special_every := 5
## ...with its budget times this.
@export var special_scale := 1.2
## Brood unit keys (Brood.SCENES) waves can hold...
@export var unit_keys := PackedStringArray(["skitter", "stalker", "brute"])
## ...and the wave each one first appears in (same order).
@export var unlock_waves := PackedInt32Array([1, 4, 8])
## Most wave units alive at once; a wave's units beyond it are not sent.
@export var max_alive := 30
## From this wave on, a wave comes from two Maws at once (SPLIT_SHARE of it
## from the first, the rest from the second).
@export var split_wave := 6
## Share of their value the Brood's wrecks leave. They cost nothing, so whole
## wrecks would be free income; Gorger cargo (eaten scrap) still drops whole.
@export_range(0.0, 1.0, 0.05) var brood_salvage := 0.4
## From this wave on, the pits keep Gorgers out eating scrap.
@export var gorger_wave := 5
## Most Gorgers alive at once.
@export var gorgers_max := 2
## Spawning Pits: seconds between their own small waves, units per wave, most
## alive, and seconds before their first wave.
@export var pit_interval := 70.0
@export var pit_wave_size := 2
@export var pit_cap := 4
@export var pit_first_delay := 120.0
## Seconds between new pits growing at the Expand markers (BroodExpansion).
@export var expansion_interval := 150.0
## Waves cleared in a sector before its Lift Point opens (it stays open).
@export var sector_quota := 5
## Seconds of lift-off countdown once a packed Foundry is in the Lift Point ring.
@export var lift_time := 20.0
## Budget factor of the surge wave a lift-off brings (times the wave's budget).
@export var surge_scale := 1.5
## Online co-op (two players, one shared base): wave budget factor, and extra
## wave units alive at once. Scrap is not scaled: the bank stays scarce.
@export var coop_scale := 1.5
@export var coop_alive_bonus := 10
## Waves cleared in a run per upgrade pick owed. Waves past the sector's quota
## count double (RunState.earn_credit).
@export var upgrade_every := 3


## Scrap value of wave `wave` (1 = first) at run depth `depth` and difficulty
## level `difficulty`.
func budget(wave: int, depth: int, difficulty: int) -> int:
	var scale := 1.0
	if not difficulty_scale.is_empty():
		scale = difficulty_scale[clampi(difficulty, 0, difficulty_scale.size() - 1)]
	return roundi((base_budget + budget_per_wave * (wave - 1) + budget_per_sector * depth) * scale * wave_scale)


## Unit keys a wave numbered `wave` may hold.
func unlocked(wave: int) -> PackedStringArray:
	var result := PackedStringArray()
	for i in unit_keys.size():
		if i < unlock_waves.size() and wave >= unlock_waves[i]:
			result.append(unit_keys[i])
	return result


## Whether wave `wave` is a special one.
func is_special(wave: int) -> bool:
	return special_every > 0 and wave % special_every == 0
