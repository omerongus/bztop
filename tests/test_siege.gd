@tool
extends McpTestSuite
## ENDLESS mode: wave budgets and composition, the run's seeds and the best score.


func suite_name() -> String:
	return "siege"


func test_budget_grows_with_waves_and_sectors() -> void:
	var profile := load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile
	assert_true(profile != null, "the default profile loads")
	var last := 0
	for wave in range(1, 30):
		var budget := profile.budget(wave, 0, 1)
		assert_gt(budget, last, "wave %d costs more than the one before" % wave)
		last = budget
	assert_gt(profile.budget(5, 1, 1), profile.budget(5, 0, 1), "deeper sectors are harder")
	assert_gt(profile.budget(5, 0, 2), profile.budget(5, 0, 1), "hard is harder")
	assert_gt(profile.budget(5, 0, 1), profile.budget(5, 0, 0), "easy is easier")


func test_units_unlock_by_wave() -> void:
	var profile := load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile
	assert_eq(profile.unlocked(1), PackedStringArray(["skitter"]))
	assert_false(profile.unlocked(3).has("stalker"), "no Stalkers before wave 4")
	assert_true(profile.unlocked(4).has("stalker"), "Stalkers from wave 4")
	assert_false(profile.unlocked(7).has("brute"), "no Brutes before wave 8")
	assert_true(profile.unlocked(8).has("brute"), "Brutes from wave 8")
	assert_true(profile.gorger_wave > profile.unlock_waves[1], "Gorgers come after the Stalkers, one new threat at a time")
	for key in profile.unit_keys:
		assert_true(Brood.SCENES.has(key), "%s is a Brood unit" % key)


func test_compose_spends_the_budget() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var costs := {"skitter": 20, "stalker": 40, "brute": 90}
	for budget: int in [0, 19, 20, 75, 400]:
		var keys := SiegeDirector.compose(budget, costs, rng)
		var spent := 0
		for key in keys:
			spent += costs[key]
		assert_true(spent <= budget, "never over budget (%d)" % budget)
		assert_true(budget - spent < 20, "stops only when nothing fits (%d left of %d)" % [budget - spent, budget])
	assert_eq(SiegeDirector.compose(100, {"free": 0}, rng).size(), 0, "free units are ignored")


func test_sector_seeds() -> void:
	var run := RunState.new()
	run.run_seed = 99
	var first := run.sector_seed()
	assert_eq(run.sector_seed(), first, "same run and depth, same sector")
	run.depth = 1
	assert_ne(run.sector_seed(), first, "the next sector is a new one")
	assert_true(run.sector_seed() >= 0, "seeds are non-negative")
	assert_eq(run.sector_number(), 2)


func test_best_run() -> void:
	assert_true(RunState.is_better(5, 1, 0, 0), "any run beats none")
	assert_true(RunState.is_better(6, 1, 5, 3), "more waves win")
	assert_true(RunState.is_better(5, 3, 5, 2), "same waves, deeper wins")
	assert_false(RunState.is_better(5, 2, 5, 2), "a tie is not a new best")
	assert_false(RunState.is_better(4, 9, 5, 1), "fewer waves lose")


func test_wave_warning_names_the_units() -> void:
	var keys := PackedStringArray(["skitter", "skitter", "stalker", "skitter"])
	var names := {"skitter": "Skitter", "stalker": "Stalker"}
	assert_eq(SiegeDirector.describe(keys, names), "3 Skitters, 1 Stalker")
	assert_eq(SiegeDirector.describe(PackedStringArray(["brute"]), {}), "1 Brute")
	assert_eq(SiegeDirector.describe(PackedStringArray(), names), "nothing")


## Scrap scarcity: what nobody paid for must not turn into much scrap.
func test_free_units_leave_little_scrap() -> void:
	var profile := load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile
	assert_true(profile.brood_salvage < 1.0, "Brood wrecks leave less than their value")
	assert_eq(GameRules.wreck_scrap(50, 1.0 * profile.brood_salvage, 0), roundi(50 * profile.brood_salvage))
	assert_eq(GameRules.wreck_scrap(50, 0.0, 15), 15, "cargo always drops whole")
	var sector := (load(RunState.SECTOR_SCENE) as PackedScene).instantiate()
	assert_eq((sector.get_node("Spawns/PlayerSpawn") as Respawner).wreck_salvage, 0.0,
		"the free respawned tank leaves no scrap")
	assert_eq((sector.get_node("Spawns/BlueHarvester") as Respawner).wreck_salvage, 0.0,
		"the free starting Harvester leaves no scrap (its cargo still drops)")
	sector.free()


func test_special_waves_are_of_one_kind() -> void:
	var profile := load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile
	assert_true(profile.is_special(5) and profile.is_special(10))
	assert_false(profile.is_special(4) or profile.is_special(6))
	var rng := RandomNumberGenerator.new()
	var costs := {"skitter": 20, "stalker": 40}
	var seen := {}
	for i in 40:
		seen[SiegeDirector.special_kind(costs, rng)] = true
	assert_eq(seen.size(), 2, "any unlocked kind can come")
	for key in profile.unit_keys:
		assert_true(SiegeDirector.SPECIAL_NAMES.has(key), "%s has a name" % key)


func test_sector_modifiers() -> void:
	var kinds := SectorModifier.NAMES.size()
	for run_seed in 10:
		assert_eq(SectorModifier.of(run_seed, 0), SectorModifier.Id.NONE, "the first sector is plain")
		var seen := {}
		for depth in range(1, kinds + 1):
			var id := SectorModifier.of(run_seed, depth)
			assert_eq(SectorModifier.of(run_seed, depth), id, "host and guest get the same")
			seen[id] = true
		assert_eq(seen.size(), kinds, "each comes once before one repeats")
	for id: SectorModifier.Id in SectorModifier.NAMES:
		assert_true(SectorModifier.DESCRIPTIONS.has(id))
		var profile := (load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile).duplicate() as SiegeProfile
		SectorModifier.apply_to(profile, id)
		assert_gt(profile.budget(5, 1, 1), 0)
	var rich := (load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile).duplicate() as SiegeProfile
	var before := rich.budget(5, 1, 1)
	SectorModifier.apply_to(rich, SectorModifier.Id.RICH_VEIN)
	assert_gt(rich.budget(5, 1, 1), before, "more scrap, bigger waves")
	assert_eq(SectorModifier.scrap_pieces(12, SectorModifier.Id.RICH_VEIN), 18)
	assert_eq(SectorModifier.scrap_pieces(12, SectorModifier.Id.NIGHT), 12)
