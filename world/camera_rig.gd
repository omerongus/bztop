extends Camera2D
## Follows a target with smoothing and looks ahead toward the mouse cursor so
## the player sees more of where they are aiming.

@export var target_path: NodePath
@export var follow_speed := 8.0          ## higher = snappier follow
@export_range(0.0, 0.9) var look_ahead := 0.35  ## fraction of cursor offset
@export var max_look_ahead := 260.0      ## px (world units)

var target: Node2D


func _ready() -> void:
	target = get_node_or_null(target_path)
	if target:
		global_position = target.global_position


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	# Cursor offset from screen centre, converted to world units. Using screen
	# space avoids a feedback loop with the camera's own position.
	var screen_offset := get_viewport().get_mouse_position() - get_viewport_rect().size * 0.5
	var world_offset := (screen_offset / zoom * look_ahead).limit_length(max_look_ahead)
	var desired := target.global_position + world_offset
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))
