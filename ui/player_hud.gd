extends CanvasLayer
## Minimal player HUD: hull, ammo, carried scrap and team scrap of the unit
## the player controls.

## Text output.
@onready var label: Label = $Label
## The player's current unit (null while dead).
var unit: Unit
## The player's team, remembered while the player is dead.
var team: Team.Id = Team.Id.BLUE


func _ready() -> void:
	EventBus.player_unit_changed.connect(_on_player_unit_changed)
	_on_player_unit_changed(get_tree().get_first_node_in_group(Unit.PLAYER_GROUP))


func _on_player_unit_changed(new_unit: Node) -> void:
	unit = new_unit as Unit
	if unit:
		team = unit.team


func _process(_delta: float) -> void:
	var economy := Economy.of(get_tree())
	var scrap := "SCRAP %d" % economy.get_scrap(team) if economy else ""
	if not is_instance_valid(unit):
		label.text = _command_line() + "\nDESTROYED — respawning…     " + scrap
		return
	var ammo_text := "AMMO %3d / %d" % [floori(unit.ammo.current), int(unit.ammo.max_ammo)] if unit.ammo else ""
	var cargo_text := ""
	if unit.cargo:
		cargo_text = "CARGO %d / %d%s" % [unit.cargo.amount, unit.cargo.capacity,
			"  (full: unload at Foundry)" if unit.cargo.is_full() else ""]
	label.text = "HULL %3d / %d     %s     %s     %s" % [
		ceili(unit.health.current), int(unit.health.max_health), ammo_text, cargo_text, scrap]
	label.text = _command_line() + "\n" + label.text


## Selection, control groups and command-mode indicator.
func _command_line() -> String:
	var selection := SelectionManager.of(get_tree())
	if selection == null:
		return ""
	var parts := ["SELECTED %d" % selection.get_selected().size()]
	for number in range(1, SelectionManager.GROUP_COUNT + 1):
		var size := selection.get_group(number).size()
		if size > 0:
			parts.append("F%d:%d" % [number, size])
	if Engine.time_scale != 1.0:
		parts.append("[SPEED x%d]" % int(Engine.time_scale))
	if Input.is_action_pressed("command_mode"):
		parts.append("[COMMAND MODE]")
	return "   ".join(parts)
