@tool
extends McpTestSuite
## FirstPersonView: the ground plane mapped into 3D, and walking relative to the view.

var view: FirstPersonView


func suite_name() -> String:
	return "first_person"


func setup() -> void:
	view = FirstPersonView.new()


func teardown() -> void:
	view.free()


func test_ground_maps_to_xz_in_metres() -> void:
	assert_eq(FirstPersonView._to_3d(Vector2(100, -50), 1.7), Vector3(100 * FirstPersonView.SCALE, 1.7, -50 * FirstPersonView.SCALE))


func test_w_walks_where_you_look() -> void:
	view.yaw = PI * 0.5  # looking "down" the map (+y)
	assert_true(view.move_dir(Vector2(0, -1)).is_equal_approx(Vector2(0, 1)))


func test_d_strafes_right() -> void:
	view.yaw = PI  # looking west: right is north (-y)
	assert_true(view.move_dir(Vector2(1, 0)).is_equal_approx(Vector2(0, -1)))


## Every triangle of an extruded square, wound either way: walls face away
## from the centre, the top faces up, and each triangle's winding matches its
## normal (Godot's front faces: (p2 - p0) x (p1 - p0) along the normal).
func test_prism_faces_point_outward_for_both_windings() -> void:
	var square := PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 100), Vector2(0, 100)])
	var reversed := square.duplicate()
	reversed.reverse()
	for polygon in [square, reversed]:
		var arrays := FirstPersonProxies.prism(polygon, 5.0).surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var centre := Vector3(5, 2.5, 5)  # the square's middle, in metres
		for i in range(0, vertices.size(), 3):
			var p0 := vertices[i]
			var p1 := vertices[i + 1]
			var p2 := vertices[i + 2]
			var normal := normals[i]
			assert_true((p2 - p0).cross(p1 - p0).dot(normal) > 0.0, "winding matches the normal")
			var middle := (p0 + p1 + p2) / 3.0
			if normal.is_equal_approx(Vector3.UP):
				assert_true(is_equal_approx(middle.y, 5.0), "the top is at the top")
			else:
				assert_true(normal.dot(middle - centre) > 0.0, "walls face outward")


## Rocks and walls are static: their proxy must be placed where the block is
## when it is made (they are never updated afterwards).
func test_block_proxy_sits_where_the_block_is() -> void:
	var block := Block.new()
	block.position = Vector2(1500, -300)
	block.size = Vector2(120, 520)
	(Engine.get_main_loop() as SceneTree).root.add_child(block)  # global_position needs the tree
	var proxy := view._make_proxy(block)
	assert_eq(proxy.position, FirstPersonView._to_3d(Vector2(1500, -300)))
	proxy.free()
	block.free()


func test_compass_bearing_puts_north_at_zero() -> void:
	assert_true(is_equal_approx(FirstPersonHud.bearing_degrees(-PI * 0.5), 0.0), "north")
	assert_true(is_equal_approx(FirstPersonHud.bearing_degrees(0.0), 90.0), "east")
	assert_true(is_equal_approx(FirstPersonHud.bearing_degrees(PI), 270.0), "west")


func test_cockpit_eye_sits_above_the_pilot_eye_for_tanks() -> void:
	assert_eq(FirstPersonView.eye_height(null), FirstPersonView.EYE_HEIGHT)
	var tank := _unit("tank")
	assert_true(FirstPersonView.eye_height(tank) > 1.0, "a tank's eye is above its hull")
	tank.free()


## A threat range builds a ring on the ground; without one there is none.
func test_range_ring_only_with_a_threat_range() -> void:
	var material := func(c: Color): return StandardMaterial3D.new()
	var stats := load("res://data/units/sentry.tres") as UnitStats
	var armed := FirstPersonProxies.build(stats, false, Team.Id.RED, null, 300.0, material)
	var unarmed := FirstPersonProxies.build(stats, false, Team.Id.RED, null, 0.0, material)
	assert_true(armed.get_node_or_null("Range") != null, "ring")
	assert_eq(unarmed.get_node_or_null("Range"), null)
	armed.free()
	unarmed.free()


## Different looks build different silhouettes (not the same box for all).
func test_artillery_and_tank_silhouettes_differ() -> void:
	var material := func(c: Color): return StandardMaterial3D.new()
	var a := FirstPersonProxies.build(load("res://data/units/artillery.tres"), true, Team.Id.BLUE, null, 0.0, material)
	var b := FirstPersonProxies.build(load("res://data/units/light_tank.tres"), true, Team.Id.BLUE, null, 0.0, material)
	assert_true(_mesh_count(a) != _mesh_count(b), "artillery and tank are built differently")
	a.free()
	b.free()


func test_effects_expire() -> void:
	var effects := FirstPersonEffects.new()
	effects.explosion(Vector3.ZERO, 4.0, Color.ORANGE, 0.5)
	var big := effects.count()
	effects.explosion(Vector3.ZERO, 0.5, Color.ORANGE, 0.2)
	assert_true(big > effects.count() - big, "a big explosion has more pieces than a hit")
	for i in 40:
		effects.update(0.1)
	assert_eq(effects.count(), 0)
	effects.free()


func _unit(scene_name: String) -> Unit:
	var unit := (load("res://units/%s.tscn" % scene_name) as PackedScene).instantiate() as Unit
	(Engine.get_main_loop() as SceneTree).root.add_child(unit)  # @onready components
	return unit


func _mesh_count(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		count += _mesh_count(child)
	return count
