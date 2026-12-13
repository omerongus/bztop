class_name LiftPoint
extends Node2D
## The Lift Point at a sector's exit (ENDLESS move on). It opens once the
## sector's quota of waves is cleared (SiegeProfile.sector_quota) and stays
## open. A packed Foundry of the player driven into its ring starts a
## lift-off: a surge wave from the Brood and a countdown
## (SiegeProfile.lift_time). The Foundry leaving the ring, deploying or dying
## aborts it. At zero every Blue mobile unit in the ring is carried to the
## next sector (RunState.pack_up()), and the run goes one sector deeper.

## Emitted when the Lift Point opens.
signal opened
## Emitted when a lift-off starts (a packed Foundry is in the ring).
signal lift_started
## Emitted when a lift-off is aborted.
signal lift_aborted

## Group of the sector's Lift Point (see of()).
const GROUP := "lift_point"
## Ring radius (px) round the Lift Point: the Foundry must be inside it to
## start a lift-off, and every unit carried must be inside it at zero.
const RADIUS := 220.0
## Drawing layer (z index): over the fog, so the ring stays readable.
const LAYER := 5
## Alpha of the dashed ring while the Lift Point is closed (0..1).
const CLOSED_ALPHA := 0.35
## Width (px) of the dashed ring while closed, and while open or lifting.
const CLOSED_WIDTH := 2.0
const RING_WIDTH := 3.0
## Width (px) of the lift-off progress arc.
const PROGRESS_WIDTH := 6.0
## Segments of the dashed ring; every other one is drawn.
const DASHES := 48
## Line segments drawn per dash and for the whole progress arc.
const DASH_POINTS := 4
const ARC_POINTS := 64

## Seconds left to lift-off; below 0 the Lift Point is not lifting.
var countdown := -1.0
## Whether the Lift Point is open (it stays open once it is).
var is_open := false
## The Foundry that started the lift-off (valid while lifting).
var _foundry: Foundry
## Seconds the current lift-off was given (SiegeProfile.lift_time), for the arc.
var _lift_total := 0.0
## Whether the lift-off has run (it runs once per sector).
var _done := false


## The sector's Lift Point, or null when there is none.
static func of(tree: SceneTree) -> LiftPoint:
	return tree.get_first_node_in_group(GROUP) as LiftPoint if tree else null


## Top bar text for `lift`: "" when there is none or it is closed,
## "LIFT OPEN" when open, and "LIFT-OFF <n> s" while lifting off (n seconds
## left, rounded up).
static func lift_label(lift: LiftPoint) -> String:
	if lift == null or not lift.is_open:
		return ""
	if lift.countdown < 0.0:
		return "LIFT OPEN"
	return "LIFT-OFF %d s" % ceili(lift.countdown)


func _ready() -> void:
	add_to_group(GROUP)
	z_index = LAYER


func _physics_process(delta: float) -> void:
	var tree := get_tree()
	if _done or NetSession.is_guest(tree) or RunState.current == null:
		return
	var match_controller := MatchController.of(tree)
	if match_controller and match_controller.is_over:
		return
	var siege := SiegeDirector.of(tree)
	if siege == null:
		return
	if not is_open:
		if RunState.current.sector_waves >= siege.profile.sector_quota:
			_open(tree)
	elif countdown < 0.0:
		_try_start(tree, siege)
	else:
		_run_lift(tree, delta)


## Opens the Lift Point and tells the player where it is, seen from the
## player's nearest Foundry.
func _open(tree: SceneTree) -> void:
	is_open = true
	queue_redraw()
	opened.emit()
	var foundry := Foundry.nearest(tree, Visibility.player_team(tree), global_position)
	var compass := AlertMonitor.compass(global_position - foundry.global_position) if foundry else "exit"
	EventBus.alert_raised.emit("Lift Point open (%s): drive your packed Foundry into the ring to move on. Structures stay behind." % compass, global_position, false)


## Starts a lift-off when a packed Foundry of the player is in the ring: the
## countdown runs and the Brood answer with a surge wave.
func _try_start(tree: SceneTree, siege: SiegeDirector) -> void:
	var foundry := _packed_foundry_in_ring(tree)
	if foundry == null:
		return
	_foundry = foundry
	_lift_total = siege.profile.lift_time
	countdown = _lift_total
	lift_started.emit()
	siege.surge()
	EventBus.alert_raised.emit("Lift-off in %d s: hold the ring!" % ceili(countdown), global_position, true)
	queue_redraw()


## The first packed Foundry of the player inside the ring, or null.
func _packed_foundry_in_ring(tree: SceneTree) -> Foundry:
	var team := Visibility.player_team(tree)
	for node in tree.get_nodes_in_group(Foundry.FOUNDRY_GROUP):
		var foundry := node as Foundry
		if foundry and foundry.team == team and foundry.mode == MobileBuilding.Mode.PACKED \
				and not foundry.health.is_dead \
				and foundry.global_position.distance_to(global_position) <= RADIUS:
			return foundry
	return null


## Counts a lift-off down. It aborts when the Foundry leaves the ring, deploys
## or dies. At zero the ring's units are carried to the next sector.
func _run_lift(tree: SceneTree, delta: float) -> void:
	if not _foundry_in_ring():
		countdown = -1.0
		lift_aborted.emit()
		EventBus.alert_raised.emit("Lift-off aborted: the Foundry left the ring.", global_position, true)
		queue_redraw()
		return
	countdown -= delta
	queue_redraw()
	if countdown > 0.0:
		return
	countdown = 0.0
	_done = true
	RunState.current.pack_up(tree, Visibility.player_team(tree), global_position, RADIUS)
	RunState.current.next_sector.call_deferred(tree)


## Whether the Foundry that started the lift-off is still packed, alive and
## inside the ring.
func _foundry_in_ring() -> bool:
	return is_instance_valid(_foundry) and not _foundry.health.is_dead \
		and _foundry.mode == MobileBuilding.Mode.PACKED \
		and _foundry.global_position.distance_to(global_position) <= RADIUS


func _draw() -> void:
	var color := HudTheme.DIM_COLOR
	color.a = CLOSED_ALPHA
	var width := CLOSED_WIDTH
	if is_open:
		color = HudTheme.ACCENT
		width = RING_WIDTH
	if countdown >= 0.0:
		color = HudTheme.PHOSPHOR
		width = RING_WIDTH
	_dashed_ring(color, width)
	if countdown >= 0.0 and _lift_total > 0.0:
		var progress := 1.0 - countdown / _lift_total
		if progress > 0.0:
			draw_arc(Vector2.ZERO, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * progress,
				ARC_POINTS, HudTheme.PHOSPHOR, PROGRESS_WIDTH)


## The ring drawn as dashes: every other one of DASHES segments.
func _dashed_ring(color: Color, width: float) -> void:
	for i in DASHES:
		if i % 2 == 0:
			draw_arc(Vector2.ZERO, RADIUS, TAU * i / DASHES, TAU * (i + 1) / DASHES,
				DASH_POINTS, color, width)
