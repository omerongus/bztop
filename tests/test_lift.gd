@tool
extends McpTestSuite
## ENDLESS move on: the Lift Point's label, the lift rules in the profile, the
## sector counter and which units a lift-off carries.


func suite_name() -> String:
	return "lift"


func test_advance_goes_one_deeper() -> void:
	var run := RunState.new()
	run.sector_waves = 3
	run.advance()
	assert_eq(run.depth, 1, "one sector deeper")
	assert_eq(run.sector_waves, 0, "the new sector starts with no waves cleared")


func test_lift_label() -> void:
	assert_eq(LiftPoint.lift_label(null), "", "no Lift Point, no label")
	var lift := LiftPoint.new()
	assert_eq(LiftPoint.lift_label(lift), "", "a closed Lift Point has no label")
	lift.is_open = true
	assert_eq(LiftPoint.lift_label(lift), "LIFT OPEN", "open, not lifting")
	lift.countdown = 12.3
	assert_eq(LiftPoint.lift_label(lift), "LIFT-OFF 13 s", "countdown rounded up")
	lift.free()


func test_profile_has_lift_rules() -> void:
	var profile := load(SiegeDirector.DEFAULT_PROFILE) as SiegeProfile
	assert_eq(profile.sector_quota, 5, "waves to clear before the Lift Point opens")
	assert_eq(profile.lift_time, 20.0, "lift-off countdown (s)")
	assert_eq(profile.surge_scale, 1.5, "surge wave budget factor")
	assert_eq(profile.coop_scale, 1.5, "co-op wave budget factor (two players)")
	assert_eq(profile.coop_alive_bonus, 10, "co-op extra wave units alive")


func test_follow_mirrors_the_host() -> void:
	var saved := RunState.current
	RunState.follow(77, 2, 9, 7)
	var run := RunState.current
	assert_eq(run.run_seed, 77, "the host's run seed")
	assert_eq(run.depth, 2, "the host's depth")
	assert_eq(run.waves_sent, 9, "the host's waves sent")
	assert_eq(run.waves_cleared, 7, "the host's waves cleared")
	assert_eq(run.sector_waves, 0, "the sector starts with no waves cleared")
	assert_true(run.carried.is_empty(), "the host's carried units stay with it")
	assert_eq(run.carried_scrap, -1, "no carried bank")
	var mirror := RunState.new()
	mirror.run_seed = 77
	mirror.depth = 2
	assert_eq(run.sector_seed(), mirror.sector_seed(), "same ground as the host")
	RunState.current = saved


func test_carries_rule() -> void:
	assert_true(RunState.carries_values(true, true, false, false, 100.0, 220.0),
		"a Blue vehicle in the ring is carried")
	assert_true(RunState.carries_values(true, true, false, false, 220.0, 220.0),
		"a unit on the ring's edge is carried")
	assert_false(RunState.carries_values(false, true, false, false, 100.0, 220.0),
		"another team's unit stays")
	assert_false(RunState.carries_values(true, false, false, false, 100.0, 220.0),
		"a static structure stays behind")
	assert_false(RunState.carries_values(true, true, true, false, 100.0, 220.0),
		"a pilot on foot stays")
	assert_false(RunState.carries_values(true, true, false, true, 100.0, 220.0),
		"the player's own tank is not carried")
	assert_false(RunState.carries_values(true, true, false, false, 221.0, 220.0),
		"a unit outside the ring stays")


func test_mirror_copies_the_run() -> void:
	var saved := RunState.current
	var run := RunState.new()
	RunState.current = run
	var a: String = RunUpgrade.POOL[0]
	var b: String = RunUpgrade.POOL[1]
	var c: String = RunUpgrade.POOL[2]
	var calls := [0]
	run.upgrades_changed.connect(func() -> void: calls[0] += 1)
	run.mirror(10, 8, 2, 33, [a, b, c], [a])
	assert_eq(run.waves_sent, 10, "the host's waves sent")
	assert_eq(run.waves_cleared, 8, "the host's waves cleared")
	assert_eq(run.sector_waves, 2, "the host's sector waves")
	assert_eq(run.kills, 33, "the host's kills")
	assert_eq(run.offer, [a, b, c], "the host's offer")
	assert_eq(run.upgrades, [a], "the host's upgrades")
	assert_eq(calls[0], 1, "the picks changed: one signal")
	run.mirror(10, 8, 2, 33, [a, b, c], [a])
	assert_eq(calls[0], 1, "the same picks: no new signal")
	RunState.current = saved
