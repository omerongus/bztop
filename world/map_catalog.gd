class_name MapCatalog
## The playable maps, in the order the menus cycle them. The first one is the
## default; the chosen one is saved in the SETTING project setting.

const MAPS: Array[Dictionary] = [
	{name = "Shattered Basin", size = "large", path = "res://world/map_02.tscn"},
	{name = "The Crossing", size = "small", path = "res://world/map_01.tscn"},
]

## Project setting key: path of the map chosen in the main menu.
const SETTING := "gameplay/map"


## Index of the map at `path` (scene_file_path), or 0 when unknown.
static func index_of(path: String) -> int:
	for i in MAPS.size():
		if MAPS[i].path == path:
			return i
	return 0


## The map after the one at `path`, wrapping around.
static func next_after(path: String) -> Dictionary:
	return MAPS[(index_of(path) + 1) % MAPS.size()]


## "Shattered Basin (large)".
static func label(map: Dictionary) -> String:
	return "%s (%s)" % [map.name, map.size]


## The map chosen in the menus (SETTING), or the first one.
static func selected() -> Dictionary:
	return MAPS[index_of(ProjectSettings.get_setting(SETTING, MAPS[0].path))]
