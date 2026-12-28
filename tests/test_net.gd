@tool
extends McpTestSuite
## Online play: the connection codes players swap (SignalCode).


func suite_name() -> String:
	return "net"


func test_codes_round_trip() -> void:
	var data := {type = "offer", sdp = "v=0\r\no=- 123 2 IN IP4 127.0.0.1\r\n" + "a=x\r\n".repeat(40),
		candidates = [["0", 0, "candidate:1 1 UDP 2122 192.168.1.5 50000 typ host"]]}
	var code := SignalCode.encode(data)
	assert_true(code.begins_with(SignalCode.PREFIX))
	var back := SignalCode.decode(code)
	assert_eq(back.get("type"), "offer")
	assert_eq(back.get("sdp"), data.sdp)
	assert_eq(back.get("candidates", []).size(), 1)


func test_codes_survive_line_breaks_and_spaces() -> void:
	var code := SignalCode.encode({type = "answer", sdp = "abc", candidates = []})
	var mangled := "  " + code.substr(0, 10) + "\n" + code.substr(10, 10) + " \r\n" + code.substr(20) + "  "
	assert_eq(SignalCode.decode(mangled).get("type"), "answer")


func test_wrong_codes_are_rejected() -> void:
	assert_eq(SignalCode.decode(""), {})
	assert_eq(SignalCode.decode("hello"), {})
	assert_eq(SignalCode.decode(SignalCode.PREFIX + "abc"), {})
	assert_eq(SignalCode.decode(SignalCode.PREFIX + "999999999:AAAA"), {})


func test_codes_are_short_enough_to_paste() -> void:
	var sdp := "a=candidate-and-fingerprint-lines-of-a-typical-offer\r\n".repeat(25)
	var code := SignalCode.encode({type = "offer", sdp = sdp, candidates = []})
	assert_gt(1500, code.length())


func test_only_this_machines_player_is_local() -> void:
	var local := PlayerController.new()
	var remote := NetPlayerController.new()
	var guest := NetGuestController.new()
	assert_true(local.is_local())
	assert_false(remote.is_local())
	assert_true(guest.is_local())
	for controller in [local, remote, guest]:
		controller.free()


func test_online_maps_have_a_red_player_spawn() -> void:
	for path in ["res://world/map_01.tscn", "res://world/map_02.tscn"]:
		var scene := (load(path) as PackedScene).instantiate()
		var spawn := scene.get_node_or_null(NetSync.VERSUS_GUEST_SPAWN) as Respawner
		assert_true(spawn != null, path)
		if spawn:
			assert_eq(spawn.controller_kind, UnitFactory.ControllerKind.REMOTE, path)
			assert_eq(spawn.team, Team.Id.RED, path)
			assert_false(spawn.enabled, path)
		scene.free()


func test_offline_is_not_the_guest() -> void:
	assert_false(NetSession.is_guest(null))


func test_guest_team_by_mode() -> void:
	var session := NetSession.new()
	assert_eq(session.guest_team(), Team.Id.RED, "versus: the guest plays Red")
	session.mode = NetSession.Mode.COOP
	assert_eq(session.guest_team(), Team.Id.BLUE, "co-op: the guest plays Blue")
	session.free()


func test_orders_survive_the_trip_to_the_host() -> void:
	var sync := NetSync.new()
	var move := sync._make_order(sync._order_data(MoveOrder.new(Vector2(120, -40), MoveMode.Id.SWEEP))) as MoveOrder
	assert_true(move != null)
	if move:
		assert_eq(move.destination, Vector2(120, -40))
		assert_eq(move.mode, MoveMode.Id.SWEEP)
	assert_true(sync._make_order(sync._order_data(HoldOrder.new())) is HoldOrder)
	assert_true(sync._make_order(sync._order_data(ReturnOrder.new())) is ReturnOrder)
	var item := load("res://data/buildables/gun_tower.tres") as BuildableData
	var build := sync._make_order(sync._order_data(BuildOrder.new(item, Vector2(5, 6)))) as BuildOrder
	assert_true(build != null)
	if build:
		assert_eq(build.item, item)
		assert_eq(build.site, Vector2(5, 6))
	sync.free()


func test_orders_naming_unknown_units_are_dropped() -> void:
	var sync := NetSync.new()
	assert_eq(sync._make_order([NetSync.OrderKind.ATTACK, 12345]), null)
	assert_eq(sync._make_order([NetSync.OrderKind.BUILD, "user://evil.tres", Vector2.ZERO]), null)
	sync.free()


# Regression: in co-op both players are Blue; each Respawner must follow only
# its own player, or one death respawned a tank for both of them.
func test_coop_respawners_follow_only_their_own_player() -> void:
	var host := track(Respawner.new()) as Respawner
	host.controller_kind = UnitFactory.ControllerKind.PLAYER
	var guest := track(Respawner.new()) as Respawner
	guest.controller_kind = UnitFactory.ControllerKind.REMOTE
	assert_true(host.is_my_pilot(Team.Id.BLUE, true))
	assert_false(host.is_my_pilot(Team.Id.BLUE, false), "the guest's pilot")
	assert_true(guest.is_my_pilot(Team.Id.BLUE, false))
	assert_false(guest.is_my_pilot(Team.Id.BLUE, true), "the host's pilot")
	assert_false(host.is_my_pilot(Team.Id.RED, true), "another team")


func test_partner_down_names_the_wait() -> void:
	var respawner := track(Respawner.new()) as Respawner
	respawner.respawn_delay = 2.4
	assert_eq(NetSync.partner_down_text(respawner), "Partner down: new tank in 3 s")


func test_no_partner_outside_coop() -> void:
	var sync := NetSync.new()
	assert_true(sync.partner() == null)
	sync.free()
