@tool
class_name GameSpeed
## How fast a match runs, as Engine.time_scale. Strategy modes (skirmish,
## campaign, tutorial) and the endless siege have their own setting: the first
## need time to think, the siege is an action mode. Online games always run at
## ONLINE, so both players' games agree.

## Project setting keys (saved by SettingsStore).
const STRATEGY := "gameplay/rules/speed_strategy"
const SIEGE := "gameplay/rules/speed_siege"
## Defaults, as a share of the original speed.
const DEFAULTS := {STRATEGY: 0.75, SIEGE: 1.0}
const ONLINE := 1.0
## Range and step of the sliders.
const SLOWEST := 0.5
const FASTEST := 1.5
const STEP := 0.05

## Extra factor of the test key (F11), see DebugHud.
static var test_factor := 1.0


static func value(setting: String) -> float:
	return clampf(ProjectSettings.get_setting(setting, DEFAULTS[setting]), SLOWEST, FASTEST)


static func set_value(setting: String, speed: float) -> void:
	ProjectSettings.set_setting(setting, clampf(speed, SLOWEST, FASTEST))


## The speed of a match of this kind.
static func speed_for(online: bool, siege: bool) -> float:
	if online:
		return ONLINE
	return value(SIEGE if siege else STRATEGY)


## Applies the speed to the running match.
static func apply(tree: SceneTree) -> void:
	Engine.time_scale = speed_for(NetSession.is_online(tree), SiegeDirector.of(tree) != null) * test_factor


## Back to normal time, for the menus.
static func clear() -> void:
	test_factor = 1.0
	Engine.time_scale = 1.0
