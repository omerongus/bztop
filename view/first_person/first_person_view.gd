class_name FirstPersonView
extends CanvasLayer
## First-person presentation for the pilot on foot (Y toggles it back to the
## top-down view). The simulation stays a 2D ground plane: this layer mirrors
## it into a 3D SubViewport every frame, between the world and the HUD, as
## proxies kept by Node2D (units, buildings, rocks, terrain, scrap, shots).
## Ground point (x, y) px maps to 3D (x, 0, y) * SCALE metres; a 2D heading
## a maps to a rotation of -a about Y.
##
## Input while active: the mouse is captured and turns the view (yaw is the
## pilot's aim); WASD moves relative to it (move_dir()); WorldView.mouse_on_ground
## returns the ground point under the crosshair, so aiming and the E order
## work unchanged. Explosions come through WorldView.effect().

## Group of the view (see of()).
const GROUP := "first_person_view"
## Metres per ground px.
const SCALE := 0.1
## Eye height of the pilot, in metres.
const EYE_HEIGHT := 1.7
## Group projectiles join so the view can mirror them.
const PROJECTILE_GROUP := "projectiles"
## Aim distance (px) when the crosshair points above the horizon.
const FAR_AIM := 2000.0

## Mouse look speed (radians per px).
@export var mouse_sensitivity := 0.0025
## Use first person whenever the player is on foot (Y toggles it).
@export var prefer_first_person := true

## Look direction: heading on the ground plane (radians, like a 2D angle)
## and pitch (radians, up is positive).
var yaw := 0.0
var pitch := 0.0

var _viewport: SubViewport
var _camera: Camera3D
var _world: Node3D
var _crosshair: Control
## Node2D -> its 3D proxy.
var _proxies := {}
## Materials by colour (shared).
var _materials := {}
var _active := false
var _match_over := false


## The view, or null.
static func of(tree: SceneTree) -> FirstPersonView:
	return tree.get_first_node_in_group(GROUP) as FirstPersonView if tree else null


## Whether the first-person view is on now.
static func is_on(tree: SceneTree) -> bool:
	var view := of(tree)
	return view != null and view._active


func _ready() -> void:
	add_to_group(GROUP)
	layer = 5  # above the 2D world, below the HUD (10)
	process_mode = Node.PROCESS_MODE_ALWAYS  # releases the mouse when paused
	EventBus.match_ended.connect(func(_w, _l): _match_over = true)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_viewport)
	_world = Node3D.new()
	_viewport.add_child(_world)
	_build_scene()
	_crosshair = FirstPersonCrosshair.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)
	_set_active(false)


func _build_scene() -> void:
	var env := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.18, 0.24, 0.34)
	sky_material.sky_horizon_color = Color(0.55, 0.52, 0.48)
	sky_material.ground_horizon_color = Color(0.3, 0.3, 0.28)
	sky_material.ground_bottom_color = Color(0.12, 0.12, 0.12)
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.48, 0.45)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.3
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_world.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	_world.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.near = 0.15  # less depth fighting between flat terrain and the ground
	_camera.far = 400.0
	_world.add_child(_camera)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1200, 1200)
	ground.mesh = plane
	ground.material_override = _ground_material()
	_world.add_child(ground)


func _ground_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec3 base_color = vec3(0.16, 0.17, 0.15);
uniform vec3 line_color = vec3(0.32, 0.34, 0.3);
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz / 10.0;
	vec2 g = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	ALBEDO = mix(base_color, line_color, line);
	ROUGHNESS = 1.0;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


# --- Control ------------------------------------------------------------------

## Movement for the pilot: `input` (WASD, y = -1 forward) turned into a
## ground direction relative to where the pilot looks.
func move_dir(input: Vector2) -> Vector2:
	var forward := Vector2.from_angle(yaw)
	var right := forward.rotated(PI * 0.5)  # clockwise on the y-down plane
	return (forward * -input.y + right * input.x).limit_length(1.0)


## Ground point under the crosshair (far ahead when looking above the horizon).
func crosshair_ground() -> Vector2:
	var body := _player()
	var origin := body.global_position if body else Vector2.ZERO
	var forward := Vector2.from_angle(yaw)
	if pitch >= -0.01:
		return origin + forward * FAR_AIM
	var distance := minf(EYE_HEIGHT / tan(-pitch) / SCALE, FAR_AIM)
	return origin + forward * distance


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("view_toggle") and not event.is_echo():
		prefer_first_person = not prefer_first_person
		get_viewport().set_input_as_handled()
	elif _active and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw + event.relative.x * mouse_sensitivity, -PI, PI)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -1.2, 1.0)


func _process(delta: float) -> void:
	var body := _player()
	var want := prefer_first_person and body != null and body.stats.on_foot and not _match_over
	if want != _active:
		if want:
			yaw = body.turret.global_rotation
			pitch = 0.0
		_set_active(want)
	if not _active:
		return
	var paused := get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		return
	_camera.position = _to_3d(body.global_position, EYE_HEIGHT)
	_camera.rotation = Vector3(pitch, -yaw - PI * 0.5, 0.0)
	_sync(body)
	_fade_effects(delta)
	_crosshair.queue_redraw()


