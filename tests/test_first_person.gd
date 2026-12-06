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
