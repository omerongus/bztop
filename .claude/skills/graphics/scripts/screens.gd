extends Node
## Brings the real game to one screen and takes a picture of it. Started by
## screens.py, never by hand. The user arguments are this file and a JSON:
##   {"scene": "res://world/map_01.tscn", "state": "hurt", "wait": 1.0,
##    "blue": {"scout": 2}, "red": {}, "mission": 0, "wave": 0, "out": "/a/b.png"}
## It prints one line "SCREEN {json}": the panels and units on the picture.
##
## `state` names a function below, state_<name>. It runs `wait` seconds into
## the scene. Older versions of the game run this file too: use only what they
## have, and find panels by class name with _panel().

const TICKS := 60
## Physics ticks between a state and its picture, so panels settle.
const SETTLE := 20
## Distance from the player to the middle of each army, px.
const HALF_GAP := 330.0
const SPACING := 70.0
const PER_LINE := 6
const TINY := 4.0

var _plan: Dictionary


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1]))
	seed(1)
	GameRules.set_fog_of_war(false)
	if _plan.scene == RunState.SECTOR_SCENE:
		RunState.begin(1)
		RunState.current.waves_sent = maxi(int(_plan.wave) - 1, 0)
	ProjectSettings.set_setting(CampaignCatalog.SETTING_MISSION, int(_plan.mission))
	ProjectSettings.set_setting(TutorialCatalog.SETTING_MISSION, int(_plan.mission))
	RenderingServer.render_loop_enabled = false  # fast, until the picture
	get_tree().change_scene_to_file(_plan.scene)
	await get_tree().scene_changed
	await _ticks(2)
	for commander in get_tree().get_nodes_in_group(CommanderAI.GROUP):
		commander.queue_free()  # nobody attacks while we look
	_line_up(_plan.blue, Team.Id.BLUE, -1.0)
	_line_up(_plan.red, Team.Id.RED, 1.0)
	await _ticks(int(_plan.wait * TICKS))
	if _plan.state:
		await call("state_" + _plan.state)
	await _ticks(SETTLE)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png(_plan.out)
	print("SCREEN ", JSON.stringify({"panels": _panels(get_tree().root), "units": _units()}))
	get_tree().quit()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# --- States -----------------------------------------------------------------

func state_hurt() -> void:
	_drain(0.4, 0.5)


func state_critical() -> void:
	_drain(0.15, 0.08)


func state_destroyed() -> void:
	var player := _player()
	player.health.take_damage(player.health.max_health * 2.0)
	await _ticks(30)


func state_selected() -> void:
	var selection := SelectionManager.of(get_tree())
	selection.select_where(func(_unit: Node) -> bool: return true)
	selection.assign_group(1)


func state_selected_one() -> void:
	SelectionManager.of(get_tree()).select_where(func(unit: Node) -> bool:
		return unit is Unit and unit.stats.display_name == "Light Tank")


## Squads all over the map of The Crossing, one of them in a fight and one
## selected, while the player is at the base.
func state_away() -> void:
	_squad("4 light_tank, 1 scout", Vector2(150, -330), Team.Id.BLUE)
	_squad("3 light_tank", Vector2(480, -330), Team.Id.RED)
	var south := _squad("2 rocket_tank, 1 heavy_tank, 1 artillery", Vector2(-420, 800), Team.Id.BLUE)
	_squad("2 harvester", Vector2(-1450, -780), Team.Id.BLUE)
	_squad("3 sentry", Vector2(-1500, 180), Team.Id.BLUE)
	for scout: Unit in _squad("2 scout", Vector2(900, 700), Team.Id.BLUE):
		scout.health.current = scout.health.max_health * 0.3
	await _ticks(90)
	SelectionManager.of(get_tree()).select_where(func(unit: Node) -> bool: return south.has(unit))


## The same with nothing selected.
func state_away_none() -> void:
	await state_away()
	SelectionManager.of(get_tree()).clear()


## The same with the large command map open, in drafts that have one.
func state_away_map() -> void:
	await state_away()
	if InputMap.has_action("command_map"):
		Input.action_press("command_map")


func state_on_foot() -> void:
	Crew.hop(_player())


func state_log() -> void:
	for text in ["Foundry under attack", "Harvester lost", "Factory finished"]:
		EventBus.alert_raised.emit(text, Vector2(300, -200), text.ends_with("attack"))
	_panel("AlertLogPanel").visible = true


func state_controls() -> void:
	_panel("ControlsCard").toggle()


func state_pause() -> void:
	PauseMenu.of(get_tree()).open_if_playing()


func state_upgrades() -> void:
	RunState.current.owe_pick()


## Step 2 of a mission, with one side goal done and one open. The class is read
## by its path: older versions do not have it.
func state_side_goals() -> void:
	var director := TutorialDirector.of(get_tree())
	var mission: Resource = director.mission
	for fields: Dictionary in [{"text": "Look at the wrecks by the road", "goal": &"survive"},
			{"text": "Bring 60 scrap home", "goal": &"scrap_delivered", "goal_count": 60, "marker": "GorgerFrom"}]:
		var goal: Resource = load("res://tutorial/side_goal.gd").new()
		for field in fields:
			goal.set(field, fields[field])
		mission.get("side_goals").append(goal)
	director.step_index = 1
	director._start_step()


func state_mission_done() -> void:
	await state_side_goals()
	var director := TutorialDirector.of(get_tree())
	await _ticks(2)
	director.finished = true
	director.mission_completed.emit(director.mission)
	await get_tree().create_timer(1.5, true, false, true).timeout


func state_won() -> void:
	await _end(Team.Id.BLUE, Team.Id.RED)


