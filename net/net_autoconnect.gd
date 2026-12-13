class_name NetAutoconnect
extends Node
## Test helper: two games started with `-- --net-host=DIR` and
## `-- --net-join=DIR` connect by themselves, swapping their codes through
## files in DIR (offer.txt, answer.txt; connected_host.txt / connected_guest.txt
## once linked; scene_host.txt / scene_guest.txt: the scene each shows, every
## second; sync_host.txt / sync_guest.txt: NetSync.debug_status() in a match;
## run_host.txt / run_guest.txt: the endless run, every second). With
## --net-start=MAP the host starts that map once connected; with
## --net-endless=SEED it starts an endless co-op run instead. Normal play
## never uses it.

var _dir := ""
var _hosting := false
## Host: map to start once connected (--net-start=res://...), or "".
var _start_map := ""
## Host: seed of the endless co-op run to start once connected
## (--net-endless=SEED), or -1 for none (the map is started instead).
var _start_seed := -1
## Seconds until the current scene is written to scene_<role>.txt again.
var _scene_timer := 0.0
## Set once the other game's code was used.
var _done := false


## Starts the helper if the game was launched with --net-host= or --net-join=
## (and --net-start=MAP: the host starts that map once connected, or
## --net-endless=SEED: it starts an endless co-op run with that seed).
static func start_from_args(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("NetAutoconnect"):
		return  # already running (the menu was opened again)
	var start_map := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net-start="):
			start_map = arg.split("=", true, 1)[1]
	var start_seed := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net-endless="):
			start_seed = int(arg.split("=", true, 1)[1])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net-color="):  # this game's team colour, whatever was saved
			ProjectSettings.set_setting(Team.PLAYER_COLOR_SETTING, Color(arg.split("=", true, 1)[1]))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net-host=") or arg.begins_with("--net-join="):
			start(tree, arg.split("=", true, 1)[1], arg.begins_with("--net-host="),
				start_map, start_seed)
			return


## Starts the helper: host (or join) through the files in `dir`. `start_map`
## and `start_seed` are as in start_from_args().
static func start(tree: SceneTree, dir: String, hosting: bool, start_map := "",
		start_seed := -1) -> void:
	var helper := NetAutoconnect.new()
	helper.name = "NetAutoconnect"
	helper._dir = dir
	helper._hosting = hosting
	helper._start_map = start_map
	helper._start_seed = start_seed
	tree.root.add_child.call_deferred(helper)


func _ready() -> void:
	var session := NetSession.ensure(get_tree())
	session.code_ready.connect(func(code: String): _write("offer.txt" if _hosting else "answer.txt", code))
	session.connected.connect(func():
		_write("connected_%s.txt" % _role(), "connected")
		if _hosting and (_start_seed >= 0 or _start_map != ""):
			get_tree().create_timer(1.0).timeout.connect(_start_host.bind(session)))
	if _hosting:
		DirAccess.remove_absolute(_dir.path_join("offer.txt"))
		DirAccess.remove_absolute(_dir.path_join("answer.txt"))
		session.host.call_deferred()  # once the session is in the tree


func _process(delta: float) -> void:
	_scene_timer -= delta
	if _scene_timer <= 0.0:
		_scene_timer = 1.0
		var scene := get_tree().current_scene
		_write("scene_%s.txt" % _role(), scene.scene_file_path if scene else "")
		_write("colors_%s.txt" % _role(), "blue %s red %s" % [Team.paint_colors.get(Team.Id.BLUE, Color.BLACK).to_html(false), Team.paint_colors.get(Team.Id.RED, Color.BLACK).to_html(false)])
		var sync := NetSync.of(get_tree())
		if sync:
			_write("sync_%s.txt" % _role(), JSON.stringify(sync.debug_status()))
		var run := RunState.current
		if run:
			_write("run_%s.txt" % _role(), "seed %d depth %d sector_seed %d waves_sent %d"
				% [run.run_seed, run.depth, run.sector_seed(), run.waves_sent])
	if _done:
		return
	var path := _dir.path_join("answer.txt" if _hosting else "offer.txt")
	if not FileAccess.file_exists(path):
		return
	var code := FileAccess.get_file_as_string(path).strip_edges()
	if code == "":
		return
	_done = true
	var session := NetSession.of(get_tree())
	if _hosting:
		session.accept(code)
	else:
		session.join(code)


## Host: starts the endless co-op run (--net-endless) or else the map.
func _start_host(session: NetSession) -> void:
	if _start_seed >= 0:
		session.start_endless(_start_seed)
	else:
		session.start_match(_start_map)


func _write(file: String, code: String) -> void:
	var out := FileAccess.open(_dir.path_join(file), FileAccess.WRITE)
	if out:
		out.store_string(code)


func _role() -> String:
	return "host" if _hosting else "guest"
