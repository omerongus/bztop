extends CanvasLayer
## F3 debug overlay. Shows tuning-relevant numbers for the watched unit.

@export var unit_path: NodePath

@onready var label: Label = $Label
var unit: Unit


func _ready() -> void:
	unit = get_node_or_null(unit_path) as Unit


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		visible = not visible


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(unit):
		return
	label.text = "FPS %d\nspeed %.0f / %.0f px/s\nvelocity %s\nboost %s" % [
		Engine.get_frames_per_second(),
		unit.velocity.length(),
		unit.stats.max_speed,
		unit.velocity.round(),
		unit.controller.boost if unit.controller else false,
	]
