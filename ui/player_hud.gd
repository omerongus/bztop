extends CanvasLayer
## Minimal player HUD: hull and ammo of the unit the player controls.

## Text output.
@onready var label: Label = $Label
## The player's current unit (null while dead).
var unit: Unit


func _ready() -> void:
	EventBus.player_unit_changed.connect(func(u: Node): unit = u as Unit)
	unit = get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit


func _process(_delta: float) -> void:
	if not is_instance_valid(unit):
		label.text = "DESTROYED — respawning…"
		return
	label.text = "HULL %3d / %d     AMMO %3d / %d" % [
		ceili(unit.health.current), int(unit.health.max_health),
		floori(unit.ammo.current), int(unit.ammo.max_ammo),
	]
