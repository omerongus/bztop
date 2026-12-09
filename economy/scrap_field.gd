@tool
class_name ScrapField
extends Node2D
## An area of scrap. It is filled with `max_pieces` at match start.
## Scrap is a FINITE resource by design: with the default regrow_interval of 0
## a field never refills, so the map runs dry and teams must fight over what's
## left and over wrecks (destroyed units drop about what they cost, see
## UnitStats.scrap_value). A positive regrow_interval is available for special
## maps or modes.

## Emitted when a property the view shows changes (editor feedback).
signal changed

## Pieces placed at match start (and the cap when regrowing is on).
@export var max_pieces := 12
## Pieces are scattered within this radius (px) of the field's centre.
@export var radius := 140.0:
	set(value):
		radius = value
		changed.emit()
## Seconds between regrown pieces. 0 = never regrows (default: scrap is finite).
@export var regrow_interval := 0.0
## Scrap value of each piece.
@export var piece_value := 5

## Pieces currently alive in this field.
var _pieces: Array[ScrapPickup] = []
## Countdown to the next regrown piece.
var _regrow_timer := 0.0


func _ready() -> void:
	WorldView.attach(self, WorldView.KIND_SCRAP_FIELD)  # first child: drawn under the pieces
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
	if NetSession.is_guest(get_tree()):
		return  # online, the host's pieces are copied (NetSync)
	var piece := ScrapPickup.new()
	piece.value = piece_value
	var spot := global_position + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius
	piece.position = to_local(Terrain.open_spot(get_tree(), spot))
	add_child(piece)
	_pieces.append(piece)
