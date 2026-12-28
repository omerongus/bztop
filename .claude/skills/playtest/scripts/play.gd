extends Node
## Plays one situation of the real game and records it. Started by
## playtest.py, never by hand. The user arguments are this file and a JSON:
##   {"scene": "res://world/map_01.tscn", "seed": 1, "skip": 60, "seconds": 8,
##    "camera": "action", "spot": [0, 0], "fog": false, "difficulty": 1,
##    "blue": {"light_tank": 5}, "red": {"brute": 3}, "commanders": true,
##    "wave": 0, "mission": 0, "script": "/a/file.gd", "by_hand": false, "out": "/a/folder"}
## It writes frames as NNNNN.jpg into "out" and prints lines "PLAY {json}":
## one per recorded frame ("moment"), one per event, and one at the end.

const TICKS := 60
## Recorded frames per second of play.
const FPS := 15
const TICKS_PER_SHOT := TICKS / FPS
const JPG_QUALITY := 0.9
## Distance from the spot to the middle of each army, px.
const HALF_GAP := 420.0
const SPACING := 60.0
const PER_LINE := 8
## Units this close to an enemy count as fighting (camera "action"), px.
const FIGHT_RANGE := 700.0
## How fast the "action" camera goes to where the fight is, per second.
const CAMERA_PULL := 1.5
## Physics ticks per frame until the recording starts: the fight is the same,
## what only shows it is worked out less often.
const SKIP_SPEED := 10
## Seconds between two samples of units and scrap in the report.
const SAMPLE := 5.0
## While a person plays: key that marks this moment for the agent.
const MARK_KEY := KEY_F9
const COMMANDER := "res://data/ai/commander_normal.tres"

var _plan: Dictionary
var _eye: Node2D
var _marks := 0
var _next_sample := 0.0
var _over := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(kind: String, what := {}) -> void:
	what.kind = kind
	print("PLAY ", JSON.stringify(what))


func _run() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1]))
	seed(int(_plan.seed))
	GameRules.set_fog_of_war(_plan.fog)
	GameRules.set_difficulty(int(_plan.difficulty))
	if _plan.scene == RunState.SECTOR_SCENE:
		RunState.begin(int(_plan.seed))
		RunState.current.waves_sent = maxi(int(_plan.wave) - 1, 0)
	ProjectSettings.set_setting(CampaignCatalog.SETTING_MISSION, int(_plan.mission))
	ProjectSettings.set_setting(TutorialCatalog.SETTING_MISSION, int(_plan.mission))
	if not _plan.by_hand:
		RenderingServer.render_loop_enabled = false  # fast, until it records
	EventBus.alert_raised.connect(func(text: String, at: Vector2, _urgent: bool) -> void:
		_event("alert", text, at))
	EventBus.unit_destroyed.connect(func(unit: Node) -> void:
		_event("lost", "%s (%s)" % [_name(unit), _team(unit)], unit.global_position))
	EventBus.building_destroyed.connect(func(building: Node) -> void:
		_event("lost", "%s (%s)" % [building.name, _team(building)], building.global_position))
	EventBus.match_ended.connect(func(winner: Team.Id, _loser: Team.Id) -> void:
		_over = true
		_event("end", "%s wins" % Team.Id.keys()[winner].capitalize(), Vector2.ZERO))
	get_tree().change_scene_to_file(_plan.scene)
	await get_tree().scene_changed
	await get_tree().physics_frame
	_prepare()
	if _plan.by_hand:
		return
	Engine.max_physics_steps_per_frame = SKIP_SPEED * 2
	GameSpeed.test_factor = SKIP_SPEED
	while _time() < _plan.skip and not _over:
		await _tick()
	GameSpeed.test_factor = 1.0
	await _record()
	_sample()
	_say("done", {"time": _time()})
	get_tree().quit()


## Match time in seconds; menus have none and use the clock of the frames.
func _time() -> float:
	var rules := MatchController.of(get_tree())
	return rules.elapsed if rules else float(Engine.get_physics_frames()) / TICKS


