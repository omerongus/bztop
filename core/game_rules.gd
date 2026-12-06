@tool
class_name GameRules
## Match rules. Stored as project settings so they appear in
## Project Settings > Gameplay and can be changed at runtime by menus.

## Project setting key: whether shots can damage units of the shooter's team.
const FRIENDLY_FIRE := "gameplay/rules/friendly_fire"


static func friendly_fire() -> bool:
	return ProjectSettings.get_setting(FRIENDLY_FIRE, true)


static func set_friendly_fire(enabled: bool) -> void:
	ProjectSettings.set_setting(FRIENDLY_FIRE, enabled)


## Whether a shot may damage a target. A unit never hits itself.
static func can_hit(attacker_team: Team.Id, target_team: Team.Id, is_shooter: bool, friendly_fire_on: bool) -> bool:
	if is_shooter:
		return false
	return friendly_fire_on or attacker_team != target_team
