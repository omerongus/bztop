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
		var spawn := scene.get_node_or_null(NetSync.RED_SPAWN) as Respawner
		assert_true(spawn != null, path)
		if spawn:
			assert_eq(spawn.controller_kind, UnitFactory.ControllerKind.REMOTE, path)
			assert_eq(spawn.team, Team.Id.RED, path)
			assert_false(spawn.enabled, path)
		scene.free()


func test_offline_is_not_the_guest() -> void:
	assert_false(NetSession.is_guest(null))
