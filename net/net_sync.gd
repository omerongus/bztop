class_name NetSync
extends Node
## The online match (MatchSystems adds it when NetSession.is_online). The
## host's game runs the whole match; the guest's game shows copies of it and
## sends its player's input.
## Host: tells the guest about every unit, scrap piece and mine when it
## appears and disappears (net_spawn / net_remove), sends their state
## SNAPSHOT_RATE times a second (net_snapshot), and passes on shots, effects,
## camera shakes and the guest's alerts. The guest's tank spawns at the map's
## guest spawn (see _guest_spawn), driven by the guest's input
## (NetPlayerController). In a versus match Red's AI commander is removed; in
## co-op Red is the Brood and keeps its AI. The host waits, paused, for the
## guest's map.
## Guest: drops what the map spawns by itself and builds copies instead.
## Copies don't simulate (see NetSession.is_guest() in Unit, Projectile,
## Mine...): they glide to the host's state. Your own body gets a
## NetGuestController, which reads your input and sends it to the host.

## Group of the NetSync (see of()).
const GROUP := "net_sync"
## Snapshots per second.
const SNAPSHOT_RATE := 20.0
## Run messages per second, online co-op only (see _run_data).
const RUN_RATE := 4.0
## Values in a run message (see _run_data and receive_run).
const RUN_VALUES := 12
## Values per unit in a snapshot: id, x, y, hull turn, turret turn, health,
## team, disguise team, crewed (0/1), cargo, building mode, mode progress,
## takes orders (0/1).
const STRIDE := 13
## Map node of the guest's Respawner in a versus match (disabled offline).
const VERSUS_GUEST_SPAWN := "Spawns/RedPlayerSpawn"
## Map node of the guest's Respawner in co-op (disabled offline).
const COOP_GUEST_SPAWN := "Spawns/GuestPlayerSpawn"
## Seconds the "other player left" alert shows before the main menu.
const LEAVE_DELAY := 3.0
## Co-op pings: least seconds between two of one player, and seconds each one
## stays drawn on the ground (CommandOverlayVisual).
const PING_COOLDOWN := 0.7
const PING_TIME := 5.0
## What a net_spawn creates.
enum Kind { UNIT, SCRAP, MINE }
## Orders the guest sends (see _order_data).
enum OrderKind { MOVE, ATTACK, FOLLOW, HOLD, RETURN, BUILD }

## Guest: seconds until your tank respawns (from the host).
var respawn_time := 0.0
var _session: NetSession
var _host := false
## Host: the guest's map is loaded, so the match runs and is sent.
var _guest_ready := false
## Co-op: the last pings of both players: [{at: Vector2, age: float (s)}].
var pings: Array[Dictionary] = []
## Co-op: seconds until this player may ping again.
var _ping_wait := 0.0
## Guest: the host's id of the host's body, or -1 while it has none.
var _partner_id := -1
## Host: seconds to the next snapshot.
var _timer := 0.0
## Host, co-op: seconds to the next run message.
var _run_timer := 0.0
## Host: next id to give a node.
var _next_id := 1
## Host: ids the guest has a copy of (id -> node).
var _sent := {}
## Host: ids of units destroyed since the last snapshot.
var _died := {}
## Guest: id -> copy.
var _copies := {}


static func of(tree: SceneTree) -> NetSync:
	return tree.get_first_node_in_group(GROUP) as NetSync if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_session = NetSession.of(get_tree())
	_host = _session.is_host()
	_session.disconnected.connect(_on_disconnected)
	_setup_map.call_deferred()


