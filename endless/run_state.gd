class_name RunState
extends RefCounted
## The endless run in progress (ENDLESS mode). It lives in a static, so it
## survives the scene changes between sectors. A sector scene run on its own
## (no run) uses defaults (see SectorBuilder.DEV_SEED).

## The sector scene every sector of a run is built in.
const SECTOR_SCENE := "res://endless/sector.tscn"
## Project setting keys of the best run (saved by SettingsStore).
const BEST_WAVES_SETTING := "gameplay/endless/best_waves"
const BEST_SECTOR_SETTING := "gameplay/endless/best_sector"

## The run being played, or null.
static var current: RunState

## Seed of the whole run; each sector's seed comes from it (sector_seed()).
var run_seed := 0
## Sectors left behind before the current one (0 = the first sector).
var depth := 0
## Waves sent so far in the run (the next wave is waves_sent + 1).
var waves_sent := 0
## Waves wiped out in the run (the score).
var waves_cleared := 0
## Waves wiped out in the current sector.
var sector_waves := 0
## Brood units destroyed in the run.
var kills := 0


## Starts a new run (a random seed when `p_seed` < 0) and loads its first sector.
static func start(tree: SceneTree, p_seed := -1) -> void:
	current = RunState.new()
	current.run_seed = p_seed if p_seed >= 0 else randi() & 0x7fffffff
	tree.paused = false
	tree.change_scene_to_file(SECTOR_SCENE)


## Seed of the current sector: the same run seed and depth give the same sector.
func sector_seed() -> int:
	return hash([run_seed, depth]) & 0x7fffffff


## The current sector's number as shown to the player (1 for the first).
func sector_number() -> int:
	return depth + 1


## Best waves cleared in one run (0 = no run yet).
static func best_waves() -> int:
	return ProjectSettings.get_setting(BEST_WAVES_SETTING, 0)


## Deepest sector reached in that best run.
static func best_sector() -> int:
	return ProjectSettings.get_setting(BEST_SECTOR_SETTING, 0)


## Whether a run of `waves` cleared, reaching `sector`, beats the best
## (`best_w`, `best_s`): more waves, or as many waves and a deeper sector.
static func is_better(waves: int, sector: int, best_w: int, best_s: int) -> bool:
	return waves > best_w or (waves == best_w and sector > best_s)


## Saves this run as the best when it beats it. Returns true if it did.
func record_best() -> bool:
	if not is_better(waves_cleared, sector_number(), best_waves(), best_sector()):
		return false
	ProjectSettings.set_setting(BEST_WAVES_SETTING, waves_cleared)
	ProjectSettings.set_setting(BEST_SECTOR_SETTING, sector_number())
	SettingsStore.save()
	return true
