class_name ControlsCard
extends PanelContainer
## Every key in one card, grouped by what you do (? toggles it, or the pause
## menu's Controls button). The game keeps running underneath.

## Sections: title, then [keys, what they do] rows.
const SECTIONS := [
	["DRIVE & FIGHT", [
		["W A S D", "drive (relative to the view in first person)"],
		["Shift", "boost"],
		["LMB / RMB", "main gun / secondary, toward the cursor"],
		["N", "swap the secondary: machine gun / mortar (lobbed, splash)"],
		["M", "lay a mine behind you (8 scrap, 10 at most)"],
		["Space", "get out of the vehicle / into an empty one"],
		["Y", "first person on foot / cockpit view in a vehicle"],
	]],
	["COMMAND YOUR UNITS", [
		["Q", "select units near you (tap again: more)"],
		["Ctrl + drag", "box select · Ctrl+click a unit"],
		["E", "move / attack at the cursor"],
		["F  H  G", "follow me · hold (buildings: deploy) · back to base"],
		["V  (Alt)", "move mode Sweep / Rush (Alt: the other one)"],
		["Ctrl+F1..F8 / F1..F8", "assign / recall a control group"],
		["Esc", "clear the selection"],
	]],
	["BUILD", [
		["1 .. 6", "build at the shown building"],
		["Tab", "switch building · X cancel · R rally point"],
		["B", "hide / show the build menu"],
		["Z  C  T  U", "Constructor: Gun Tower · Scrap Silo · Tech Center · Repair Depot"],
	]],
	["GAME", [
		["P / Esc", "pause menu (rules, tips, sound, UI scale)"],
		["F11", "game speed"],
		["L", "alert log (click an entry: ping it on the minimap)"],
		["?", "this card"],
	]],
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_theme_stylebox_override("panel", HudTheme._box(Color(0.02, 0.05, 0.03, 0.96), HudTheme.ACCENT, 12.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	column.add_child(HudTheme.label("CONTROLS  ·  ? to close", false, HudTheme.ACCENT))
	for section in SECTIONS:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		column.add_child(gap)
		column.add_child(HudTheme.label(section[0], true, HudTheme.PHOSPHOR))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(grid)
		for row in section[1]:
			var key := HudTheme.label(row[0], false, HudTheme.ACCENT)
			key.custom_minimum_size = Vector2(150, 0)
			grid.add_child(key)
			grid.add_child(HudTheme.label(row[1]))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("controls_card") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible


## The card in the HUD, or null.
static func of(tree: SceneTree) -> ControlsCard:
	for node in tree.get_nodes_in_group(&"controls_card"):
		return node as ControlsCard
	return null


func _enter_tree() -> void:
	add_to_group(&"controls_card")
