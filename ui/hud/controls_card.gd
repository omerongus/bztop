class_name ControlsCard
extends PanelContainer
## Every key in one card, grouped by what you do (? toggles it, or the pause
## menu's Controls button). The game waits meanwhile, but online it goes on.

## Sections: title, then [keys, what they do] rows.
const SECTIONS := [
	["DRIVE & FIGHT", [
		["{move}", "drive"],
		["{boost}", "boost"],
		["{fire_primary} / {fire_secondary}", "main gun / secondary, toward the cursor"],
		["{swap_secondary}", "swap the secondary: machine gun / mortar (lobbed, splash)"],
		["{lay_mine}", "lay a mine behind you (8 scrap, 10 at most)"],
		["{hop_out}", "get out of the vehicle / into an empty one"],
	]],
	["COMMAND YOUR UNITS", [
		["{select_near}", "select units near you (tap again: more)"],
		["{command_mode} + drag", "box select · {command_mode}+click a unit"],
		["{order_here}", "move / attack at the cursor"],
		["{order_follow}  {order_hold}  {order_return}", "follow me · hold (buildings: deploy) · back to base"],
		["{move_mode_toggle}  (Alt)", "move mode Sweep / Rush (Alt: the other one)"],
		["F1..F8", "select a squad (Shift adds) · {command_mode}+F1..F8 tie the selection together"],
		["{command_map} (hold)", "command map: every squad and unit, large"],
		["Esc", "clear the selection"],
	]],
	["BUILD", [
		["{build_1} .. {build_6}", "build at the shown building"],
		["{cycle_producer}", "switch building · {build_cancel} cancel · {set_rally} rally point"],
		["{toggle_build_menu}", "hide / show the build menu"],
		["{construct_1}  {construct_2}  {construct_3}  {construct_4}", "Constructor: Gun Tower · Scrap Silo · Tech Center · Repair Depot"],
	]],
	["GAME", [
		["{pause} / Esc", "pause menu (settings, keys); frees the mouse in the browser"],
		["F11", "test speed x2, x4"],
		["{alert_log}", "alert log (click an entry: ping it on the minimap)"],
		["?", "this card"],
	]],
]


## Whether this card paused the game (it may only go on if it did).
var _paused_game := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_theme_stylebox_override("panel", HudTheme._box(Color(HudTheme.PANEL_COLOR, 0.98), HudTheme.ACCENT, 6.0))
	_build()


## Fills the card with the keys bound now.
func _build() -> void:
	for child in get_children():
		child.queue_free()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	add_child(column)
	column.add_child(HudHeader.new("CONTROLS  ·  ? TO CLOSE"))
	for section in SECTIONS:
		column.add_child(HudHeader.new(section[0], HudTheme.PHOSPHOR))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 0)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(grid)
		for row in section[1]:
			var key := HudTheme.label(KeyBindings.fill(row[0]), false, HudTheme.ACCENT)
			key.custom_minimum_size = Vector2(150, 0)
			grid.add_child(key)
			grid.add_child(HudTheme.label(KeyBindings.fill(row[1])))


func _unhandled_input(event: InputEvent) -> void:
	if not is_controls_key(event):
		return
	get_viewport().set_input_as_handled()
	var menu := PauseMenu.of(get_tree())
	if visible:
		close()
	elif menu and menu.visible:
		menu.show_controls()
	elif not get_tree().paused:  # else the end screen is up
		open()


## Whether `event` types "?", on whatever key the keyboard has it, or presses
## the key it is on in an English one (the action controls_card).
static func is_controls_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	return key.unicode == KEY_QUESTION or key.keycode == KEY_QUESTION or key.is_action_pressed("controls_card")


func open() -> void:
	_build()
	visible = true
	_paused_game = not NetSession.is_online(get_tree()) and not get_tree().paused
	if _paused_game:
		get_tree().paused = true


func close() -> void:
	visible = false
	if _paused_game:
		get_tree().paused = false
	_paused_game = false


## The card in the HUD, or null.
static func of(tree: SceneTree) -> ControlsCard:
	for node in tree.get_nodes_in_group(&"controls_card"):
		return node as ControlsCard
	return null


func _enter_tree() -> void:
	add_to_group(&"controls_card")
