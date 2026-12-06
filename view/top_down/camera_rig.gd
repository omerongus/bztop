class_name CameraRig
extends Camera2D
## Top-down view camera (owned by TopDownView). Follows the player's unit
## with smoothing, looks ahead toward the mouse cursor, and shakes on request
## (EventBus.camera_shake_requested).

## How quickly the camera catches up with its target. Higher = snappier.
@export var follow_speed := 8.0
## How far the view shifts toward the cursor, as a fraction of the cursor's
## distance from the screen centre. 0 = always centred on the tank.
@export_range(0.0, 0.9) var look_ahead := 0.35
## Maximum look-ahead shift in px.
@export var max_look_ahead := 260.0
## Zoom while the player is in a vehicle, and on foot (closer: a pilot is
## small and slow; a first-person view will replace this framing later).
@export var vehicle_zoom := 1.0
@export var on_foot_zoom := 1.6
## How quickly the zoom changes when the player gets in or out.
@export var zoom_speed := 3.0
@export_group("Shake")
## Strongest allowed shake, in px.
@export var max_shake := 20.0
## How fast the shake fades, in px per second.
@export var shake_decay := 60.0
## Shakes further than this (px) from the camera are ignored; closer ones scale linearly.
@export var shake_falloff_distance := 1200.0

## Node followed by the camera (the player's unit).
var target: Node2D
## Current shake amplitude in px, decaying over time.
var _shake := 0.0


func _ready() -> void:
	EventBus.player_unit_changed.connect(_on_player_unit_changed)
	EventBus.camera_shake_requested.connect(_on_shake_requested)
	var existing := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Node2D
	if existing:
		_on_player_unit_changed(existing)


func _on_player_unit_changed(unit: Node) -> void:
	var snap := not is_instance_valid(target)
	target = unit as Node2D
	if snap and target:
		global_position = target.global_position


func _on_shake_requested(strength: float, origin: Vector2) -> void:
	var falloff := clampf(1.0 - global_position.distance_to(origin) / shake_falloff_distance, 0.0, 1.0)
	_shake = minf(maxf(_shake, strength * falloff), max_shake)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, shake_decay * delta)
	offset = Vector2.from_angle(randf() * TAU) * _shake if _shake > 0.0 else Vector2.ZERO
	if not is_instance_valid(target):
		return  # hold position while the player is dead
	var on_foot := target is Unit and (target as Unit).stats.on_foot
	var want := Vector2.ONE * (on_foot_zoom if on_foot else vehicle_zoom)
	zoom = zoom.lerp(want, 1.0 - exp(-zoom_speed * delta))
	# Cursor offset from screen centre, converted to world units. Using screen
	# space avoids a feedback loop with the camera's own position.
	var screen_offset := get_viewport().get_mouse_position() - get_viewport_rect().size * 0.5
	var world_offset := (screen_offset / zoom * look_ahead).limit_length(max_look_ahead)
	var desired := target.global_position + world_offset
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))
