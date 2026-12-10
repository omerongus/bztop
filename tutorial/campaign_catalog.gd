@tool
class_name CampaignCatalog
## The campaign "First Contact" (Core Guard against the Brood): its missions in
## order (each on its own map), which one is being played and how many are
## completed (project settings, saved by SettingsStore). Missions unlock in order.

## Name of the campaign.
const TITLE := "First Contact"
## The missions, in order.
const MISSIONS: Array[String] = [
	"res://campaign/missions/mission_01_silent_survey.tres",
	"res://campaign/missions/mission_02_dig_in.tres",
	"res://campaign/missions/mission_03_spreading.tres",
	"res://campaign/missions/mission_04_burn_the_hive.tres",
]
## Project setting key: index of the mission to play.
const SETTING_MISSION := "gameplay/campaign_mission"
## Project setting key: number of missions completed (in order).
const SETTING_DONE := "gameplay/campaign_done"


static func mission(index: int) -> TutorialMission:
	return load(MISSIONS[clampi(index, 0, MISSIONS.size() - 1)]) as TutorialMission


## Index of the mission chosen to play.
static func current_index() -> int:
	return clampi(ProjectSettings.get_setting(SETTING_MISSION, 0), 0, MISSIONS.size() - 1)


## Index of the mission played on the scene `path`, or -1.
static func index_of_map(path: String) -> int:
	for i in MISSIONS.size():
		if mission(i).map == path:
			return i
	return -1


## Missions completed so far.
static func completed() -> int:
	return ProjectSettings.get_setting(SETTING_DONE, 0)


## Whether mission `index` can be played (the first, or after the one before).
static func unlocked(index: int) -> bool:
	return index <= completed()


## Records mission `index` as completed (and saves to `path`).
static func mark_done(index: int, path := SettingsStore.PATH) -> void:
	if index + 1 > completed():
		ProjectSettings.set_setting(SETTING_DONE, index + 1)
		SettingsStore.save(path)


## Starts mission `index` (changes scene to its map).
static func start(tree: SceneTree, index: int) -> void:
	ProjectSettings.set_setting(SETTING_MISSION, index)
	SettingsStore.save()
	tree.paused = false
	tree.change_scene_to_file(mission(index).map)
