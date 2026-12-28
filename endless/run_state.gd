class_name RunState
extends RefCounted
## The endless run in progress (ENDLESS mode). It lives in a static, so it
## survives the scene changes between sectors. A sector scene run on its own
## (no run) uses defaults (see SectorBuilder.DEV_SEED).

## Emitted when the upgrades picked change (see pick()).
signal upgrades_changed

## The sector scene every sector of a run is built in.
const SECTOR_SCENE := "res://endless/sector.tscn"
## Project setting keys of the best run (saved by SettingsStore).
const BEST_WAVES_SETTING := "gameplay/endless/best_waves"
const BEST_SECTOR_SETTING := "gameplay/endless/best_sector"
## Upgrades on offer at a time (one is picked), and on an offer earned by
## staying past the sector's quota.
const OFFER_SIZE := 3
const BONUS_OFFER_SIZE := 4
## What a wave counts toward the next pick, and what it counts past the quota.
const WAVE_CREDIT := 1
const BONUS_WAVE_CREDIT := 2
## Co-op: seconds a pick waits for the player whose turn it is; then either may.
const PICK_TURN_TIME := 20.0
## Who may pick from the offer now.
enum Picker { ANY, HOST, GUEST }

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
## Paths of the upgrades picked in the run, in order (see RunUpgrade).
var upgrades: Array[String] = []
## Paths of the three upgrades on offer now; empty when no pick is owed.
var offer: Array[String] = []
## Upgrade picks owed to the player and not made yet.
var picks_owed: int:
	get:
		return _owed.size()
## Size of the offer of each pick owed, the next one first.
var _owed: Array[int] = []
## Wave credits earned toward the next pick (see earn_credit()).
var pick_progress := 0
## Who may pick now (co-op players take turns, see take_turns()).
var picker := Picker.ANY
## Co-op: seconds the current offer has waited for its player.
var _offer_age := 0.0


## Starts a new run (a random seed when `p_seed` < 0) and loads its first sector.
static func start(tree: SceneTree, p_seed := -1) -> void:
	begin(p_seed)
	tree.paused = false
	tree.change_scene_to_file(SECTOR_SCENE)


## Makes a new run `current` (a random seed when `p_seed` < 0) and returns it.
## Loads nothing: see start() and NetSession.start_endless().
static func begin(p_seed := -1) -> RunState:
	current = RunState.new()
	current.run_seed = p_seed if p_seed >= 0 else randi() & 0x7fffffff
	return current


## Online co-op guest: mirrors the host's run before its sector loads, so
## SectorBuilder builds the same ground. Keeps `current` when it is the same
## run (its upgrades stay); the carried units belong to the host.
static func follow(p_seed: int, p_depth: int, p_waves_sent: int,
		p_waves_cleared: int) -> void:
	if current == null or current.run_seed != p_seed:
		current = RunState.new()
	current.run_seed = p_seed
	current.depth = p_depth
	current.waves_sent = p_waves_sent
	current.waves_cleared = p_waves_cleared
	current.sector_waves = 0
	current.carried.clear()
	current.carried_scrap = -1


## Online co-op guest: copies the host's run counters, offer and upgrades
## (see NetSync.receive_run). Emits upgrades_changed when the picks differ, so
## the guest's UpgradeApplier fits them to its copies.
func mirror(p_waves_sent: int, p_waves_cleared: int, p_sector_waves: int,
		p_kills: int, p_offer: Array, p_upgrades: Array, p_picker := Picker.ANY) -> void:
	picker = p_picker
	waves_sent = p_waves_sent
	waves_cleared = p_waves_cleared
	sector_waves = p_sector_waves
	kills = p_kills
	offer.assign(p_offer)
	if p_upgrades.size() != upgrades.size():
		upgrades.assign(p_upgrades)
		upgrades_changed.emit()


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


## Counts a wave wiped out toward the next pick, which costs `price` credits
## (SiegeProfile.upgrade_every). Past the sector's `quota` of waves it counts
## double and the pick has one more card: the reward for staying. Returns
## whether a pick is owed now.
func earn_credit(price: int, quota: int) -> bool:
	if price <= 0:
		return false
	var past_quota := sector_waves > quota
	pick_progress += BONUS_WAVE_CREDIT if past_quota else WAVE_CREDIT
	if pick_progress < price:
		return false
	pick_progress -= price
	owe_pick(BONUS_OFFER_SIZE if past_quota else OFFER_SIZE)
	return true


## Owes the player one upgrade pick of `size` cards. The offer is rolled now
## when none is up.
func owe_pick(size := OFFER_SIZE) -> void:
	_owed.append(size)
	if offer.is_empty():
		offer = make_offer(size)
		_offer_age = 0.0


## Co-op (host, every physics frame): the players pick in turns, the host
## first; an offer older than PICK_TURN_TIME is open to both.
func take_turns(delta: float) -> void:
	if offer.is_empty():
		picker = Picker.ANY
		return
	_offer_age += delta
	if _offer_age >= PICK_TURN_TIME:
		picker = Picker.ANY
	else:
		picker = Picker.HOST if upgrades.size() % 2 == 0 else Picker.GUEST


## Whether the player of this machine (`guest`: the online guest) may pick now.
func may_pick(guest: bool) -> bool:
	return picker == Picker.ANY or (picker == Picker.GUEST) == guest


## The `size` distinct upgrades for the next pick: a shuffle of
## RunUpgrade.POOL seeded by the run, the waves cleared and the picks made, so
## the same run state always gives the same offer.
func make_offer(size := OFFER_SIZE) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, waves_cleared, upgrades.size()])
	var pool: Array[String] = []
	pool.assign(RunUpgrade.POOL)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	var result: Array[String] = []
	for i in mini(size, pool.size()):
		result.append(pool[i])
	return result


## Fits the upgrade at `index` of the offer and returns it. Returns null when
## there is no such choice. Rolls the next offer while picks are still owed.
func pick(index: int) -> RunUpgrade:
	if index < 0 or index >= offer.size():
		return null
	var path := offer[index]
	upgrades.append(path)
	_owed.pop_front()
	offer.clear()
	if not _owed.is_empty():
		offer = make_offer(_owed[0])
	_offer_age = 0.0
	upgrades_changed.emit()
	return load(path) as RunUpgrade


## Product of the factors `stat` has over every upgrade picked (1.0 = none).
func factor(stat: RunUpgrade.Stat) -> float:
	var result := 1.0
	for path in upgrades:
		var upgrade := load(path) as RunUpgrade
		result *= upgrade.effects.get(stat, 1.0)
	return result


## factor() of the run being played for `team`: 1.0 outside ENDLESS and for the
## Brood.
static func team_factor(tree: SceneTree, stat: RunUpgrade.Stat, team: Team.Id) -> float:
	if current == null or team == Brood.TEAM or SiegeDirector.of(tree) == null:
		return 1.0
	return current.factor(stat)


## One sector deeper; the sector's waves are counted from zero again. Waves
## keep their global number (RunState.waves_sent).
func advance() -> void:
	depth += 1
	sector_waves = 0


## Moves the run on to the next sector. Call it deferred (never mid-physics):
## the scene is replaced. In an online co-op run the host loads it on both
## games (NetSession.load_sector).
func next_sector(tree: SceneTree) -> void:
	advance()
	var session := NetSession.of(tree)
	if session != null and session.is_host() and session.mode == NetSession.Mode.COOP:
		session.load_sector(self)
	else:
		tree.change_scene_to_file(SECTOR_SCENE)
