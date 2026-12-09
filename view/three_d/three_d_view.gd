class_name ThreeDView
extends TopDownView
## The whole game seen in 3D, still pixel art (test: chosen in Settings).
## It keeps everything of the top-down view that lies over the world (camera
## follow and shake, selection rings, bars, order marks) and hands the world
## itself to ThreeDScene, which draws it from the current camera angle. While
## the angle is a command one (free mouse), the marks are laid over the 3D
## picture and every screen/ground conversion goes through its camera.


func _ready() -> void:
	super()
	process_priority = -1  # the camera rig has moved before the scene reads it


## The 3D scene when it shows an angle the mouse works on, or null.
func _scene() -> ThreeDScene:
	var scene := FirstPersonView.of(get_tree()) as ThreeDScene
	return scene if scene and scene.shows_command() else null


func screen_to_ground(screen: Vector2) -> Vector2:
	var scene := _scene()
	return scene.screen_to_ground(screen) if scene else super(screen)


func ground_to_screen(ground: Vector2) -> Vector2:
	var scene := _scene()
	return scene.ground_to_screen(ground) if scene else super(ground)


## How far (ground px) to move a mark so it sits on its thing up a hill.
func lift(point: Vector2) -> Vector2:
	var scene := _scene()
	return scene.lift(point) if scene else Vector2.ZERO


## Lays the marks over the 3D picture (`ground_to_screen` on level ground).
func place_marks(transform: Transform2D) -> void:
	var marks := marks_layer()
	marks.follow_viewport_enabled = false
	marks.transform = transform
