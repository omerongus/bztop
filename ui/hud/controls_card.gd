class_name ControlsCard
extends PanelContainer
## Every key in one card, grouped by what you do (? toggles it, or the pause
## menu's Controls button). The game keeps running underneath.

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


func _ready() -> void:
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
	if event.is_action_pressed("controls_card") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if not visible:
		_build()
	visible = not visible


## The card in the HUD, or null.
static func of(tree: SceneTree) -> ControlsCard:
	for node in tree.get_nodes_in_group(&"controls_card"):
		return node as ControlsCard
	return null


func _enter_tree() -> void:
	add_to_group(&"controls_card")
