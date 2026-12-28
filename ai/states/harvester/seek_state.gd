extends AIState
## Drive to the claimed scrap piece; claim a new one when it's gone.
## Go home when full, or when there is nothing left to pick up.

## Within this distance (px) of the piece, slow down so we don't overshoot it.
const ARRIVE_SLOWDOWN_DISTANCE := 90.0
## Never slow below this fraction of full speed while arriving.
const MIN_ARRIVE_SPEED := 0.35
## Seconds without getting PROGRESS px nearer to the piece before it tries another.
const GIVE_UP_SECONDS := 8.0
const PROGRESS := 10.0

## The piece it drives to, how near it got and for how long it got no nearer.
var _piece: ScrapPickup
var _nearest := INF
var _no_progress := 0.0


func physics_update(delta: float) -> void:
	var harvester := ai as HarvesterController
	var cargo := harvester.cargo()
	if cargo.is_full():
		machine.transition_to(&"return_cargo")
		return
	var piece := harvester.scrap_target
	if not is_instance_valid(piece) or not piece.is_available_for(harvester):
		piece = harvester.claim_nearest_scrap()
	if piece == null:
		if cargo.amount > 0:
			machine.transition_to(&"return_cargo")
		else:
			_wait_at_home(harvester)
		return
	var distance := ai.unit.global_position.distance_to(piece.global_position)
	if _is_stuck(piece, distance, delta):
		harvester.skip_scrap()
		return
	var speed := clampf(distance / ARRIVE_SLOWDOWN_DISTANCE, MIN_ARRIVE_SPEED, 1.0)
	ai.move_dir = ((ai.navigate_to(piece.global_position) + ai.separation() * 0.5).limit_length(1.0)) * speed


func _is_stuck(piece: ScrapPickup, distance: float, delta: float) -> bool:
	if piece != _piece or distance < _nearest - PROGRESS:
		_piece = piece
		_nearest = distance
		_no_progress = 0.0
	_no_progress += delta
	if _no_progress < GIVE_UP_SECONDS:
		return false
	_piece = null
	return true


func _wait_at_home(harvester: HarvesterController) -> void:
	var drop := harvester.home_drop_off()
	if drop and ai.unit.global_position.distance_to(drop.global_position) > drop.radius * 1.5:
		ai.move_dir = ai.navigate_to(drop.global_position)