func _setup_map() -> void:
	var scene := get_tree().current_scene
	for commander in scene.find_children("*", "CommanderAI", true, false):
		# In a versus match Red is a human; the guest runs no AI at all.
		if not _host or (_session.mode == NetSession.Mode.VERSUS
				and (commander as CommanderAI).team == Team.Id.RED):
			commander.queue_free()
	if _host:
		EventBus.pilot_changed.connect(_watch_guest_body)  # before the guest's body spawns
		var guest_spawn := _guest_spawn()
		if guest_spawn:
			guest_spawn.spawn()
		EventBus.unit_destroyed.connect(_on_unit_destroyed)
		EventBus.camera_shake_requested.connect(_on_shake)
		get_tree().paused = true  # until the guest's map is loaded
		EventBus.alert_raised.emit("Waiting for the other player...", Vector2.INF, false)
		if _session.guest_ready_early:
			receive_ready()
	else:
		for group in [Unit.ALL_GROUP, ScrapPickup.GROUP, Mine.GROUP]:
			for node in get_tree().get_nodes_in_group(group):
				node.queue_free()  # the host's copies replace them
		_session.net_ready.rpc_id(NetSession.HOST_ID)


## The map node of the guest's Respawner for the match's mode, or null.
func _guest_spawn() -> Respawner:
	var path := VERSUS_GUEST_SPAWN if _session.mode == NetSession.Mode.VERSUS \
		else COOP_GUEST_SPAWN
	return get_tree().current_scene.get_node_or_null(path) as Respawner


func _process(delta: float) -> void:
	_ping_wait -= delta
	for entry in pings:
		entry.age += delta
	pings.assign(pings.filter(func(entry) -> bool: return entry.age < PING_TIME))


## The other player's body in a co-op match, or null.
func partner() -> Unit:
	if _session == null or _session.mode != NetSession.Mode.COOP:
		return null
	if _host:
		return _remote_pilot()
	var node = _copies.get(_partner_id)
	return node if is_instance_valid(node) and node is Unit else null


## The ping key (co-op): marks the ground under the mouse, or the place under
## it on the tactical map, for both players.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ping") or event.is_echo() or _ping_wait > 0.0 \
			or _session.mode != NetSession.Mode.COOP or _session.state != NetSession.State.CONNECTED:
		return
	get_viewport().set_input_as_handled()
	_ping_wait = PING_COOLDOWN
	var at := Minimap.world_under_mouse(get_tree())
	if not at.is_finite():
		at = WorldView.mouse_on_ground(get_tree().current_scene as Node2D)
	_session.net_ping.rpc(at)
	_show_ping(at)


## The partner pinged `at`.
func receive_ping(at: Vector2) -> void:
	if at.is_finite() and _session.mode == NetSession.Mode.COOP:
		_show_ping(at)
		EventBus.alert_raised.emit("Partner's ping", at, false)


func _show_ping(at: Vector2) -> void:
	pings.append({at = at, age = 0.0})
	Minimap.ping_at(get_tree(), at, false)


func _physics_process(delta: float) -> void:
	if not _host or not _guest_ready:
		return
	if _session.mode == NetSession.Mode.COOP:
		_run_timer -= delta
		if _run_timer <= 0.0:
			_run_timer = 1.0 / RUN_RATE
			var data := _run_data()
			if not data.is_empty():
				_session.net_run.rpc(data)
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 1.0 / SNAPSHOT_RATE
	_send_snapshot()


## For tests (NetAutoconnect): what this game sees.
func debug_status() -> Dictionary:
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	return {host = _host, guest_ready = _guest_ready, copies = _copies.size(), sent = _sent.size(),
		units = get_tree().get_nodes_in_group(Unit.ALL_GROUP).size(),
		body = [body.global_position.x, body.global_position.y, body.health.current, body.team] if body else []}


# --- Host ---

## The guest's map is loaded: the match starts.
func receive_ready() -> void:
	_session.guest_ready_early = false
	_guest_ready = true
	get_tree().paused = false


## The guest's input for its body this frame.
func receive_intent(move: Vector2, aim: Vector2, flags: int) -> void:
	var pilot := _remote_pilot()
	if pilot == null:
		return
	var controller := pilot.controller
	controller.move_dir = move.limit_length(1.0)
	controller.aim_point = aim
	controller.boost = flags & 1 != 0
	controller.fire_primary = flags & 2 != 0
	controller.fire_secondary = flags & 4 != 0


## A one-off action of the guest (PlayerController.ACTIONS).
func receive_action(action: StringName) -> void:
	var pilot := _remote_pilot()
	if pilot and PlayerController.ACTIONS.has(action):
		(pilot.controller as PlayerController).act(action)


