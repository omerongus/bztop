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
## Share of its hull (0..1) under which a lifting Foundry raises an alert.
const LOW_HULL := 0.4
## Seconds left to lift-off; below 0 the Lift Point is not lifting.
var countdown := -1.0
## Whether the Lift Point is open (it stays open once it is).
var is_open := false
## The Foundry that started the lift-off (valid while lifting).
var _foundry: Foundry
## Seconds the current lift-off was given (SiegeProfile.lift_time).
var _lift_total := 0.0
## Whether the low-hull warning was given during this lift-off.
var _warned := false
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


## The Foundry lifting off, or null when there is no lift-off.
func lifting_foundry() -> Foundry:
	return _foundry if countdown >= 0.0 and is_instance_valid(_foundry) else null


## Share of the lift-off done (0..1); 0 when not lifting.
func progress() -> float:
	if countdown < 0.0 or _lift_total <= 0.0:
		return 0.0
	return clampf(1.0 - countdown / _lift_total, 0.0, 1.0)


func _ready() -> void:
	add_to_group(GROUP)
	WorldView.attach(self, WorldView.KIND_LIFT_POINT)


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


## Seconds the current lift-off was given (0 when not lifting).
func lift_total() -> float:
	return _lift_total


## Online co-op guest: copies the host's Lift Point (see NetSync.receive_run).
## While lifting, the guest's Lift Point uses the nearest Blue Foundry as the
## lifting one, so LiftPointVisual draws the countdown over it too.
func mirror(p_open: bool, p_countdown: float, p_total: float) -> void:
	is_open = p_open
	countdown = p_countdown
	_lift_total = p_total
	if countdown < 0.0:
		_foundry = null
	elif not is_instance_valid(_foundry):
		_foundry = Foundry.nearest(get_tree(), Team.Id.BLUE, global_position)


## Opens the Lift Point and tells the player where it is, seen from the
## player's nearest Foundry.
func _open(tree: SceneTree) -> void:
	is_open = true
	opened.emit()
	var foundry := Foundry.nearest(tree, Visibility.player_team(tree), global_position)
	var compass := AlertMonitor.compass(global_position - foundry.global_position) if foundry else "exit"
	NetSync.alert_team(tree, "Lift Point open (%s): drive your packed Foundry into the ring to move on, or stay: from now on waves count double toward upgrades, with a 4th card." % compass, global_position, false)


## Starts a lift-off when a packed Foundry of the player is in the ring: the
## countdown runs and the Brood answer with a surge wave.
func _try_start(tree: SceneTree, siege: SiegeDirector) -> void:
	var foundry := _packed_foundry_in_ring(tree)
	if foundry == null:
		return
	_foundry = foundry
	_lift_total = siege.profile.lift_time
	countdown = _lift_total
	_warned = false
	lift_started.emit()
	siege.surge()
	NetSync.alert_team(tree, "Lift-off in %d s: keep the packed Foundry in the ring. Units outside it stay behind." % ceili(countdown), global_position, true)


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
		NetSync.alert_team(tree, "Lift-off aborted: the Foundry left the ring.", global_position, true)
		return
	countdown -= delta
	var health := _foundry.health
	if not _warned and health.current < health.max_health * LOW_HULL:
		_warned = true
		NetSync.alert_team(tree, "Foundry hull under %d%%: it is the whole run!" % roundi(LOW_HULL * 100.0), _foundry.global_position, true)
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
