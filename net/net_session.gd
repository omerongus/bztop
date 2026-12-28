class_name NetSession
extends Node
## Online 1v1 over a direct peer-to-peer WebRTC connection (no game
## server), set up with copy-paste codes: the host makes an offer code, the
## guest pastes it and gets a reply code, the host pastes that, and the two
## games connect (a public STUN server helps them find a route through home
## routers). The host is peer 1 and plays BLUE; the guest is peer 2 and
## plays RED in 1v1, BLUE in co-op (see mode). It lives under the root so it
## survives scene changes (NetSession.ensure).

## Our code is ready to send to the other player.
signal code_ready(code: String)
## The status line changed (for the lobby).
signal status_changed(text: String)
signal connected
signal disconnected

enum State { IDLE, HOSTING, JOINING, CONNECTED }
## The kind of online match. Set by the host's load RPCs (_load_match sets
## VERSUS, _load_sector sets COOP), never by the guest's menu.
enum Mode { VERSUS, COOP }

const NODE_NAME := "NetSession"
const HOST_ID := 1
const GUEST_ID := 2
## Public STUN server: tells each game its public address.
const ICE_SERVERS := [{"urls": ["stun:stun.l.google.com:19302"]}]
## A code is final this many seconds after the last route candidate found...
const GATHER_QUIET := 1.0
## ...or at most this many seconds after starting.
const GATHER_MAX := 5.0
## Seconds between pings.
const PING_INTERVAL := 1.0

## The one session (it may still be waiting to join the tree, see ensure).
static var _instance: NetSession

var state := State.IDLE
## The kind of online match (see Mode): VERSUS until a co-op run loads.
var mode := Mode.VERSUS
## The guest's map loaded before this game's NetSync existed (NetSync picks it up).
var guest_ready_early := false
## The other player's team colour (invalid, alpha 0, until they have sent it).
var peer_color := Color(0, 0, 0, 0)
## Paint colour of each team in the online match (Team.Id -> Color), set when it starts.
var match_colors := {Team.Id.BLUE: TeamPalette.preset_color("blue"), Team.Id.RED: TeamPalette.preset_color("red")}
## Round-trip time to the other player in ms (-1 = not known yet).
var ping_ms := -1
## Last status line.
var status_text := ""
var _peer: WebRTCMultiplayerPeer
var _connection: WebRTCPeerConnection
## Our offer or answer being gathered: {type, sdp, candidates: [[mid, index, name], ...]}.
var _local := {}
var _gathering := false
var _gather_time := 0.0
var _quiet_time := 0.0
var _ping_timer := 0.0


## The session, or null when there is none.
static func of(_tree: SceneTree) -> NetSession:
	return _instance if is_instance_valid(_instance) else null


## The session, created under the root if needed.
static func ensure(tree: SceneTree) -> NetSession:
	var session := of(tree)
	if session == null:
		session = NetSession.new()
		session.name = NODE_NAME
		_instance = session
		tree.root.add_child.call_deferred(session)  # the root may be busy building the scene
	return session


## Whether this game is connected to another player.
static func is_online(tree: SceneTree) -> bool:
	var session := of(tree)
	return session != null and session.state == State.CONNECTED


## Whether this game is the online guest: it shows the host's match (NetSync).
static func is_guest(tree: SceneTree) -> bool:
	var session := of(tree)
	return session != null and session.state == State.CONNECTED and session.is_inside_tree() \
		and not session.multiplayer.is_server()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


## Starts hosting: makes the offer code (code_ready).
func host() -> void:
	close()
	_peer = WebRTCMultiplayerPeer.new()
	_peer.create_server()
	_start_connection(GUEST_ID)
	multiplayer.multiplayer_peer = _peer
	state = State.HOSTING
	_status("Making your code...")
	_connection.create_offer()


## Joins with the host's code: makes the reply code (code_ready). False if the code is wrong.
func join(offer_code: String) -> bool:
	var offer := SignalCode.decode(offer_code)
	if offer.get("type") != "offer":
		_status("That isn't a host's code.")
		return false
	close()
	_peer = WebRTCMultiplayerPeer.new()
	_peer.create_client(GUEST_ID)
	_start_connection(HOST_ID)
	multiplayer.multiplayer_peer = _peer
	state = State.JOINING
	_status("Making your reply code...")
	_connection.set_remote_description("offer", offer.sdp)
	_add_candidates(offer)
	return true


