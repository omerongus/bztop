class_name PlayerController
extends Controller
## Twin-stick input: WASD moves in screen space, the turret aims at the mouse.
## While command mode is held (Ctrl) the mouse buttons give orders, and over
## the HUD they press buttons, so the weapons don't fire then. Space gets
## out of the vehicle or into an empty one (Crew.hop): this controller then
## drives the new body.
## N swaps the secondary weapon (WeaponComponent.cycle: machine gun / mortar);
## M lays a mine behind the vehicle (Mine.lay).
## One-off actions go through act() and messages for the player through
## tell(), so the online guest's work too (NetGuestController sends them to
## the host, whose NetPlayerController acts on the real body).

## One-off actions (input action names; see act()).
const ACTIONS: Array[StringName] = [&"hop_out", &"swap_secondary", &"lay_mine"]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not get_parent() is Unit:
		return
	for action in ACTIONS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			act(action)
			return


## Does a one-off action with the body: hop_out (Crew.hop), swap_secondary
## (WeaponComponent.cycle), lay_mine (Mine.lay).
func act(action: StringName) -> void:
	var body := get_parent() as Unit
	if body == null:
		return
	match action:
		&"hop_out":
			Crew.hop(body)
		&"swap_secondary":
			var weapon := body.secondary.cycle() if body.secondary else null
			if weapon:
				tell(body, "Secondary weapon: %s" % weapon.display_name, Vector2.INF, false)
		&"lay_mine":
			var problem := Mine.lay(body)
			if problem != "":
				tell(body, problem, Vector2.INF, false)


## Whether this machine's player drives with this controller (false: the
## online guest's body on the host, see NetPlayerController).
func is_local() -> bool:
	return true


## Shows `text` to whoever drives `body`: here, or on the online guest's
## machine when it's the guest's body (NetSync.tell_guest).
static func tell(body: Unit, text: String, at: Vector2, urgent: bool) -> void:
	var player := body.controller as PlayerController if body else null
	if player and not player.is_local():
		var sync := NetSync.of(body.get_tree())
		if sync:
			sync.tell_guest(text, at, urgent)
		return
	EventBus.alert_raised.emit(text, at, urgent)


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