func state_lost() -> void:
	await _end(Team.Id.RED, Team.Id.BLUE)


func state_training() -> void:
	_menu_page("TRAINING")


func state_settings() -> void:
	_menu_page("SETTINGS")


func state_campaign() -> void:
	_menu_page("CAMPAIGN")


func state_endless() -> void:
	_menu_page("ENDLESS")


func state_skirmish() -> void:
	_menu_page("SKIRMISH")


## The whole map in the picture.
func state_whole_map() -> void:
	var view := WorldView.of(get_tree()) as TopDownView
	var camera := view.camera
	var from := Vector2(camera.limit_left, camera.limit_top)
	var size := Vector2(camera.limit_right, camera.limit_bottom) - from
	var screen := view.get_viewport_rect().size
	var eye := Node2D.new()
	add_child(eye)
	eye.global_position = from + size * 0.5
	camera.look_ahead = 0.0
	camera.vehicle_zoom = minf(screen.x / size.x, screen.y / size.y)
	camera.target = eye
	camera.global_position = eye.global_position
	await _ticks(TICKS * 2)  # the zoom glides


# --- Help for the states ----------------------------------------------------

func _player() -> Unit:
	return get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit


func _drain(hull: float, ammo: float) -> void:
	var player := _player()
	player.health.current = player.health.max_health * hull
	if player.ammo:
		player.ammo.regen_per_second = 0.0
		player.ammo.current = player.ammo.max_ammo * ammo


func _end(winner: Team.Id, loser: Team.Id) -> void:
	EventBus.match_ended.emit(winner, loser)
	await get_tree().create_timer(3.0, true, false, true).timeout


func _menu_page(page: String) -> void:
	var menu := get_tree().current_scene
	menu._show_page(menu.Page[page])
	await _ticks(TICKS)


## The first node whose script has this class name.
func _panel(type: String) -> Node:
	return _search(get_tree().root, type)


func _search(node: Node, type: String) -> Node:
	if _type(node) == type:
		return node
	for child in node.get_children():
		var found := _search(child, type)
		if found:
			return found
	return null


func _type(node: Node) -> String:
	var code := node.get_script() as Script
	return code.get_global_name() if code else ""


## Armies stand beside the player, or around the middle of the map.
func _line_up(army: Dictionary, team: Team.Id, side: float) -> void:
	var keys := []
	for key: String in army:
		for i in int(army[key]):
			keys.append(key)
	var player := _player()
	var middle := player.global_position if player else Vector2.ZERO
	for i in keys.size():
		var at := middle + Vector2(side * (HALF_GAP + i / PER_LINE * SPACING),
				(i % PER_LINE - (mini(keys.size(), PER_LINE) - 1) * 0.5) * SPACING)
		var scene: PackedScene
		var profile: AIProfile
		if Brood.SCENES.has(keys[i]):
			scene = Brood.scene(keys[i])
			profile = Brood.profile(keys[i])
		else:
			var item := load("res://data/buildables/%s.tres" % keys[i]) as BuildableData
			scene = item.scene
			profile = item.ai_profile
		UnitFactory.spawn(scene, team, at, SpawnLayers.units(get_tree()),
				UnitFactory.ControllerKind.AI, profile)


## Units like "2 scout, 1 brute" in a line at `at`.
func _squad(army: String, at: Vector2, team: Team.Id) -> Array:
	var made := []
	for part in army.split(", "):
		var item := load("res://data/buildables/%s.tres" % part.get_slice(" ", 1)) as BuildableData
		for i in int(part):
			made.append(UnitFactory.spawn(item.scene, team, at + Vector2(0, made.size() * SPACING),
					SpawnLayers.units(get_tree()), UnitFactory.ControllerKind.AI, item.ai_profile))
	return made


# --- What is on the picture -------------------------------------------------

## Every visible control: [name, class, whether the class is the game's own,
## script, text, depth, x, y, width, height], the last four as parts of the
## picture (0-1). Parents come first.
func _panels(node: Node, depth := 0, script := "") -> Array:
	var found := []
	if node is CanvasLayer and not node.visible or node is CanvasItem and not node.visible:
		return found
	var code := node.get_script() as Script
	if code and code.resource_path.begins_with("res://"):
		script = code.resource_path.trim_prefix("res://")
	if node is Control:
		var screen := get_viewport().get_visible_rect().size
		var box: Rect2 = node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, node.size)
		var seen := box.intersection(Rect2(Vector2.ZERO, screen))
		if seen.size.x >= TINY and seen.size.y >= TINY:
			var type := _type(node) if _type(node) else node.get_class()
			var text: Variant = node.get("text")
			found.append([String(node.name), type, _type(node) != "", script, str(text).left(60) if text else "", depth,
				snappedf(seen.position.x / screen.x, 0.0001), snappedf(seen.position.y / screen.y, 0.0001),
				snappedf(seen.size.x / screen.x, 0.0001), snappedf(seen.size.y / screen.y, 0.0001)])
	for child in node.get_children():
		found.append_array(_panels(child, depth + 1, script))
	return found


## Every unit on the picture: [name, team, x, y (0-1), map x, map y].
func _units() -> Array:
	var view := WorldView.of(get_tree())
	var seen := []
	if view == null:
		return seen
	var screen := get_viewport().get_visible_rect().size
	for unit in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var at: Vector2 = view.ground_to_screen(unit.global_position) / screen
		if unit is Unit and Rect2(0, 0, 1, 1).has_point(at):
			seen.append([unit.stats.display_name, Team.Id.keys()[unit.team].to_lower(),
				snappedf(at.x, 0.001), snappedf(at.y, 0.001),
				roundi(unit.global_position.x), roundi(unit.global_position.y)])
	return seen