func _event(kind: String, text: String, at: Vector2) -> void:
	var where: Variant = [roundi(at.x), roundi(at.y)] if at.is_finite() else null
	_say(kind, {"time": snappedf(_time(), 0.1), "text": KeyBindings.fill(text), "at": where})


func _prepare() -> void:
	if _plan.commanders:
		_add_commander()
	elif not _plan.get("keep_enemy", false):
		for commander in get_tree().get_nodes_in_group(CommanderAI.GROUP):
			commander.queue_free()
	var spot := Vector2(_plan.spot[0], _plan.spot[1])
	_line_up(_plan.blue, Team.Id.BLUE, spot, -1.0)
	_line_up(_plan.red, Team.Id.RED, spot, 1.0)
	if _plan.script:
		add_child(load(_plan.script).new())
	if _plan.by_hand or _plan.camera == "player":
		return
	_eye = Node2D.new()
	_eye.global_position = spot
	add_child(_eye)


## Blue is the player's side. To watch a match nobody plays, it gets the same
## commander as Red.
func _add_commander() -> void:
	var units := SpawnLayers.units(get_tree())
	if units == null or get_tree().get_nodes_in_group(CommanderAI.GROUP).any(
			func(c: CommanderAI) -> bool: return c.team == Team.Id.BLUE):
		return
	var commander := CommanderAI.new()
	commander.team = Team.Id.BLUE
	commander.profile = load(COMMANDER)
	get_tree().current_scene.add_child(commander)


func _line_up(army: Dictionary, team: Team.Id, spot: Vector2, side: float) -> void:
	var keys := []
	for key: String in army:
		for i in int(army[key]):
			keys.append(key)
	for i in keys.size():
		var line := i / PER_LINE
		var in_line := mini(PER_LINE, keys.size() - line * PER_LINE)
		var at := spot + Vector2(side * (HALF_GAP + line * SPACING),
				(i % PER_LINE - (in_line - 1) * 0.5) * SPACING)
		var unit := _spawn(keys[i], team, at)
		unit.hull.rotation = 0.0 if side < 0.0 else PI
		unit.turret.rotation = unit.hull.rotation
		Brood.send(unit, spot - Vector2(side * HALF_GAP, 0.0))


func _spawn(key: String, team: Team.Id, at: Vector2) -> Unit:
	var scene: PackedScene
	var profile: AIProfile
	if Brood.SCENES.has(key):
		scene = Brood.scene(key)
		profile = Brood.profile(key)
	else:
		var item := load("res://data/buildables/%s.tres" % key) as BuildableData
		scene = item.scene
		profile = item.ai_profile
	return UnitFactory.spawn(scene, team, at, SpawnLayers.units(get_tree()),
			UnitFactory.ControllerKind.AI, profile)


func _tick() -> void:
	await get_tree().physics_frame
	if _time() >= _next_sample:
		_sample()
	_aim_camera()


## Units, their worth and the scrap of each side.
func _sample() -> void:
	_next_sample = _time() + SAMPLE
	var economy := Economy.of(get_tree())
	var sides := {}
	for team: Team.Id in [Team.Id.BLUE, Team.Id.RED]:
		var mine := _units().filter(func(u: Unit) -> bool: return u.team == team)
		sides[Team.Id.keys()[team].to_lower()] = {"units": mine.size(),
			"worth": mine.reduce(func(sum: int, u: Unit) -> int: return sum + u.stats.scrap_value, 0),
			"scrap": economy.get_scrap(team) if economy else 0}
	_say("sample", {"time": snappedf(_time(), 0.1), "sides": sides})


func _units() -> Array:
	return get_tree().get_nodes_in_group(Unit.ALL_GROUP).filter(
			func(u: Node) -> bool: return u is Unit and not u.is_queued_for_deletion())


# --- Camera -----------------------------------------------------------------