func _set_active(active: bool) -> void:
	_active = active
	visible = active
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for proxy in _proxies.values():
			proxy.queue_free()
		_proxies.clear()


func _player() -> Unit:
	return get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit


# --- Mirroring the 2D world ---------------------------------------------------------

static func _to_3d(ground: Vector2, height := 0.0) -> Vector3:
	return Vector3(ground.x * SCALE, height, ground.y * SCALE)


func _sync(player: Unit) -> void:
	var seen := {}
	for group in [Unit.ALL_GROUP, Block.GROUP, TerrainZone.GROUP, ScrapPickup.GROUP, PROJECTILE_GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			if node == player or not node is Node2D or seen.has(node):
				continue
			seen[node] = true
			var proxy: Node3D = _proxies.get(node)
			if proxy == null:
				proxy = _make_proxy(node)
				_proxies[node] = proxy
				_world.add_child(proxy)
			_update_proxy(node, proxy)
	for node in _proxies.keys():
		if not seen.has(node):
			_proxies[node].queue_free()
			_proxies.erase(node)


func _make_proxy(node: Node2D) -> Node3D:
	if node is MobileBuilding:
		return _box_proxy(Vector3.ONE, Color.WHITE)
	if node is Unit:
		return FirstPersonProxies.unit(node as Unit, _material)
	if node is Block:
		var block := node as Block
		var height := 14.0 if block.style == Block.Style.BOUNDARY else 6.0
		var color := Color(0.12, 0.12, 0.14) if block.style == Block.Style.BOUNDARY else Color(0.45, 0.36, 0.28)
		var proxy := _box_proxy(Vector3(block.size.x * SCALE, height, block.size.y * SCALE), color)
		proxy.get_child(0).position.y = height * 0.5
		proxy.position = _to_3d(block.global_position)  # static: placed once here (see _update_proxy)
		return proxy
	if node is TerrainZone:
		return FirstPersonProxies.zone(node as TerrainZone, _material)
	if node is ScrapPickup:
		var scrap := _box_proxy(Vector3(0.5, 0.5, 0.5), Color(0.85, 0.75, 0.35))
		scrap.get_child(0).position.y = 0.3
		return scrap
	return FirstPersonProxies.shot(node as Projectile, _material)


func _box_proxy(size: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _material(color)
	root.add_child(mesh)
	return root


func _update_proxy(node: Node2D, proxy: Node3D) -> void:
	if node is TerrainZone or node is Block:
		return  # static: placed by _make_proxy / FirstPersonProxies.zone
	proxy.position = _to_3d(node.global_position)
	if node is MobileBuilding:
		var building := node as MobileBuilding
		var deployed := building.deploy_ratio()
		var footprint := building.size * SCALE
		var packed := Vector2.ONE * building.stats.radius * 2.0 * SCALE
		var size := packed.lerp(footprint, deployed)
		var height := lerpf(2.2, 5.0, deployed)
		var mesh := proxy.get_child(0) as MeshInstance3D
		(mesh.mesh as BoxMesh).size = Vector3(size.x, height, size.y)
		mesh.position.y = height * 0.5 + (1.0 - deployed) * 0.5
		mesh.material_override = _material(Team.color_of(building.team).darkened(0.2))
		proxy.visible = Visibility.player_sees_node(get_tree(), building)
		return
	if node is Unit:
		FirstPersonProxies.update_unit(node as Unit, proxy, _material)
		proxy.visible = Visibility.player_sees_node(get_tree(), node)
		return
	if node is Projectile:
		var shot := node as Projectile
		proxy.position.y = 1.2 + shot.altitude() * SCALE
		proxy.rotation.y = -shot.rotation
		proxy.visible = Visibility.player_sees(get_tree(), shot.global_position)
		return
	proxy.visible = Visibility.player_sees(get_tree(), node.global_position)


func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = material
	return _materials[key]


# --- Effects ------------------------------------------------------------------------

## A flash and a fading ball of light at a ground point (WorldView.effect()).
func spawn_effect(_kind: StringName, ground_pos: Vector2, params: Dictionary) -> void:
	if not _active:
		return
	var radius: float = params.get("radius", 20.0) * SCALE
	var color: Color = params.get("color", Color(1, 0.7, 0.3))
	var duration: float = params.get("duration", 0.4)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	ball.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	ball.material_override = material
	ball.position = _to_3d(ground_pos, radius)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = radius * 6.0
	light.light_energy = 3.0
	ball.add_child(light)
	ball.set_meta(&"life", duration)
	ball.set_meta(&"duration", duration)
	ball.add_to_group(&"fp_effects")
	_world.add_child(ball)


func _fade_effects(delta: float) -> void:
	for ball in get_tree().get_nodes_in_group(&"fp_effects"):
		var life: float = ball.get_meta(&"life") - delta
		ball.set_meta(&"life", life)
		var k: float = life / ball.get_meta(&"duration")
		if k <= 0.0:
			ball.queue_free()
			continue
		ball.scale = Vector3.ONE * (2.0 - k)
		(ball.material_override as StandardMaterial3D).albedo_color.a = k
		(ball.get_child(0) as OmniLight3D).light_energy = 3.0 * k
