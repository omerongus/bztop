extends Node
## CPU time per frame in a big fight. args: endless|skirmish
func _ready(): run.call_deferred()
func run():
	var tree := get_tree(); var a := OS.get_cmdline_user_args().slice(1)
	var mode: String = a[0] if a.size() else "endless"
	seed(3)
	if mode == "endless":
		RunState.begin(5); RunState.current.waves_sent = 24
		tree.change_scene_to_file(RunState.SECTOR_SCENE)
	else:
		tree.change_scene_to_file("res://world/map_02.tscn")
	for i in 60: await tree.process_frame
	var layer = SpawnLayers.units(tree)
	var base := Foundry.nearest(tree, Team.Id.BLUE, Vector2.ZERO).global_position
	for f in tree.get_nodes_in_group(Foundry.FOUNDRY_GROUP): f.health.invulnerable = true
	var kinds := ["tank", "heavy_tank", "rocket_tank", "scout", "sentry"]
	var ai = load("res://data/ai/default_ai.tres")
	var per_team := 24 if mode == "endless" else 40
	for i in per_team:
		var at := base + Vector2.from_angle(i) * (150 + 8 * i)
		var u = UnitFactory.spawn(load("res://units/%s.tscn" % kinds[i % 5]), 1, Terrain.open_spot(tree, at), layer, UnitFactory.ControllerKind.AI, ai)
		if mode != "endless":
			var r = UnitFactory.spawn(load("res://units/%s.tscn" % kinds[i % 5]), 2, Terrain.open_spot(tree, Vector2(-at.x * 0.2, at.y)), layer, UnitFactory.ControllerKind.AI, ai)
			Brood.send(r, base); Brood.send(u, Vector2.ZERO)
	if mode == "endless": SiegeDirector.of(tree).send_wave()
	var physics := []; var process := []; var frame := []; var units := 0
	var last := Time.get_ticks_usec(); var frames := 1200 if DisplayServer.get_name() == "headless" else 500
	for i in frames:
		await tree.process_frame
		var now := Time.get_ticks_usec(); frame.append((now - last) / 1000.0); last = now
		physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		process.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		units = maxi(units, tree.get_nodes_in_group("units").size())
	for pair in [["frame", frame], ["physics step", physics], ["process", process]]:
		var v: Array = pair[1]; v.sort()
		var sum := 0.0
		for x in v: sum += x
		print("RESULT %s %s ms: mean %.2f, p95 %.2f, max %.2f (max %d units)" % [mode, pair[0], sum / v.size(), v[int(v.size() * 0.95)], v[-1], units])
	tree.quit()
