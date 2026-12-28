@tool
class_name MatchSummary
## The end screen's comparison table, from the match's bookkeeping
## (MatchController built/losses, Economy gathered/spent).


## Rows [label, player value, enemy value] from per-team dictionaries
## (Team.Id -> int).
static func rows(built: Dictionary, lost: Dictionary, gathered: Dictionary, spent: Dictionary,
		player: Team.Id, enemy: Team.Id) -> Array[Array]:
	var result: Array[Array] = []
	for row: Array in [["Units built", built], ["Units lost", lost], ["Scrap gathered", gathered], ["Scrap spent", spent]]:
		var values: Dictionary = row[1]
		result.append([row[0], int(values.get(player, 0)), int(values.get(enemy, 0))])
	return result


## Rows [unit, built, lost, enemy built, enemy lost] per kind of unit, the most
## numerous first, from by-name counts (Team.Id -> {name: count}).
static func unit_rows(built: Dictionary, lost: Dictionary, player: Team.Id, enemy: Team.Id) -> Array[Array]:
	var names := {}
	for counts: Dictionary in [built, lost]:
		for team in [player, enemy]:
			for unit_name in counts.get(team, {}):
				names[unit_name] = names.get(unit_name, 0) + int(counts[team][unit_name])
	var sorted := names.keys()
	sorted.sort_custom(func(a, b): return names[a] > names[b] or (names[a] == names[b] and a < b))
	var result: Array[Array] = []
	for unit_name in sorted:
		var row := [unit_name]
		for team in [player, enemy]:
			for counts: Dictionary in [built, lost]:
				row.append(int(counts.get(team, {}).get(unit_name, 0)))
		result.append(row)
	return result


## "12:05".
static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
