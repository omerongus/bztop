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
	assert_true(profile.unlocked(3).has("stalker"), "Stalkers from wave 3")
	assert_false(profile.unlocked(6).has("brute"), "no Brutes before wave 7")
	assert_true(profile.unlocked(7).has("brute"), "Brutes from wave 7")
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
