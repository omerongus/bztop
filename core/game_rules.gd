@tool
class_name GameRules
## Match rules. Stored as project settings so they appear in
## Project Settings > Gameplay and can be changed at runtime by menus.

## Project setting key: whether shots can damage units of the shooter's team.
const FRIENDLY_FIRE := "gameplay/rules/friendly_fire"
## Project setting key: scrap a wreck drops, as a multiple of the unit's cost.
## 1 = scrap is conserved (default); below 1 fights destroy scrap, above 1
## fights create it.
const SALVAGE_MULTIPLIER := "gameplay/rules/salvage_multiplier"
## Project setting key: whether the fog of war hides what a team can't see.
const FOG_OF_WAR := "gameplay/rules/fog_of_war"
## Project setting key: difficulty level, an index into CommanderDifficulty.LEVELS
## (0 easy, 1 normal, 2 hard). Read when a match starts.
const DIFFICULTY := "gameplay/rules/difficulty"
## Values the pause menu cycles through.
const SALVAGE_STEPS: Array[float] = [0.0, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0]


static func friendly_fire() -> bool:
	return ProjectSettings.get_setting(FRIENDLY_FIRE, true)


static func set_friendly_fire(enabled: bool) -> void:
	ProjectSettings.set_setting(FRIENDLY_FIRE, enabled)


static func fog_of_war() -> bool:
	return ProjectSettings.get_setting(FOG_OF_WAR, true)


static func set_fog_of_war(enabled: bool) -> void:
	ProjectSettings.set_setting(FOG_OF_WAR, enabled)


static func difficulty() -> int:
	return ProjectSettings.get_setting(DIFFICULTY, 1)


static func set_difficulty(level: int) -> void:
	ProjectSettings.set_setting(DIFFICULTY, level)


static func salvage_multiplier() -> float:
	return ProjectSettings.get_setting(SALVAGE_MULTIPLIER, 1.0)


static func set_salvage_multiplier(value: float) -> void:
	ProjectSettings.set_setting(SALVAGE_MULTIPLIER, maxf(value, 0.0))


## The next value after `current` in SALVAGE_STEPS (wraps around).
static func next_salvage_step(current: float) -> float:
	for step in SALVAGE_STEPS:
		if step > current + 0.001:
			return step
	return SALVAGE_STEPS[0]


## Scrap a wreck leaves: the unit's value times the multiplier, plus cargo.
static func wreck_scrap(unit_value: int, multiplier: float, cargo: int) -> int:
	return roundi(unit_value * maxf(multiplier, 0.0)) + cargo


## Whether a shot may damage a target. A unit never hits itself.
static func can_hit(attacker_team: Team.Id, target_team: Team.Id, is_shooter: bool, friendly_fire_on: bool) -> bool:
	if is_shooter:
		return false
	return friendly_fire_on or attacker_team != target_team
