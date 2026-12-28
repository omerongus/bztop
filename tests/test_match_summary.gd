@tool
extends McpTestSuite
## The end screen's table and the economy's gathered/spent bookkeeping.


func suite_name() -> String:
	return "match_summary"


func test_rows_compare_player_and_enemy() -> void:
	var rows := MatchSummary.rows({Team.Id.BLUE: 5, Team.Id.RED: 9}, {Team.Id.BLUE: 2}, {}, {Team.Id.RED: 300},
		Team.Id.BLUE, Team.Id.RED)
	assert_eq(rows.size(), 4)
	assert_eq(rows[0], ["Units built", 5, 9])
	assert_eq(rows[1], ["Units lost", 2, 0])
	assert_eq(rows[2], ["Scrap gathered", 0, 0])
	assert_eq(rows[3], ["Scrap spent", 0, 300])


func test_clock() -> void:
	assert_eq(MatchSummary.clock(725.4), "12:05")


func test_economy_counts_gathered_and_spent() -> void:
	var economy := Economy.new()
	economy.starting_scrap = 50
	economy.deposit(Team.Id.BLUE, 30)
	assert_true(economy.spend(Team.Id.BLUE, 60))
	assert_false(economy.spend(Team.Id.BLUE, 100), "can't afford: not counted")
	assert_eq(economy.gathered.get(Team.Id.BLUE, 0), 30)
	assert_eq(economy.spent.get(Team.Id.BLUE, 0), 60)
	economy.free()


func test_unit_rows_list_the_most_numerous_first() -> void:
	var rows := MatchSummary.unit_rows({Team.Id.BLUE: {"Scout": 1, "Light Tank": 4}},
		{Team.Id.BLUE: {"Light Tank": 2}, Team.Id.RED: {"Harvester": 1}}, Team.Id.BLUE, Team.Id.RED)
	assert_eq(rows, [["Light Tank", 4, 2, 0, 0], ["Harvester", 0, 0, 0, 1], ["Scout", 1, 0, 0, 0]])


func test_the_graph_scale_covers_the_highest_value() -> void:
	for value in [0, 49, 51, 430, 501, 2999, 12000]:
		assert_true(HistoryChart.scale_top(value) >= value, str(value))
	assert_eq(HistoryChart.scale_top(430), 500)
