class_name PlayerController
extends Controller
## Twin-stick input: WASD moves in screen space, the turret aims at the mouse.


func update_intent(unit: Node2D, _delta: float) -> void:
	move_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	aim_point = unit.get_global_mouse_position()
	boost = Input.is_action_pressed("boost")
	fire_primary = Input.is_action_pressed("fire_primary")
	fire_secondary = Input.is_action_pressed("fire_secondary")
