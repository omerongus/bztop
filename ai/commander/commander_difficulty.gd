@tool
class_name CommanderDifficulty
extends Resource
## A difficulty level: how a CommanderProfile is adjusted at match start
## (apply()). Difficulty changes how aggressive, quick and contesting the
## commander is, never its income: no free scrap, so scrap stays scarce for
## both sides. One .tres per level, listed in LEVELS.

## The levels, easiest first (the index is the GameRules.DIFFICULTY setting).
const LEVELS: Array[String] = [
	"res://data/ai/difficulty_easy.tres",
	"res://data/ai/difficulty_normal.tres",
	"res://data/ai/difficulty_hard.tres",
]

## Name shown in the menus.
@export var display_name := "Normal"
## One line on what changes.
@export var description := ""
@export_group("Attacks")
## Multiplies the delay before the first wave (above 1 = later).
@export var first_wave_delay_scale := 1.0
## Added to the first wave's size and to the largest wave.
@export var wave_size_bonus := 0
## Added to the largest wave size (on top of wave_size_bonus).
@export var max_wave_size_bonus := 0
## Multiplies the first raid's time and the time between raids.
@export var raid_interval_scale := 1.0
## Added to the raid size (never below 1).
@export var raid_size_bonus := 0
@export_group("Economy and defence")
## Added to the harvesters kept: more of them contest the scrap fields.
@export var harvester_bonus := 0
## Added to the units sent to protect a harvester (never below 0).
@export var harvester_responder_bonus := 0
@export_group("Reactions")
## Multiplies the time between decisions (above 1 = slower).
@export var think_interval_scale := 1.0


## A copy of `base` adjusted for this level (base is left unchanged).
func apply(base: CommanderProfile) -> CommanderProfile:
	var profile := base.duplicate() as CommanderProfile
	profile.first_wave_delay = base.first_wave_delay * first_wave_delay_scale
	profile.first_wave_size = maxi(base.first_wave_size + wave_size_bonus, 1)
	profile.max_wave_size = maxi(base.max_wave_size + wave_size_bonus + max_wave_size_bonus, profile.first_wave_size)
	profile.raid_start = base.raid_start * raid_interval_scale
	profile.raid_interval = base.raid_interval * raid_interval_scale
	profile.raid_size = maxi(base.raid_size + raid_size_bonus, 1)
	profile.desired_harvesters = maxi(base.desired_harvesters + harvester_bonus, 1)
	profile.harvester_responders = maxi(base.harvester_responders + harvester_responder_bonus, 0)
	profile.think_interval = base.think_interval * think_interval_scale
	return profile


## The level chosen in the settings (GameRules.difficulty()).
static func current() -> CommanderDifficulty:
	return load(LEVELS[clampi(GameRules.difficulty(), 0, LEVELS.size() - 1)]) as CommanderDifficulty
