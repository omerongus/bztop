extends CanvasLayer
## Minimal player HUD: hull, ammo and team scrap of the unit the player controls.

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
		label.text = "DESTROYED — respawning…     " + scrap
		return
	var ammo := "AMMO %3d / %d" % [floori(unit.ammo.current), int(unit.ammo.max_ammo)] if unit.ammo else ""
	label.text = "HULL %3d / %d     %s     %s" % [
		ceili(unit.health.current), int(unit.health.max_health), ammo, scrap]
