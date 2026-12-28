extends Node
## A pilot with human-like aim against one enemy tank that hunts it.
## args: hatch_radius zoom trials
class Shooter extends Controller:
	var foe; var err := 0.0; var off := Vector2.ZERO; var t := 0.0; var hist := []
	func update_intent(u, delta):
		if not is_instance_valid(foe): fire_primary = false; return
		t -= delta
		if t <= 0.0:
			t = 0.35; off = Vector2(randfn(0, err), randfn(0, err))
		hist.append(foe.cockpit.hatch_position())
		if hist.size() > 12: hist.pop_front()  # 0.2 s of reaction
		var vel: Vector2 = (hist[-1] - hist[0]) / (hist.size() / 60.0) if hist.size() > 2 else Vector2.ZERO
		var flight: float = u.global_position.distance_to(hist[0]) / 1900.0
		aim_point = hist[0] + vel * (0.2 + flight) + off
		fire_primary = true
func _ready(): run.call_deferred()
func run():
	var tree := get_tree(); var a := OS.get_cmdline_user_args().slice(1)
	ProjectSettings.set_setting("gameplay/rules/speed_strategy", 1.0)
	var arena := Node2D.new(); tree.root.add_child(arena); tree.current_scene = arena
	var ms = load("res://world/match_systems.tscn").instantiate(); arena.add_child(ms)
	for kind in ["tank", "heavy_tank"]:
		for dist in [250.0, 400.0]:
			var won := 0; var time := 0.0; var shots := 0
			for k in int(a[2]):
				seed(k + 1)
				var layer = SpawnLayers.units(tree)
				var p = UnitFactory.spawn(load("res://units/pilot.tscn"), 1, Vector2.ZERO, layer)
				var s := Shooter.new(); s.err = 5.0 / float(a[1])
				var foe = UnitFactory.spawn(load("res://units/%s.tscn" % kind), 2, Vector2.from_angle(randf() * TAU) * dist, layer, UnitFactory.ControllerKind.AI, load("res://data/ai/default_ai.tres"))
				foe.cockpit.hatch_radius = float(a[0]); s.foe = foe
				p.set_controller(s)
				Brood.send(foe, Vector2.ZERO)
				var n := [0]; p.primary.fired.connect(func(_w, _d): n[0] += 1)
				var f := 0
				while f < 900 and is_instance_valid(p) and is_instance_valid(foe) and foe.controller:
					await tree.physics_frame; f += 1
				if is_instance_valid(foe) and foe.controller == null: won += 1; time += f / 60.0; shots += n[0]
				for u in [p, foe]: if is_instance_valid(u): u.queue_free()
				for i in 5: await tree.physics_frame
			print("RESULT hatch %s zoom %s %s from %d px: sniped %d/%s, %.1f s, %.1f shots" % [a[0], a[1], kind, dist, won, a[2], time / maxi(won, 1), shots / float(maxi(won, 1))])
	tree.quit()
