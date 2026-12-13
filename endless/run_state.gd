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
## Units brought from the last sector: {scene: String (scene_file_path),
## health: float (ratio)}. SectorBuilder places them on arrival.
var carried: Array[Dictionary] = []
## Bank brought from the last sector; -1 = none (the sector's starting scrap
## applies).
var carried_scrap := -1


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


## Whether a lift-off at `at` carries `unit` (within `radius` px): a live Blue
## mobile vehicle, not on foot, and not a pilot's body (the player's or a
## remote pilot's). Static structures (max_speed 0) stay behind.
static func carries(unit: Unit, team: Team.Id, at: Vector2, radius: float) -> bool:
	if not is_instance_valid(unit) or unit.health.is_dead:
		return false
	var player := unit.is_in_group(Unit.PLAYER_GROUP) or unit.controller is NetPlayerController
	return carries_values(unit.team == team, unit.stats.max_speed > 0.0,
		unit.stats.on_foot, player, unit.global_position.distance_to(at), radius)


## The rule of carries() on plain values: on the team, mobile, not on foot,
## not a pilot's body, and `distance` px (at most `radius`) from the Lift Point.
static func carries_values(team_ok: bool, mobile: bool, on_foot: bool,
		player: bool, distance: float, radius: float) -> bool:
	return team_ok and mobile and not on_foot and not player and distance <= radius


## Takes the units of `team` inside the ring (`radius` px round `at`) to the
## next sector: `carried` lists them with their health ratio, and
## `carried_scrap` becomes their cargo plus the team's bank.
func pack_up(tree: SceneTree, team: Team.Id, at: Vector2, radius: float) -> void:
	carried.clear()
	var economy := Economy.of(tree)
	var total := economy.get_scrap(team) if economy else 0
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if not carries(unit, team, at, radius) or unit.scene_file_path.is_empty():
			continue
		carried.append({"scene": unit.scene_file_path, "health": unit.health.ratio()})
		if unit.cargo != null:
			total += unit.cargo.amount
	carried_scrap = total


## One sector deeper; the sector's waves are counted from zero again. Waves
## keep their global number (RunState.waves_sent).
func advance() -> void:
	depth += 1
	sector_waves = 0


## Moves the run on to the next sector. Call it deferred (never mid-physics):
## the scene is replaced.
func next_sector(tree: SceneTree) -> void:
	advance()
	tree.change_scene_to_file(SECTOR_SCENE)
