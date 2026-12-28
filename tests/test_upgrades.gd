@tool
extends McpTestSuite
## ENDLESS run upgrades: the pool of upgrades, the deterministic offer, the
## pick that rolls the next offer, the stacking of factors and the profile's
## pick rate.


func suite_name() -> String:
	return "upgrades"


func test_pool_loads() -> void:
	var pool := RunUpgrade.load_pool()
	assert_eq(pool.size(), RunUpgrade.POOL.size(), "every path is a RunUpgrade")
	for upgrade in pool:
		if upgrade == null:
			assert_true(false, "a path did not load as a RunUpgrade")
			continue
		assert_true(upgrade.display_name != "", "every upgrade is named")
		assert_true(not upgrade.effects.is_empty(), "every upgrade has an effect")
		for stat in upgrade.effects:
			assert_true(stat >= RunUpgrade.Stat.HULL and RunUpgrade.STAT_NAMES.has(stat),
				"every effect is a known stat (no scrap stat exists)")
			assert_true(upgrade.effects[stat] > 0.0, "every factor is positive")


func test_offer_is_three_distinct_and_deterministic() -> void:
	var first := RunState.new()
	first.run_seed = 42
	first.waves_cleared = 3
	var second := RunState.new()
	second.run_seed = 42
	second.waves_cleared = 3
	var offer := first.make_offer()
	assert_eq(offer.size(), RunState.OFFER_SIZE, "three upgrades on offer")
	var distinct := {}
	for path in offer:
		distinct[path] = true
	assert_eq(distinct.size(), RunState.OFFER_SIZE, "the three are different")
	assert_eq(offer, second.make_offer(), "same run state, same offer")


func test_pick_records_and_rolls_the_next() -> void:
	var run := RunState.new()
	run.owe_pick()
	run.owe_pick()
	assert_eq(run.picks_owed, 2, "two picks owed")
	assert_eq(run.offer.size(), RunState.OFFER_SIZE, "the first offer is rolled")
	assert_true(run.pick(0) != null, "pick 0 gives its upgrade")
	assert_eq(run.upgrades.size(), 1, "one upgrade picked")
	assert_eq(run.picks_owed, 1, "one pick still owed")
	assert_eq(run.offer.size(), RunState.OFFER_SIZE, "the next offer is rolled")
	assert_true(run.pick(1) != null, "pick 1 gives its upgrade")
	assert_eq(run.picks_owed, 0, "no pick owed")
	assert_true(run.offer.is_empty(), "no offer without a pick owed")
	assert_true(run.pick(0) == null, "nothing to pick without an offer")


func test_factor_stacks() -> void:
	var run := RunState.new()
	run.upgrades = [
		"res://data/endless/upgrades/hardened_plating.tres",
		"res://data/endless/upgrades/stripped_armour.tres",
	]
	assert_true(is_equal_approx(run.factor(RunUpgrade.Stat.HULL), 1.15 * 0.9),
		"hull factors multiply")
	assert_true(is_equal_approx(run.factor(RunUpgrade.Stat.SPEED), 1.15),
		"speed factor from one upgrade")
	assert_eq(run.factor(RunUpgrade.Stat.VISION), 1.0, "no upgrade names sight")


func test_profile_upgrade_every() -> void:
	var profile := load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile
	assert_eq(profile.upgrade_every, 3, "one pick every 3 waves cleared")


func test_trade_off_cards() -> void:
	var trade_offs := []
	for upgrade in RunUpgrade.load_pool():
		if upgrade.is_trade_off():
			trade_offs.append(upgrade.display_name)
	trade_offs.sort()
	assert_eq(trade_offs, ["Dug In", "Hot Barrels", "Stripped Armour"], "only the cards with a cost are trade-offs")


func test_staying_past_the_quota_pays() -> void:
	var run := RunState.new()
	for wave in range(1, 6):  # the quota: a pick every 3 waves
		run.sector_waves = wave
		assert_eq(run.earn_credit(3, 5), wave == 3, "wave %d" % wave)
	assert_eq(run.offer.size(), RunState.OFFER_SIZE)
	run.pick(0)
	run.sector_waves = 6  # past it: counts double (2 + 2 credits)
	assert_true(run.earn_credit(3, 5), "one more wave is enough")
	assert_eq(run.offer.size(), RunState.BONUS_OFFER_SIZE, "with one more card")
	assert_eq(run.pick_progress, 1, "what is left over counts for the next")
	assert_false(RunState.new().earn_credit(0, 5), "0 = no picks")


func test_partners_pick_in_turns() -> void:
	var run := RunState.new()
	assert_true(run.may_pick(false) and run.may_pick(true), "offline anyone picks")
	run.owe_pick()
	run.owe_pick()
	run.take_turns(0.1)
	assert_true(run.may_pick(false), "the host starts")
	assert_false(run.may_pick(true))
	run.pick(0)
	run.take_turns(0.1)
	assert_true(run.may_pick(true), "then the guest")
	assert_false(run.may_pick(false))
	run.take_turns(RunState.PICK_TURN_TIME)
	assert_true(run.may_pick(false) and run.may_pick(true), "nobody waits forever")


func test_totals_line() -> void:
	var run := RunState.new()
	assert_eq(RunUpgrade.totals(run), "")
	run.upgrades = ["res://data/endless/upgrades/hardened_plating.tres", "res://data/endless/upgrades/quick_breech.tres"]
	assert_eq(RunUpgrade.totals(run), "HULL +15%  ·  RELOAD -15%")


func test_upgrades_change_nothing_outside_a_siege() -> void:
	var saved := RunState.current
	RunState.current = RunState.new()
	RunState.current.upgrades = ["res://data/endless/upgrades/minefield.tres"]
	assert_eq(RunState.team_factor(null, RunUpgrade.Stat.MINES, Team.Id.BLUE), 1.0,
		"a run left behind does not leak into a skirmish")
	RunState.current = saved
