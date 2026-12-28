extends Node
## Time of the main-thread parts of a rebake, and whether the grids agree.
func _ready(): run.call_deferred()
func run():
	var tree := get_tree()
	for map in ["res://world/map_01.tscn", "res://world/map_02.tscn"]:
		tree.change_scene_to_file(map)
		for i in 90: await tree.process_frame
		var r = tree.get_first_node_in_group("nav_region")
		var t := Time.get_ticks_usec(); var a = r._build_router(r.navigation_polygon); var warm := Time.get_ticks_usec() - t
		r._costs.clear()
		t = Time.get_ticks_usec(); var b = r._build_router(r.navigation_polygon); var cold := Time.get_ticks_usec() - t
		t = Time.get_ticks_usec(); var f = Terrain.heights(tree); var n = f.cliff_polygons().size() if f else 0; var cliffs := Time.get_ticks_usec() - t
		var same: bool = a.find(Vector2(-1400, 0), Vector2(1400, 100)) == b.find(Vector2(-1400, 0), Vector2(1400, 100))
		t = Time.get_ticks_usec(); r._baking = false; r._pending = true; r._bake(); var bake := Time.get_ticks_usec() - t
		print("RESULT %s router cold %d ms, warm %d ms, cliffs %d ms (%d), whole _bake() on main %d ms, same route %s" % [map.get_file(), cold / 1000, warm / 1000, cliffs / 1000, n, bake / 1000, same])
	tree.quit()
