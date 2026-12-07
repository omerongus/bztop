@tool
class_name TutorialCatalog
## The tutorial missions in order, the map they're played on, which one is
## being played and how many are completed (project settings, saved by
## SettingsStore).

## Scene every mission is played on.
const MAP := "res://world/tutorial_map.tscn"
## The missions, in order.
const MISSIONS: Array[String] = [
	"res://tutorial/missions/mission_01_basic_training.tres",
	"res://tutorial/missions/mission_02_base_and_scrap.tres",
	"res://tutorial/missions/mission_03_command.tres",
	"res://tutorial/missions/mission_04_pilot.tres",
]
## Project setting key: index of the mission to play.
const SETTING_MISSION := "gameplay/tutorial_mission"
## Project setting key: number of missions completed (in order).
const SETTING_DONE := "gameplay/tutorial_done"


static func mission(index: int) -> TutorialMission:
	return load(MISSIONS[clampi(index, 0, MISSIONS.size() - 1)]) as TutorialMission


## Index of the mission chosen to play.
static func current_index() -> int:
	return clampi(ProjectSettings.get_setting(SETTING_MISSION, 0), 0, MISSIONS.size() - 1)


## Missions completed so far.
static func completed() -> int:
	return ProjectSettings.get_setting(SETTING_DONE, 0)


## Records mission `index` as completed (and saves to `path`).
static func mark_done(index: int, path := SettingsStore.PATH) -> void:
	if index + 1 > completed():
		ProjectSettings.set_setting(SETTING_DONE, index + 1)
		SettingsStore.save(path)


## Starts mission `index` (changes scene to the tutorial map).
static func start(tree: SceneTree, index: int) -> void:
	ProjectSettings.set_setting(SETTING_MISSION, index)
	SettingsStore.save()
	tree.paused = false
	tree.change_scene_to_file(MAP)
