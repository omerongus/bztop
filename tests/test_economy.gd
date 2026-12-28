@tool
extends McpTestSuite
## Economy: per-team scrap, spending, deposits and signals.

var economy: Economy


func suite_name() -> String:
	return "economy"


func setup() -> void:
	economy = track(Economy.new()) as Economy
	economy.starting_scrap = 50


func test_teams_start_with_starting_scrap() -> void:
	assert_eq(economy.get_scrap(Team.Id.BLUE), 50)
	assert_eq(economy.get_scrap(Team.Id.RED), 50)


func test_spend_and_afford() -> void:
	assert_true(economy.can_afford(Team.Id.BLUE, 50))
	assert_true(economy.spend(Team.Id.BLUE, 30))
	assert_eq(economy.get_scrap(Team.Id.BLUE), 20)
	assert_false(economy.can_afford(Team.Id.BLUE, 30))
	assert_false(economy.spend(Team.Id.BLUE, 30), "cannot overspend")
	assert_eq(economy.get_scrap(Team.Id.BLUE), 20, "failed spend changes nothing")


func test_teams_are_independent() -> void:
	economy.deposit(Team.Id.RED, 25)
	assert_eq(economy.get_scrap(Team.Id.RED), 75)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 50)


func test_rejects_negative_amounts() -> void:
	assert_false(economy.spend(Team.Id.BLUE, -10))
	economy.deposit(Team.Id.BLUE, -10)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 50)


func test_signal_reports_new_total() -> void:
	var got: Array = []
	economy.scrap_changed.connect(func(team, total): got.append([team, total]))
	economy.deposit(Team.Id.BLUE, 5)
	economy.spend(Team.Id.BLUE, 15)
	assert_eq(got, [[Team.Id.BLUE, 55], [Team.Id.BLUE, 40]])


func test_a_refund_is_not_gathered_scrap() -> void:
	economy.spend(Team.Id.BLUE, 30)
	economy.refund(Team.Id.BLUE, 30)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 50)
	assert_eq(economy.gathered.get(Team.Id.BLUE, 0), 0)
	assert_eq(economy.spent.get(Team.Id.BLUE, 0), 0)
