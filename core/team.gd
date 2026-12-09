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


## Middle shade of each team's paint (what the sprites are painted with).
static var paint_colors := {
	Id.BLUE: TeamPalette.preset_color("blue"),
	Id.RED: TeamPalette.preset_color("red"),
}


## Team paint for sprites: see TeamPalette.paint().
static func paint_of(id: Id) -> Dictionary:
	return TeamPalette.paint(paint_colors.get(id, Color(0.6, 0.6, 0.6)))


static func color_of(id: Id) -> Color:
	return COLORS.get(id, Color.WHITE)
