class_name FirstPersonEffects
extends Node3D
## Short-lived 3D effects of the first-person view, built from simple meshes
## (no particle systems): explosions (flash, fireball, shock ring, debris
## and smoke for big ones; a spark burst for small hits) and muzzle flashes.
## Each piece is a "particle": a mesh with a velocity, gravity, a life and a
## way to fade (see _particle). FirstPersonView calls update() each frame.

## Explosions at least this big (radius, m) get debris, smoke and a ring.
const BIG := 2.0
## Downward pull on debris and sparks (m/s²).
const GRAVITY := 14.0
## Kinds of fading.
enum Fade { FLASH, FIREBALL, RING, SMOKE, DEBRIS }

## Live particles: {node, velocity, gravity, life, duration, fade, size}.
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


## An explosion at `at` (metres, on the ground) of `radius` m.
func explosion(at: Vector3, radius: float, color: Color, duration: float) -> void:
	radius = maxf(radius, 0.4)
	var hot := color.lerp(Color(1.0, 0.75, 0.35), 0.5)
	var flash := _ball(hot.lightened(0.4), radius * 0.6, true)
	flash.position = at + Vector3.UP * radius * 0.5
	_particle(flash, Vector3.ZERO, 0.0, minf(duration, 0.18), Fade.FLASH, radius * 0.6)
	var light := OmniLight3D.new()
	light.light_color = hot
	light.omni_range = radius * 7.0
	light.light_energy = 4.0
	flash.add_child(light)
	if radius < BIG:  # a hit: sparks
		for i in 6:
			var spark := _ball(hot.lightened(0.3), 0.06, true)
			spark.position = at + Vector3.UP * 0.6
			_particle(spark, _random_dir(0.4) * _rng.randf_range(4.0, 9.0), GRAVITY, _rng.randf_range(0.25, 0.45), Fade.DEBRIS, 0.06)
		return
	var fireball := _ball(hot, radius * 0.5, true)
	fireball.position = at + Vector3.UP * radius * 0.4
	_particle(fireball, Vector3.UP * 1.5, 0.0, duration + 0.25, Fade.FIREBALL, radius * 0.5)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = FirstPersonLook.fading(Color(hot, 0.7), true)
	ring.position = at + Vector3.UP * 0.25
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_particle(ring, Vector3.ZERO, 0.0, 0.45, Fade.RING, radius * 2.2)
	for i in 8:
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * _rng.randf_range(0.12, 0.3) * clampf(radius / 3.0, 0.6, 1.6)
		chunk.mesh = box
		chunk.material_override = FirstPersonLook.glow(Color(0.25, 0.18, 0.12).lerp(hot, 0.4), 1.0)
		chunk.position = at + Vector3.UP * 0.6
		add_child(chunk)
		_particle(chunk, _random_dir(0.6) * _rng.randf_range(6.0, 12.0), GRAVITY, _rng.randf_range(0.7, 1.1), Fade.DEBRIS, 1.0)
	for i in 3:
		var smoke := _ball(Color(0.16, 0.15, 0.14, 0.6), radius * 0.4, false)
		smoke.position = at + Vector3(_rng.randf_range(-0.5, 0.5), radius * 0.3, _rng.randf_range(-0.5, 0.5)) * radius
		_particle(smoke, Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.2, 2.2), _rng.randf_range(-0.4, 0.4)), 0.0,
			_rng.randf_range(1.4, 2.0), Fade.SMOKE, radius * 0.4)


## A short flash where a shot leaves the barrel.
func muzzle_flash(at: Vector3, color: Color) -> void:
	var flash := _ball(color.lightened(0.5), 0.35, true)
	flash.position = at
	_particle(flash, Vector3.ZERO, 0.0, 0.07, Fade.FLASH, 0.35)


## Moves and fades every particle; frees the finished ones.
func update(delta: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		var node: MeshInstance3D = p.node
		p.life -= delta
		if p.life <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_particles.remove_at(i)
			continue
		p.velocity.y -= p.gravity * delta
		node.position += p.velocity * delta
		var k: float = p.life / p.duration  # 1 -> 0
		var material := node.material_override as StandardMaterial3D
		match p.fade:
			Fade.FLASH:
				node.scale = Vector3.ONE * (1.0 + (1.0 - k) * 1.5)
				material.albedo_color.a = k
				if node.get_child_count() > 0:
					(node.get_child(0) as OmniLight3D).light_energy = 4.0 * k
			Fade.FIREBALL:
				node.scale = Vector3.ONE * (1.0 + (1.0 - k) * 1.6)
				material.albedo_color = Color(material.albedo_color.lerp(Color(0.5, 0.15, 0.05), delta * 3.0), k * k)
			Fade.RING:
				node.scale = Vector3(p.size, 1.0, p.size) * (0.2 + (1.0 - k))
				material.albedo_color.a = k * 0.7
			Fade.SMOKE:
				node.scale = Vector3.ONE * (1.0 + (1.0 - k) * 2.2)
				material.albedo_color.a = 0.55 * k
			Fade.DEBRIS:
				node.rotation += Vector3(7.0, 5.0, 3.0) * delta
				if node.position.y < 0.1:  # bounce off the ground, losing speed
					node.position.y = 0.1
					p.velocity = Vector3(p.velocity.x * 0.5, absf(p.velocity.y) * 0.3, p.velocity.z * 0.5)
				if k < 0.3:
					node.scale = Vector3.ONE * (k / 0.3)


## Live particles (for tests).
func count() -> int:
	return _particles.size()


func _particle(node: MeshInstance3D, velocity: Vector3, gravity: float, duration: float, fade: Fade, size: float) -> void:
	if node.get_parent() == null:
		add_child(node)
	_particles.append({node = node, velocity = velocity, gravity = gravity, life = duration, duration = duration, fade = fade, size = size})


func _ball(color: Color, radius: float, additive: bool) -> MeshInstance3D:
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	ball.mesh = sphere
	ball.material_override = FirstPersonLook.fading(color, additive)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	return ball


## A random direction in the upper hemisphere, at least `min_up` upward.
func _random_dir(min_up: float) -> Vector3:
	var angle := _rng.randf() * TAU
	var up := _rng.randf_range(min_up, 1.0)
	var flat := sqrt(1.0 - up * up)
	return Vector3(cos(angle) * flat, up, sin(angle) * flat)
