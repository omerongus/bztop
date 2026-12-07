class_name MapCatalog
## The playable maps, in the order the pause menu cycles them. The project's
## main scene is the first one.

const MAPS: Array[Dictionary] = [
	{name = "Shattered Basin", size = "large", path = "res://world/map_02.tscn"},
	{name = "The Crossing", size = "small", path = "res://world/map_01.tscn"},
]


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
