class_name Team
## Team identifiers and their placeholder colors.

## Factions. NEUTRAL is never an enemy of anyone.
enum Id { NEUTRAL, BLUE, RED }

## Placeholder color per team (Team.Id -> Color).
const COLORS := {
	Id.NEUTRAL: Color(0.6, 0.6, 0.6),
	Id.BLUE: Color(0.3, 0.55, 1.0),
	Id.RED: Color(1.0, 0.35, 0.3),
}


static func color_of(id: Id) -> Color:
	return COLORS.get(id, Color.WHITE)