## Host: takes the guest's reply code and connects. False if the code is wrong.
func accept(answer_code: String) -> bool:
	if state != State.HOSTING or _connection == null:
		return false
	var answer := SignalCode.decode(answer_code)
	if answer.get("type") != "answer":
		_status("That isn't a reply code.")
		return false
	_connection.set_remote_description("answer", answer.sdp)
	_add_candidates(answer)
	_status("Connecting...")
	return true


## Ends the session (back to offline).
func close() -> void:
	state = State.IDLE  # first: leaving on purpose isn't "the other player left"
	_gathering = false
	if _peer:
		_peer.close()
	multiplayer.multiplayer_peer = null
	_peer = null
	_connection = null
	ping_ms = -1


## Whether this game hosts the connected match.
func is_host() -> bool:
	return state == State.CONNECTED and multiplayer.is_server()


## The team the guest plays: RED in a versus match, BLUE in co-op (the
## Brood is Red there).
func guest_team() -> Team.Id:
	return Team.Id.BLUE if mode == Mode.COOP else Team.Id.RED


## The team this game's player commands online: host BLUE, guest guest_team().
func local_team() -> Team.Id:
	return Team.Id.BLUE if multiplayer.is_server() else guest_team()


## Host: both games load `map_path` and start the match.
func start_match(map_path: String) -> void:
	if is_host():
		var colors := match_colors_for(Team.player_color(), peer_color)
		_load_match.rpc(map_path, colors[Team.Id.BLUE], colors[Team.Id.RED])


## Host: starts an endless co-op run with `p_seed` (random when < 0) and
## loads its first sector on both games.
func start_endless(p_seed := -1) -> void:
	if not is_host():
		return
	var run := RunState.begin(p_seed)
	load_sector(run)


## Host: both games load the co-op sector of `run` (see _load_sector).
func load_sector(run: RunState) -> void:
	if not is_host():
		return
	_load_sector.rpc(run.run_seed, run.depth, run.waves_sent, run.waves_cleared,
		Team.player_color())


## Both sides' paint: the host's pick, and the guest's unless the two look too
## alike (or the guest sent none), when the guest gets one that stands out.
static func match_colors_for(host_color: Color, guest_color: Color) -> Dictionary:
	if guest_color.a < 0.5 or TeamPalette.distance(host_color, guest_color) < TeamPalette.MIN_DISTANCE:
		guest_color = TeamPalette.opponent_for(host_color)
	return {Team.Id.BLUE: host_color, Team.Id.RED: guest_color}


func _process(delta: float) -> void:
	if _gathering:
		_gather_time += delta
		_quiet_time += delta
		if (_quiet_time >= GATHER_QUIET and not _local.candidates.is_empty()) or _gather_time >= GATHER_MAX:
			_gathering = false
			code_ready.emit(SignalCode.encode(_local))
			_status("Send this code to the other player, then paste their reply code below." if state == State.HOSTING
				else "Send this reply code back to the host. You'll connect when they paste it.")
	if state == State.CONNECTED:
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_timer = PING_INTERVAL
			_ping.rpc(Time.get_ticks_msec())


func _start_connection(remote_id: int) -> void:
	_connection = WebRTCPeerConnection.new()
	_connection.initialize({"iceServers": ICE_SERVERS})
	_connection.session_description_created.connect(_on_description)
	_connection.ice_candidate_created.connect(_on_candidate)
	_peer.add_peer(_connection, remote_id)


func _add_candidates(data: Dictionary) -> void:
	for candidate in data.get("candidates", []):
		_connection.add_ice_candidate(str(candidate[0]), int(candidate[1]), str(candidate[2]))


func _on_description(type: String, sdp: String) -> void:
	_connection.set_local_description(type, sdp)
	_local = {type = type, sdp = sdp, candidates = []}
	_gathering = true
	_gather_time = 0.0
	_quiet_time = 0.0


func _on_candidate(mid: String, index: int, candidate: String) -> void:
	if _gathering:
		_local.candidates.append([mid, index, candidate])
		_quiet_time = 0.0


func _on_peer_connected(_id: int) -> void:
	state = State.CONNECTED
	_status("Connected! The host picks the map and starts." if multiplayer.is_server() == false else "Connected! Pick the map and start.")
	net_color.rpc(Team.player_color())  # each player tells the other their colour
	connected.emit()


func _on_peer_disconnected(_id: int) -> void:
	if state == State.CONNECTED:
		close()
		_status("The other player left.")
		disconnected.emit()