## Shows an alert about the shared run (waves, Lift Point, upgrades) to this
## player and, on the host of an online co-op match, to the guest too. Not for
## an alert about one player's own tank.
static func alert_team(tree: SceneTree, text: String, at: Vector2, urgent: bool) -> void:
	EventBus.alert_raised.emit(text, at, urgent)
	var sync := of(tree)
	if sync and sync._session and sync._session.mode == NetSession.Mode.COOP:
		sync.tell_guest(text, at, urgent)


## Passes a WorldView effect on to the guest.
func forward_effect(kind: StringName, at: Vector2, params: Dictionary) -> void:
	if _host and _guest_ready:
		_session.net_effect.rpc(kind, at, params)


## Passes a shot on to the guest (it flies a harmless copy, see Projectile).
func forward_shot(weapon: WeaponComponent, projectile: Projectile) -> void:
	if not _host or not _guest_ready or weapon.data == null:
		return
	var shooter_id := int(projectile.shooter.get_meta(&"net_id", -1)) if is_instance_valid(projectile.shooter) else -1
	_session.net_shot.rpc([weapon.data.resource_path, projectile.team, projectile.global_position,
		projectile.direction, projectile.max_range, shooter_id, 0 if weapon.name == "PrimaryWeapon" else 1,
		projectile.climb])


## Shows `text` to the guest (alerts for the Red player, see PlayerController.tell).
func tell_guest(text: String, at: Vector2, urgent: bool) -> void:
	if _host and _guest_ready:
		_session.net_alert.rpc(text, at, urgent)


func _on_shake(strength: float, origin: Vector2) -> void:
	if _guest_ready:
		_session.net_shake.rpc(strength, origin)


func _on_unit_destroyed(unit: Node) -> void:
	if unit.has_meta(&"net_id"):
		_died[unit.get_meta(&"net_id")] = true
	if _session.mode == NetSession.Mode.COOP:
		_tell_partner_down(unit as Unit)


## Co-op: tells each player when the other one's pilot dies, and when a new
## tank comes.
func _tell_partner_down(body: Unit) -> void:
	var player := body.controller as PlayerController if body else null
	if player == null:
		return  # a vehicle whose pilot ejected, or an AI unit
	if player.is_local():
		var own := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
		tell_guest(partner_down_text(own), body.global_position, true)
	else:
		EventBus.alert_raised.emit(partner_down_text(_guest_spawn()), body.global_position, true)


static func partner_down_text(respawner: Respawner) -> String:
	return "Partner down: new tank in %d s" % ceili(respawner.respawn_delay if respawner else 0.0)


## Host: follows the guest's body to show the guest where hits come from (its
## copies don't know).
func _watch_guest_body(node: Node) -> void:
	var body := node as Unit
	if body == null or not body.controller is NetPlayerController:
		return
	var tell := _tell_guest_hit.bind(body)
	if not body.health.damaged.is_connected(tell):
		body.health.damaged.connect(tell)


func _tell_guest_hit(_amount: float, source: Node, body: Unit) -> void:
	if _guest_ready and is_instance_valid(source) and source is Node2D and source != body \
			and body.controller is NetPlayerController:
		_session.net_hit.rpc((source as Node2D).global_position)


## The unit the guest drives (a NetPlayerController drives it), or null.
func _remote_pilot() -> Unit:
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.controller is NetPlayerController and not unit.is_queued_for_deletion():
			return unit
	return null


func _id_of(node: Node) -> int:
	if not node.has_meta(&"net_id"):
		node.set_meta(&"net_id", _next_id)
		_next_id += 1
	return node.get_meta(&"net_id")


