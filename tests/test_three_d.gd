@tool
extends McpTestSuite
## The 3D view: chosen by the view setting, and rays that find the ground.

func suite_name() -> String:
	return "three_d"


func test_mode_picks_the_view() -> void:
	var view := WorldView.create(WorldView.Mode.THREE_D)
	assert_true(view is ThreeDView, "3D mode")
	view.free()
	view = WorldView.create(WorldView.Mode.TOP_DOWN)
	assert_false(view is ThreeDView, "top-down stays the plain view")
	view.free()


func test_ray_finds_flat_ground_and_hills() -> void:
	var down := Vector3(0, -1, -1).normalized()
	var level := ThreeDScene.ray_ground(Vector3(0, 50, 50), down, null)
	assert_true(level.distance_to(Vector2(0, 0)) < 1.0, "flat: %s" % level)
	var hill := HeightFeature.new()
	hill.form = HeightFeature.Form.HILL
	hill.radius = 200.0
	hill.height = 100.0
	var field := Heightfield.build(Rect2(-600, -600, 1200, 1200), [hill])
	var hit := ThreeDScene.ray_ground(Vector3(0, 50, 50), down, field)
	assert_gt(hit.y, 20.0, "the hill is met before the point behind it")
	hill.free()


func test_there_is_a_command_angle_and_a_chase_angle() -> void:
	assert_true(ThreeDScene.ANGLES[0].ortho, "starts in command")
	assert_false(ThreeDScene.ANGLES[1].ortho, "then behind the tank")
