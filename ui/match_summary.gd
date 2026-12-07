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


## "12:05".
static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