func _send_snapshot() -> void:
	var now := {}
	for group in [Unit.ALL_GROUP, ScrapPickup.GROUP, Mine.GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			if not node.is_queued_for_deletion():
				now[_id_of(node)] = node
	for id in _sent.keys():
		if not now.has(id):
			_session.net_remove.rpc(id, _died.has(id))
			_sent.erase(id)
	_died.clear()
	var units := PackedFloat32Array()
	for id in now:
		var node: Node = now[id]
		if not _sent.has(id):
			_sent[id] = node
			_session.net_spawn.rpc(id, _kind_of(node), _spawn_data(node))
		if node is Unit:
			units.append_array(_unit_state(id, node))
	_session.net_snapshot.rpc(units, _scores(), _you())


## The run's state for the guest (co-op only, see receive_run): [waves sent,
## waves cleared, sector waves, kills, siege wave, siege countdown (s), lift
## open, lift countdown (s), lift total (s), offer, upgrades, picker], or [] when a
## part of the run is missing.
func _run_data() -> Array:
	var run := RunState.current
	var siege := SiegeDirector.of(get_tree())
	var lift := LiftPoint.of(get_tree())
	if run == null or siege == null or lift == null:
		return []
	return [run.waves_sent, run.waves_cleared, run.sector_waves, run.kills,
		siege.wave, siege.countdown, lift.is_open, lift.countdown,
		lift.lift_total(), run.offer, run.upgrades, run.picker]


## Scrap and match stats: [0, scrap Blue, scrap Red, built Blue, built Red,
## lost Blue, lost Red, gathered Blue, gathered Red, spent Blue, spent Red].
func _scores() -> PackedInt32Array:
	var economy := Economy.of(get_tree())
	var match_controller := MatchController.of(get_tree())
	if economy == null or match_controller == null:
		return PackedInt32Array()
	var b := Team.Id.BLUE
	var r := Team.Id.RED
	return PackedInt32Array([0, economy.get_scrap(b), economy.get_scrap(r),
		match_controller.built.get(b, 0), match_controller.built.get(r, 0),
		match_controller.losses_of(b), match_controller.losses_of(r),
		economy.gathered.get(b, 0), economy.gathered.get(r, 0), economy.spent.get(b, 0), economy.spent.get(r, 0)])


func _kind_of(node: Node) -> Kind:
	if node is Unit:
		return Kind.UNIT
	if node is Mine:
		return Kind.MINE
	return Kind.SCRAP


func _spawn_data(node: Node) -> Array:
	if node is Unit:
		var unit := node as Unit
		return [unit.scene_file_path, unit.team, unit.global_position, unit.hull.rotation]
	if node is Mine:
		return [(node as Mine).global_position, (node as Mine).team]
	return [(node as ScrapPickup).global_position, (node as ScrapPickup).value]


func _unit_state(id: int, unit: Unit) -> PackedFloat32Array:
	var building := unit as MobileBuilding
	return PackedFloat32Array([id, unit.global_position.x, unit.global_position.y, unit.hull.rotation,
		unit.turret.rotation, unit.health.current, unit.team, unit.disguise_team,
		1.0 if unit.controller else 0.0, unit.cargo.amount if unit.cargo else 0,
		building.mode if building else 0, building.mode_progress if building else 0.0,
		1.0 if unit.controller is UnitAIController and (unit.controller as UnitAIController).accepts_orders() else 0.0])


## The guest's body and base: [id, ammo, primary reload, secondary reload,
## secondary weapon path, respawn seconds, _base(), the host's body].
func _you() -> Array:
	var pilot := _remote_pilot()
	var own := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var own_id := _id_of(own) if own else -1
	if pilot == null:
		var respawner := _guest_spawn()
		return [-1, 0.0, 0.0, 0.0, "", respawner.time_left() if respawner else 0.0, _base(), own_id]
	return [_id_of(pilot), pilot.ammo.current if pilot.ammo else 0.0,
		pilot.primary.cooldown if pilot.primary else 0.0,
		pilot.secondary.cooldown if pilot.secondary else 0.0,
		pilot.secondary.data.resource_path if pilot.secondary and pilot.secondary.data else "", 0.0, _base(), own_id]


## The guest's buildings: [[id, queued item paths, progress, rally offset], ...].
func _base() -> Array:
	var result := []
	for building in MobileBuilding.of_team_all(get_tree(), _session.guest_team()):
		var paths := PackedStringArray()
		for item in building.production.items:
			paths.append(item.resource_path)
		result.append([_id_of(building), paths, building.production.progress, building.rally_offset])
	return result


## A unit order from the guest (see send_order).
func receive_order(id: int, data: Array) -> void:
	var unit := _guest_unit(id)
	if unit == null or data.is_empty():
		return
	var ai := unit.controller as UnitAIController
	if ai == null or not ai.accepts_orders():
		return
	var order := _make_order(data)
	if order == null:
		return
	ai.give_order(order)
	var constructor := ai as ConstructorController
	if order is BuildOrder and constructor and constructor.job != (order as BuildOrder).item:
		tell_guest("Can't build here: " + constructor.last_error, Vector2.INF, true)


## A build menu action of the guest on one of its buildings (see send_base):
## build (item index), cancel (queue index), rally (point).
func receive_base(id: int, op: StringName, arg: Variant) -> void:
	var building := _guest_unit(id) as MobileBuilding
	if building == null:
		return
	match op:
		&"build":
			if not building.build(int(arg)):
				tell_guest(BuildPanel.build_error(building, int(arg)), Vector2.INF, true)
		&"cancel":
			building.cancel_build(int(arg))
		&"rally":
			if arg is Vector2:
				building.set_rally_point(arg)


## Host: the guest picked upgrade `path` from the offer. A pick the host has
## already made (the offer moved on) is dropped.
func receive_pick(path: String) -> void:
	var run := RunState.current
	if run == null or not run.may_pick(true):
		return  # not the guest's turn (RunState.take_turns)
	var index := run.offer.find(path)
	if index < 0:
		return
	var upgrade := run.pick(index)
	if upgrade != null:
		alert_team(get_tree(), "%s fitted (partner's pick)." % upgrade.display_name,
			Vector2.INF, false)


## The guest's unit with net id `id`, or null (gone, or not the guest's).
func _guest_unit(id: int) -> Unit:
	var node = _sent.get(id)
	if not is_instance_valid(node) or not node is Unit:
		return null
	var unit := node as Unit
	return unit if unit.team == _session.guest_team() and not unit.is_queued_for_deletion() else null


## The Order described by `data` (see _order_data), or null.
func _make_order(data: Array) -> Order:
	match int(data[0]):
		OrderKind.MOVE:
			return MoveOrder.new(data[1], int(data[2]) as MoveMode.Id)
		OrderKind.ATTACK:
			var target = _sent.get(int(data[1]))
			return AttackOrder.new(target) if is_instance_valid(target) else null
		OrderKind.FOLLOW:
			var leader = _sent.get(int(data[1]))
			return FollowOrder.new(leader, data[2]) if is_instance_valid(leader) else null
		OrderKind.HOLD:
			return HoldOrder.new()
		OrderKind.RETURN:
			return ReturnOrder.new()
		OrderKind.BUILD:
			var path := str(data[1])
			var item := load(path) as BuildableData if path.begins_with("res://") else null
			return BuildOrder.new(item, data[2]) if item else null
	return null


# --- Guest ---

## Sends this frame's input for your body to the host (NetGuestController).
func send_intent(controller: Controller) -> void:
	if _session.state != NetSession.State.CONNECTED:
		return  # the other player left
	var flags := (1 if controller.boost else 0) | (2 if controller.fire_primary else 0) | (4 if controller.fire_secondary else 0)
	_session.net_intent.rpc_id(NetSession.HOST_ID, controller.move_dir, controller.aim_point, flags)


## Asks the host to do a one-off action with your body (PlayerController.ACTIONS).
func send_action(action: StringName) -> void:
	if _session.state == NetSession.State.CONNECTED:
		_session.net_action.rpc_id(NetSession.HOST_ID, action)


## Sends `order` for your unit `unit` to the host (CommandInput on the guest).
func send_order(unit: Unit, order: Order) -> void:
	var data := _order_data(order)
	if not data.is_empty() and _session.state == NetSession.State.CONNECTED:
		_session.net_order.rpc_id(NetSession.HOST_ID, _net_id(unit), data)


## Sends a build menu action for your building to the host (see receive_base).
func send_base(building: MobileBuilding, op: StringName, arg: Variant) -> void:
	if _session.state == NetSession.State.CONNECTED:
		_session.net_base.rpc_id(NetSession.HOST_ID, _net_id(building), op, arg)


## Guest: asks the host to fit upgrade `path` of the offer (see receive_pick).
func send_pick(path: String) -> void:
	if _session.state == NetSession.State.CONNECTED:
		_session.net_pick.rpc_id(NetSession.HOST_ID, path)


## The host's id of a copy, or -1.
func _net_id(node: Node) -> int:
	return int(node.get_meta(&"net_id", -1)) if is_instance_valid(node) else -1


## [OrderKind, ...] for `order`, or [] if it can't be sent.
func _order_data(order: Order) -> Array:
	if order is MoveOrder:
		return [OrderKind.MOVE, (order as MoveOrder).destination, (order as MoveOrder).mode]
	if order is AttackOrder:
		return [OrderKind.ATTACK, _net_id((order as AttackOrder).target)]
	if order is FollowOrder:
		return [OrderKind.FOLLOW, _net_id((order as FollowOrder).leader), (order as FollowOrder).offset]
	if order is HoldOrder:
		return [OrderKind.HOLD]
	if order is ReturnOrder:
		return [OrderKind.RETURN]
	if order is BuildOrder and (order as BuildOrder).item:
		return [OrderKind.BUILD, (order as BuildOrder).item.resource_path, (order as BuildOrder).site]
	return []


func receive_spawn(id: int, kind: int, data: Array) -> void:
	if _copies.has(id):
		return
	var node: Node2D
	match kind:
		Kind.UNIT:
			var scene := load(data[0]) as PackedScene
			if scene == null:
				return
			var unit := UnitFactory.spawn(scene, data[1], data[2], SpawnLayers.units(get_tree()))
			unit.net_position = data[2]
			unit.net_hull = data[3]
			unit.hull.rotation = data[3]
			node = unit
		Kind.MINE:
			var mine := Mine.new()
			mine.team = data[1]
			mine.position = data[0]
			SpawnLayers.units(get_tree()).add_child(mine)
			node = mine
		Kind.SCRAP:
			var piece := ScrapPickup.new()
			piece.value = data[1]
			piece.position = data[0]
			SpawnLayers.projectiles(get_tree()).add_child(piece)
			node = piece
	if node:
		node.set_meta(&"net_id", id)  # so orders can name it (_net_id)
		_copies[id] = node


func receive_remove(id: int, died: bool) -> void:
	var node = _copies.get(id)
	_copies.erase(id)
	if not is_instance_valid(node):
		return
	if died and node is Unit:
		var unit := node as Unit
		unit.destroyed.emit(unit)
		EventBus.unit_destroyed.emit(unit)
		if unit is MobileBuilding:
			EventBus.building_destroyed.emit(unit)
	node.queue_free()


func receive_snapshot(units: PackedFloat32Array, scrap: PackedInt32Array, you: Array) -> void:
	for i in range(0, units.size() - STRIDE + 1, STRIDE):
		var node = _copies.get(int(units[i]))
		if not is_instance_valid(node) or not node is Unit:
			continue
		var unit := node as Unit
		unit.net_position = Vector2(units[i + 1], units[i + 2])
		unit.net_hull = units[i + 3]
		unit.net_turret = units[i + 4]
		var lost := unit.health.current - units[i + 5]
		unit.health.current = units[i + 5]
		if lost > 0.01:
			unit.health.damaged.emit(lost, null)  # hit flash, sounds
		unit.team = int(units[i + 6]) as Team.Id
		unit.disguise_team = int(units[i + 7])
		unit.net_crewed = units[i + 8] > 0.5
		if unit.cargo:
			unit.cargo.amount = int(units[i + 9])
		if unit is MobileBuilding:
			(unit as MobileBuilding).net_set_mode(int(units[i + 10]) as MobileBuilding.Mode, units[i + 11])
		unit.net_commandable = units[i + 12] > 0.5
	_apply_scores(scrap)
	_apply_you(you)


## Guest: copies the host's run (see _run_data) into the run, the siege and
## the Lift Point. A message that doesn't fit is ignored.
func receive_run(data: Array) -> void:
	var run := RunState.current
	var siege := SiegeDirector.of(get_tree())
	var lift := LiftPoint.of(get_tree())
	if data.size() != RUN_VALUES or run == null or siege == null or lift == null:
		return
	run.mirror(data[0], data[1], data[2], data[3], data[9], data[10], data[11])
	siege.mirror(data[4], data[5])
	lift.mirror(data[6], data[7], data[8])


## Scrap and match stats from the host (see _scores).
func _apply_scores(scores: PackedInt32Array) -> void:
	var economy := Economy.of(get_tree())
	if economy == null or scores.size() != 11:
		return
	var b := Team.Id.BLUE
	var r := Team.Id.RED
	for team in [b, r]:
		if economy.get_scrap(team) != scores[team]:
			economy._store(team, scores[team])
	economy.gathered = {b: scores[7], r: scores[8]}
	economy.spent = {b: scores[9], r: scores[10]}
	var match_controller := MatchController.of(get_tree())
	if match_controller:
		match_controller.built = {b: scores[3], r: scores[4]}
		match_controller.losses = {b: scores[5], r: scores[6]}


## Your body: drive the right copy, and show its ammo, reloads and secondary weapon.
func _apply_you(you: Array) -> void:
	if you.size() < 8:
		return
	_partner_id = int(you[7])
	respawn_time = you[5]
	_apply_base(you[6])
	var node = _copies.get(int(you[0]))
	var body: Unit = node if is_instance_valid(node) and node is Unit else null
	var current := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	if body != current:
		if current:
			var old := current.controller
			current.set_controller(null)
			if old:
				old.queue_free()
		if body:
			body.set_controller(NetGuestController.new())
	if body == null:
		return
	if body.ammo:
		body.ammo.current = you[1]
	if body.primary:
		body.primary.cooldown = you[2]
	if body.secondary:
		body.secondary.cooldown = you[3]
		if you[4] != "" and (body.secondary.data == null or body.secondary.data.resource_path != you[4]):
			body.secondary.data = load(you[4])


## Your buildings' build queues and rally points (see _base).
func _apply_base(base: Array) -> void:
	for entry in base:
		var node = _copies.get(int(entry[0]))
		if not is_instance_valid(node) or not node is MobileBuilding:
			continue
		var building := node as MobileBuilding
		var queue := building.production
		var paths: PackedStringArray = entry[1]
		var changed := paths.size() != queue.items.size()
		if not changed:
			for i in paths.size():
				if queue.items[i].resource_path != paths[i]:
					changed = true
					break
		if changed:
			queue.items.clear()
			for path in paths:
				queue.items.append(load(path) as BuildableData)
			queue.queue_changed.emit()
		queue.progress = entry[2]
		building.rally_offset = entry[3]


func receive_shot(data: Array) -> void:
	var weapon_data := load(data[0]) as WeaponData
	if weapon_data == null:
		return
	var node = _copies.get(int(data[5]))
	var shooter: Unit = node if is_instance_valid(node) and node is Unit else null
	if shooter:
		var weapon := shooter.primary if int(data[6]) == 0 else shooter.secondary
		if weapon:
			weapon.fired.emit(weapon, data[3])  # sounds
	var projectile := WeaponComponent.PROJECTILE_SCENE.instantiate() as Projectile
	projectile.setup(weapon_data, data[1], shooter, data[2], data[3])
	projectile.max_range = data[4]
	projectile.climb = data[7]
	SpawnLayers.projectiles(get_tree()).add_child(projectile)


func receive_effect(kind: StringName, at: Vector2, params: Dictionary) -> void:
	WorldView.effect(get_tree(), kind, at, params)


func receive_shake(strength: float, origin: Vector2) -> void:
	EventBus.camera_shake_requested.emit(strength, origin)


func _on_disconnected() -> void:
	_guest_ready = false  # host: stop sending
	EventBus.alert_raised.emit("The other player left the match", Vector2.INF, true)
	get_tree().paused = false
	await get_tree().create_timer(LEAVE_DELAY).timeout
	get_tree().change_scene_to_file(MainMenu.SCENE)
