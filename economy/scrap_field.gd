@tool
class_name ScrapField
extends Node2D
## An area of scrap. It is filled with `max_pieces` at match start.
## Scrap is a FINITE resource by design: with the default regrow_interval of 0
## a field never refills, so the map runs dry and teams must fight over what's
## left and over wrecks (destroyed units drop about what they cost, see
## UnitStats.scrap_value). A positive regrow_interval is available for special
## maps or modes.

## Pieces placed at match start (and the cap when regrowing is on).
@export var max_pieces := 12
## Pieces are scattered within this radius (px) of the field's centre.
@export var radius := 140.0
## Seconds between regrown pieces. 0 = never regrows (default: scrap is finite).
@export var regrow_interval := 0.0
## Scrap value of each piece.
@export var piece_value := 5

## Pieces currently alive in this field.
var _pieces: Array[ScrapPickup] = []
## Countdown to the next regrown piece.
var _regrow_timer := 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	for i in max_pieces:
		_grow()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or regrow_interval <= 0.0:
		return
	_pieces = _pieces.filter(func(p): return is_instance_valid(p))
	if _pieces.size() >= max_pieces:
		_regrow_timer = regrow_interval
		return
	_regrow_timer -= delta
	if _regrow_timer <= 0.0:
		_regrow_timer = regrow_interval
		_grow()


func _grow() -> void:
	var piece := ScrapPickup.new()
	piece.value = piece_value
	piece.position = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius
	add_child(piece)
	_pieces.append(piece)


func _draw() -> void:
	# Faint ground marking so fields are readable without assets.
	draw_circle(Vector2.ZERO, radius + 20.0, Color(0.6, 0.55, 0.4, 0.08))
	draw_arc(Vector2.ZERO, radius + 20.0, 0.0, TAU, 48, Color(0.6, 0.55, 0.4, 0.25), 1.5)
	if not Engine.is_editor_hint():
		var font := ThemeDB.fallback_font
		var width := font.get_string_size("SCRAP FIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2(-width * 0.5, -radius - 26.0), "SCRAP FIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.72, 0.5, 0.45))
