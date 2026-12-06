@tool
extends McpTestSuite
## WorldView: mode fallback, top-down visual factory, and the architecture
## rule that keeps the simulation presentation-free (so other view modes —
## isometric, 3D — only need a new WorldView).

## Folders allowed to draw or read the mouse in canvas space.
const PRESENTATION_DIRS := ["res://view/", "res://ui/", "res://addons/", "res://tests/"]


func suite_name() -> String:
	return "world_view"


func test_unimplemented_modes_fall_back_to_top_down() -> void:
	for mode in [WorldView.Mode.TOP_DOWN, WorldView.Mode.ISOMETRIC, WorldView.Mode.THREE_D]:
		var view := track(WorldView.create(mode)) as WorldView
		assert_true(view is TopDownView, "mode %d" % mode)


func test_default_mode_is_top_down() -> void:
	assert_eq(WorldView.configured_mode(), WorldView.Mode.TOP_DOWN)


func test_top_down_factory_builds_visuals() -> void:
	var cases := {
		WorldView.KIND_BLOCK: [Block.new(), BlockVisual],
		WorldView.KIND_GROUND: [Ground.new(), GroundVisual],
		WorldView.KIND_SCRAP: [ScrapPickup.new(), ScrapVisual],
	}
	for kind in cases:
		var entity: Node = track(cases[kind][0])
		TopDownView.build_visual(entity, kind)
		var visual := entity.get_node_or_null("Visual")
		assert_true(visual != null and is_instance_of(visual, cases[kind][1]), "visual for %s" % kind)


func test_simulation_code_does_not_draw_or_read_the_mouse() -> void:
	var offenders: Array[String] = []
	for path in _scripts("res://"):
		if PRESENTATION_DIRS.any(func(d): return path.begins_with(d)):
			continue
		var text := FileAccess.get_file_as_string(path)
		if text.contains("func _draw(") or text.contains("get_global_mouse_position("):
			offenders.append(path)
	assert_eq(offenders, [] as Array[String], "drawing and screen->world conversions belong to the WorldView")


func _scripts(dir: String) -> Array[String]:
	var result: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			result.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			result.append_array(_scripts(dir.path_join(sub) + "/"))
	return result
