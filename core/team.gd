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


## Project setting: the colour the player picked for their team.
const PLAYER_COLOR_SETTING := "gameplay/team/player_color"


## Team paint for sprites: see TeamPalette.paint().
static func paint_of(id: Id) -> Dictionary:
	return TeamPalette.paint(paint_colors.get(id, Color(0.6, 0.6, 0.6)))


## The team's colour for markers, bars and the minimap (a light shade of its paint).
static func color_of(id: Id) -> Color:
	if paint_colors.has(id):
		return paint_of(id).ramp[3]
	return COLORS.get(id, Color.WHITE)


## The colour the player picked (the art's blue by default).
static func player_color() -> Color:
	return ProjectSettings.get_setting(PLAYER_COLOR_SETTING, TeamPalette.preset_color("blue"))


## Saves the player's colour. In a running offline match it applies at once.
static func set_player_color(color: Color, tree: SceneTree = null) -> void:
	ProjectSettings.set_setting(PLAYER_COLOR_SETTING, color)
	var match_controller := MatchController.of(tree) if tree else null
	if match_controller and not NetSession.is_online(tree):  # online colours were agreed at the start
		apply_match_colors(match_controller.player_team)


## Sets both sides' paint for a match: the player's pick, and a contrasting
## colour for the other side. An online match passes the colours its two
## players agreed on (NetSession.match_colors).
static func apply_match_colors(player: Id, online_colors := {}) -> void:
	var other: Id = Id.RED if player == Id.BLUE else Id.BLUE
	if not online_colors.is_empty():
		paint_colors = online_colors.duplicate()
		return
	var mine := player_color()
	paint_colors = {player: mine, other: TeamPalette.opponent_for(mine)}
