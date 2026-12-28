extends Node
## Loads one map and writes down its ground, scrap, bases and routes. Started
## by maps.py, never by hand. The user arguments are this file and a JSON:
##   {"scene": "res://world/map_01.tscn", "cell": 48}
## Prints one line "MAP {json}". Older versions of the game run this file too:
## use only what they have.

## Physics frames to wait for the navigation mesh.
const PATIENCE := 1200

var _map: RID


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1]))
	seed(1)
	RenderingServer.render_loop_enabled = false
	get_tree().change_scene_to_file(plan.scene)
	await get_tree().scene_changed
	var scene := get_tree().current_scene
	var systems: Node = scene.find_children("*", "MatchSystems", true, false)[0]
	var area: Rect2 = systems.map_bounds
	_map = scene.get_world_2d().navigation_map
	for i in PATIENCE:  # until there is a mesh to walk on
		await get_tree().physics_frame
		if NavigationServer2D.map_get_iteration_id(_map) > 0 \
				and not NavigationServer2D.map_get_closest_point(_map, area.end).is_zero_approx():
			break
	print("MAP ", JSON.stringify(_scan(area, float(plan.cell))))
	get_tree().quit()


func _scan(area: Rect2, cell: float) -> Dictionary:
	var size := Vector2i((area.size / cell).ceil())
	var open := []
	var height := []
	var ground := []
	var kinds := [""]
	for y in size.y:
		for x in size.x:
			var at := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell
			open.append(int(NavigationServer2D.map_get_closest_point(_map, at).distance_to(at) < cell * 0.5))
			height.append(roundi(Terrain.height_at(get_tree(), at)))
			var type := Terrain.at(get_tree(), at)
			var kind: String = type.display_name if type else ""
			if not kind in kinds:
				kinds.append(kind)
			ground.append(kinds.find(kind))
	var bases := []
	for node in get_tree().get_nodes_in_group(Foundry.FOUNDRY_GROUP):
		bases.append({"team": Team.Id.keys()[node.team].to_lower(), "at": _xy(node.global_position)})
	var fields := []
	for field: ScrapField in get_tree().current_scene.find_children("*", "ScrapField", true, false):
		var row := {"name": String(field.name), "at": _xy(field.global_position),
			"radius": field.radius, "worth": field.max_pieces * field.piece_value, "ways": []}
		for base in bases:
			row.ways.append(_way(Vector2(base.at[0], base.at[1]), field.global_position))
		fields.append(row)
	var spawns := []
	for node: Node2D in get_tree().current_scene.find_children("*Spawn*", "Node2D", true, false):
		if node is Marker2D:
			spawns.append({"name": String(node.name), "at": _xy(node.global_position)})
	var route := []
	if bases.size() == 2:
		route = _path(Vector2(bases[0].at[0], bases[0].at[1]), Vector2(bases[1].at[0], bases[1].at[1])) \
			.map(_xy)
	return {"area": [area.position.x, area.position.y, area.size.x, area.size.y], "cell": cell,
		"size": [size.x, size.y], "open": open, "height": height, "ground": ground, "kinds": kinds,
		"bases": bases, "fields": fields, "spawns": spawns, "route": route}


func _xy(at: Vector2) -> Array:
	return [roundi(at.x), roundi(at.y)]


func _path(from: Vector2, to: Vector2) -> Array:
	return Array(NavigationServer2D.map_get_path(_map, from, to, true))


## Length in px of the way, or -1 when it does not get near.
func _way(from: Vector2, to: Vector2) -> float:
	var path := _path(from, to)
	if path.is_empty() or path[-1].distance_to(to) > 200.0:
		return -1.0
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	return roundf(length)
