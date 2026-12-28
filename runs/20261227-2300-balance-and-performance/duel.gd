extends Node
## Equal-scrap fights on open ground. args: part parts seeds
const COST := 360.0
const HUMAN := ["scout", "light_tank", "rocket_tank", "heavy_tank", "assault_tank", "artillery", "sentry"]
const BROOD := ["skitter", "stalker", "brute"]
var tree: SceneTree
func _ready(): tree = get_tree(); run.call_deferred()
func scene_of(k):
	if k in BROOD: return load(Brood.SCENES[k])
	return load("res://units/tank.tscn" if k == "light_tank" else "res://units/%s.tscn" % k)
func profile_of(k):
	if k in BROOD: return Brood.profile(k)
	return load({"scout": "res://data/ai/scout_ai.tres", "artillery": "res://data/ai/artillery_ai.tres", "sentry": "res://data/ai/sentry_ai.tres"}.get(k, "res://data/ai/default_ai.tres"))
func team_of(k, team, x):
	var cost := float(load("res://data/units/%s.tres" % k).scrap_value)
	var n := maxi(1, roundi(COST / cost))
	var made := []
	for i in n:
		var u = UnitFactory.spawn(scene_of(k), team, Vector2(x + randf_range(-60, 60), (i - (n - 1) * 0.5) * 60.0 + randf_range(-10, 10)), SpawnLayers.units(tree), UnitFactory.ControllerKind.AI, profile_of(k))
		u.hull.rotation = 0.0 if x < 0 else PI
		made.append(u)
	return made
func value(us):
	var v := 0.0
	for u in us:
		if is_instance_valid(u) and not u.health.is_dead: v += u.stats.scrap_value * u.health.ratio()
	return v
func run():
	var a := OS.get_cmdline_user_args().slice(1)
	ProjectSettings.set_setting("gameplay/rules/speed_strategy", 1.0)
	var arena := Node2D.new()
	tree.root.add_child(arena); tree.current_scene = arena
	var ms = load("res://world/match_systems.tscn").instantiate(); arena.add_child(ms)
	for n in ["Hud", "Minimap", "PauseMenu", "GameOverScreen", "DebugHud", "AlertFeed"]: ms.get_node(n).process_mode = Node.PROCESS_MODE_DISABLED
	var pairs := []
	for i in HUMAN.size():
		for j in range(i + 1, HUMAN.size()): pairs.append([HUMAN[i], HUMAN[j]])
		for b in BROOD: pairs.append([HUMAN[i], b])
	var t0 := Time.get_ticks_msec()
	for p in pairs.size():
		if p % int(a[1]) != int(a[0]): continue
		var score := 0.0; var time := 0.0
		for s in int(a[2]):
			seed(1000 + s)
			# swap sides so neither gains from the side
			var left: String = pairs[p][s % 2]; var right: String = pairs[p][1 - s % 2]
			var l = team_of(left, Team.Id.BLUE, -420.0); var r = team_of(right, Team.Id.RED, 420.0)
			var lv = value(l); var rv = value(r)
			await tree.physics_frame
			for u in l: Brood.send(u, Vector2(420, 0))
			for u in r: Brood.send(u, Vector2(-420, 0))
			var f := 0
			while f < 60 * 50 and value(l) > 0.0 and value(r) > 0.0:
				await tree.physics_frame
				f += 1
			var d: float = value(l) / lv - value(r) / rv
			score += d if s % 2 == 0 else -d
			time += f / 60.0
			for u in l + r: if is_instance_valid(u): u.queue_free()
			for g in ["mines", "scrap_pickups", "scrap"]: for n in tree.get_nodes_in_group(g): n.queue_free()
			for i in 90: await tree.physics_frame
		print("RESULT %s %s %+.2f %.0f" % [pairs[p][0], pairs[p][1], score / int(a[2]), time / int(a[2])])
	print("DONE ", (Time.get_ticks_msec() - t0) / 1000.0)
	tree.quit()