func _aim_camera() -> void:
	var view := WorldView.of(get_tree()) as TopDownView
	if view == null or _eye == null:
		return
	if _plan.camera == "action":
		var goal: Variant = _fight()
		if goal != null:
			var pull := 1.0 - exp(-CAMERA_PULL / TICKS)
			_eye.global_position = _eye.global_position.lerp(goal, pull)
	view.camera.look_ahead = 0.0
	if _plan.camera == "map":
		var limits := view.camera
		var size := Vector2(limits.limit_right - limits.limit_left, limits.limit_bottom - limits.limit_top)
		var screen := view.get_viewport_rect().size
		view.camera.vehicle_zoom = minf(screen.x / size.x, screen.y / size.y)
		_eye.global_position = Vector2(limits.limit_left, limits.limit_top) + size * 0.5
	if view.camera.target != _eye:
		view.camera.target = _eye
		view.camera.global_position = _eye.global_position


## Where most enemies are near each other, or null when nobody fights.
func _fight() -> Variant:
	var units := _units()
	var best := 0
	var place: Variant = null
	for unit: Unit in units:
		var near := units.filter(func(o: Unit) -> bool:
			return o.global_position.distance_to(unit.global_position) < FIGHT_RANGE)
		var enemies := near.filter(func(o: Unit) -> bool: return o.team != unit.team).size()
		var weight := enemies * (near.size() - enemies)
		if weight > best:
			best = weight
			var sum := Vector2.ZERO
			for o: Unit in near:
				sum += o.global_position
			place = sum / near.size()
	return place


# --- Recording --------------------------------------------------------------

func _record() -> void:
	var fight: Variant = _fight()
	if _eye and _plan.camera == "action" and fight != null:
		_eye.global_position = fight
		_aim_camera()
		(WorldView.of(get_tree()) as TopDownView).camera.global_position = fight
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	for shot in int(_plan.seconds * FPS):
		await RenderingServer.frame_post_draw
		_save("%05d" % shot)
		RenderingServer.render_loop_enabled = false
		for i in TICKS_PER_SHOT:
			await _tick()
			if i == TICKS_PER_SHOT - 2:
				RenderingServer.render_loop_enabled = true


## Saves the picture and what stands where in it.
func _save(file: String) -> void:
	var path := "%s/%s.jpg" % [_plan.out, file]
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_jpg(path, JPG_QUALITY)
	_say("moment", _moment(file, image.get_size()))


## The units on the picture: [name, team, screen x, y (0-1), map x, y, health
## (0-1), what it does].
func _moment(file: String, size: Vector2i) -> Dictionary:
	var view := WorldView.of(get_tree())
	var seen := []
	var shown := []  # the map points in the corners of the picture
	if view:
		var area := view.visible_ground_area()
		shown = [roundi(area[0].x), roundi(area[0].y), roundi(area[2].x), roundi(area[2].y)]
		var screen := get_viewport().get_visible_rect().size
		for node in _units() + get_tree().get_nodes_in_group(Foundry.FOUNDRY_GROUP):
			var at: Vector2 = view.ground_to_screen(node.global_position) / screen
			if Rect2(0, 0, 1, 1).has_point(at):
				seen.append([_name(node), _team(node), snappedf(at.x, 0.001), snappedf(at.y, 0.001),
					roundi(node.global_position.x), roundi(node.global_position.y),
					snappedf(node.health.ratio(), 0.01) if node.get("health") else 1.0, _doing(node)])
	return {"file": file, "time": snappedf(_time(), 0.01), "size": [size.x, size.y],
		"shown": shown, "units": seen}


func _name(node: Node) -> String:
	return node.stats.display_name if node is Unit else String(node.name)


func _team(node: Node) -> String:
	var team: Variant = node.get("team")
	return Team.Id.keys()[team].to_lower() if team != null else "nobody"


func _doing(node: Node) -> String:
	if not node is Unit or node.controller == null:
		return ""
	if node.controller is PlayerController:
		return "the player"
	if not node.controller is UnitAIController:
		return ""
	var order: String = node.controller.order_label()
	return String(node.controller.state_id()) + (" (%s)" % order if order else "")


## While a person plays: MARK_KEY keeps this moment for the page.
func _input(event: InputEvent) -> void:
	if _plan.get("by_hand", false) and event is InputEventKey \
			and event.keycode == MARK_KEY and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		_save("%05d" % _marks)
		_marks += 1


func _physics_process(_delta: float) -> void:
	if _plan.get("by_hand", false) and MatchController.of(get_tree()) and _time() >= _next_sample:
		_sample()