func _status(text: String) -> void:
	status_text = text
	status_changed.emit(text)


@rpc("any_peer", "unreliable")
func _ping(sent_msec: int) -> void:
	_pong.rpc_id(multiplayer.get_remote_sender_id(), sent_msec)


@rpc("any_peer", "unreliable")
func _pong(sent_msec: int) -> void:
	ping_ms = Time.get_ticks_msec() - sent_msec


@rpc("any_peer", "reliable")
func net_color(color: Color) -> void:
	peer_color = color


@rpc("authority", "call_local", "reliable")
func _load_match(map_path: String, host_color: Color, guest_color: Color) -> void:
	mode = Mode.VERSUS
	match_colors = {Team.Id.BLUE: host_color, Team.Id.RED: guest_color}
	guest_ready_early = false
	get_tree().paused = false
	get_tree().change_scene_to_file(map_path)


## Both games enter the co-op sector of a run. The guest first mirrors the
## run (RunState.follow), so both build the same ground; the host keeps its
## own RunState, which holds the carried units.
@rpc("authority", "call_local", "reliable")
func _load_sector(run_seed: int, depth: int, waves_sent: int,
		waves_cleared: int, host_color: Color) -> void:
	mode = Mode.COOP
	match_colors = {Team.Id.BLUE: host_color,
		Team.Id.RED: TeamPalette.opponent_for(host_color)}  # Red is the Brood
	guest_ready_early = false
	if not multiplayer.is_server():
		RunState.follow(run_seed, depth, waves_sent, waves_cleared)
	get_tree().paused = false
	get_tree().change_scene_to_file(RunState.SECTOR_SCENE)


# --- Match messages, passed to the scene's NetSync (see there). ---

@rpc("authority", "reliable")
func net_spawn(id: int, kind: int, data: Array) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_spawn(id, kind, data)


@rpc("authority", "reliable")
func net_remove(id: int, died: bool) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_remove(id, died)


@rpc("authority", "unreliable_ordered")
func net_snapshot(units: PackedFloat32Array, scrap: PackedInt32Array, you: Array) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_snapshot(units, scrap, you)


@rpc("authority", "unreliable_ordered")
func net_run(data: Array) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_run(data)


@rpc("authority", "unreliable")
func net_shot(data: Array) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_shot(data)


@rpc("authority", "unreliable")
func net_effect(kind: StringName, at: Vector2, params: Dictionary) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_effect(kind, at, params)


@rpc("authority", "unreliable")
func net_shake(strength: float, origin: Vector2) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_shake(strength, origin)


@rpc("authority", "reliable")
func net_alert(text: String, at: Vector2, urgent: bool) -> void:
	EventBus.alert_raised.emit(text, at, urgent)


@rpc("any_peer", "reliable")
func net_ready() -> void:
	if not multiplayer.is_server():
		return
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_ready()
	else:
		guest_ready_early = true


@rpc("any_peer", "unreliable_ordered")
func net_intent(move: Vector2, aim: Vector2, flags: int) -> void:
	var sync := NetSync.of(get_tree())
	if sync and multiplayer.is_server():
		sync.receive_intent(move, aim, flags)


@rpc("any_peer", "reliable")
func net_action(action: StringName) -> void:
	var sync := NetSync.of(get_tree())
	if sync and multiplayer.is_server():
		sync.receive_action(action)


@rpc("any_peer", "reliable")
func net_order(id: int, data: Array) -> void:
	var sync := NetSync.of(get_tree())
	if sync and multiplayer.is_server():
		sync.receive_order(id, data)


@rpc("any_peer", "reliable")
func net_base(id: int, op: StringName, arg) -> void:
	var sync := NetSync.of(get_tree())
	if sync and multiplayer.is_server():
		sync.receive_base(id, op, arg)


@rpc("any_peer", "reliable")
func net_pick(path: String) -> void:
	var sync := NetSync.of(get_tree())
	if sync and multiplayer.is_server():
		sync.receive_pick(path)


@rpc("any_peer", "reliable")
func net_ping(at: Vector2) -> void:
	var sync := NetSync.of(get_tree())
	if sync:
		sync.receive_ping(at)


## Host -> guest: the guest's body was hit from `from`.
@rpc("authority", "unreliable")
func net_hit(from: Vector2) -> void:
	HitMarker.show_from(get_tree(), from)
