class_name PlayerController
extends Controller
## Twin-stick input: WASD moves in screen space, the turret aims at the mouse.
## While command mode is held (Ctrl) the mouse buttons give orders, and over
## the HUD they press buttons, so the weapons don't fire then. Space gets
## out of the vehicle or into an empty one (Crew.hop): this controller then
## drives the new body.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("hop_out") and not event.is_echo() and get_parent() is Unit:
		get_viewport().set_input_as_handled()
		Crew.hop(get_parent() as Unit)


func update_intent(unit: Node2D, _delta: float) -> void:
	move_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if FirstPersonView.is_on(unit.get_tree()):  # relative to where the view looks
		move_dir = FirstPersonView.of(unit.get_tree()).move_dir(move_dir)
	aim_point = WorldView.mouse_on_ground(unit)  # ground point under the cursor, in any view
	boost = Input.is_action_pressed("boost")
	# No firing in command mode or while clicking the HUD (in first person the
	# mouse is captured: the HUD can't be clicked, whatever the cursor's last spot).
	var first_person := FirstPersonView.is_on(unit.get_tree())
	var commanding := Input.is_action_pressed("command_mode") or CommandInput.is_placing(unit.get_tree()) \
		or (not first_person and Hud.blocks_mouse(unit.get_viewport()))
	fire_primary = not commanding and Input.is_action_pressed("fire_primary")
	fire_secondary = not commanding and Input.is_action_pressed("fire_secondary")
