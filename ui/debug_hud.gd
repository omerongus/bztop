extends CanvasLayer
## F12 debug overlay. Shows tuning-relevant numbers for the player's unit.

## Text output.
@onready var label: Label = $Label
## The player's unit being inspected.
var unit: Unit


func _ready() -> void:
	EventBus.player_unit_changed.connect(func(u: Node): unit = u as Unit)
	unit = get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		visible = not visible


func _process(_delta: float) -> void:
	if not visible:
		return
	var lines := ["FPS %d" % Engine.get_frames_per_second()]
	if is_instance_valid(unit):
		lines.append("speed %.0f / %.0f px/s" % [unit.velocity.length(), unit.stats.max_speed])
		lines.append("velocity %s" % unit.velocity.round())
		lines.append("boost %s" % (unit.controller.boost if unit.controller else false))
	lines.append("projectiles %d" % get_tree().get_first_node_in_group(SpawnLayers.PROJECTILES).get_child_count())
	var economy := Economy.of(get_tree())
	if economy:
		lines.append("scrap  blue %d   red %d" % [economy.get_scrap(Team.Id.BLUE), economy.get_scrap(Team.Id.RED)])
	lines.append("scrap pieces on map %d" % get_tree().get_node_count_in_group(ScrapPickup.GROUP))
	label.text = "\n".join(lines)
