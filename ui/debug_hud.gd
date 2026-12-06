extends CanvasLayer
## F12 debug overlay (hidden by default). Shows tuning-relevant numbers for
## the player's unit, scrap per team, game speed and commander status.

## Game speeds cycled by the `time_scale` action (F11), for testing.
const SPEEDS: Array[float] = [1.0, 2.0, 4.0]

## Text output.
@onready var label: Label = $Label
## The player's unit being inspected.
var unit: Unit


func _ready() -> void:
	visible = false  # F12; the HUD covers the essentials
	EventBus.player_unit_changed.connect(func(u: Node): unit = u as Unit)
	unit = get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		visible = not visible
	elif event.is_action_pressed("time_scale"):
		var next := (SPEEDS.find(Engine.time_scale) + 1) % SPEEDS.size()
		Engine.time_scale = SPEEDS[next]
		EventBus.alert_raised.emit("Game speed x%d" % int(Engine.time_scale), Vector2.INF, false)


func _exit_tree() -> void:
	Engine.time_scale = 1.0  # don't leak a test speed into a restarted match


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
	lines.append("game speed x%d  [F11]" % int(Engine.time_scale))
	for node in get_tree().get_nodes_in_group(CommanderAI.GROUP):
		lines.append((node as CommanderAI).describe())
	label.text = "\n".join(lines)
