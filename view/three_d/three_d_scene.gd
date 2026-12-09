class_name ThreeDScene
extends FirstPersonView
## The 3D world of ThreeDView: FirstPersonView's mirror of the simulation,
## seen from one of ANGLES (Y cycles them). Add an entry for a new angle.
##
## An orthographic angle is the command view: the mouse is free, one art pixel
## covers the same ground as in the top-down sprites, and the camera snaps to
## that pixel grid so edges don't crawl. A captured angle follows behind the
## body: the mouse turns it and the keys move relative to it.

## name; ortho: command view, else a chase camera; pitch: degrees below level
## (ortho) or starting radians (chase); back/up: chase offset in metres.
const ANGLES: Array[Dictionary] = [
	{name = "command", ortho = true, pitch = 60.0},
	{name = "chase", ortho = false, pitch = -0.2, back = 13.0, up = 5.5},
]
## Chase camera pitch limits (radians) and field of view.
const CHASE_PITCH := Vector2(-0.7, 0.15)
const CHASE_FOV := 65.0
## Metres a command camera stands from what it looks at.
const BOOM := 300.0
## Height (m) of the map's boundary walls here (tall ones would hide the edge).
const BOUNDARY_HEIGHT := 3.0
## The boundary walls' colour, and how near (m) the chase camera names units.
const BOUNDARY_TILE := "tiles/boundary.png"
const NAME_RANGE := 25.0
## Step (m) of rays cast at the ground, and the highest ground (m) they expect.
const RAY_STEP := 0.5
const RAY_CEILING := 45.0

## Index into ANGLES.
var angle := 0

var _ground_material: ShaderMaterial
var _sun: DirectionalLight3D
var _environment: Environment
var _fog := FogTexture.new()
var _fog_connected := false
## Height (m) the command camera looks at, eased so cliffs don't jerk it.
var _focus_height := 0.0


func _ready() -> void:
	super()
	prefer_first_person = false
	for node in _world.get_children():
		if node is DirectionalLight3D:
			_sun = node
		elif node is WorldEnvironment:
			_environment = (node as WorldEnvironment).environment
	_sun.rotation_degrees = Vector3(-42.0, -135.0, 0.0)  # from the upper left, as the sprites are lit
	# Lit to show the art in its own colours: no tone curve, and a sunlit top
	# comes out about as drawn.
	_sun.light_energy = 0.6
	_sun.light_color = Color(1.0, 0.95, 0.86)
	_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_environment.ambient_light_color = Color(0.72, 0.78, 0.92)
	_environment.ambient_light_energy = 0.6
	_environment.glow_intensity = 0.4


func current() -> Dictionary:
	return ANGLES[angle]


## Whether a command (free mouse) angle is on screen.
func shows_command() -> bool:
	return _active and current().ortho


func immersive() -> bool:
	return _active and not current().ortho


func shows_canopy() -> bool:
	return false


func wants(body: Unit) -> bool:
	return body != null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("view_toggle") and not event.is_echo():
		set_angle((angle + 1) % ANGLES.size())
		get_viewport().set_input_as_handled()
	elif immersive() and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw + event.relative.x * mouse_sensitivity, -PI, PI)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, CHASE_PITCH.x, CHASE_PITCH.y)


func set_angle(index: int) -> void:
	angle = index
	var body := player()
	if not current().ortho:
		pitch = current().pitch
		if body:
			yaw = body.turret.global_rotation


func _process(delta: float) -> void:
	if _match_over and not current().ortho:
		set_angle(0)
	if not _active:
		_set_active(true)
	_hud_layer.visible = immersive()
	var paused := get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if immersive() and not paused else Input.MOUSE_MODE_VISIBLE
	if paused:
		return
	_time += delta
	var body := player()
	if body:
		_watch_body(body)
	_read_heights()
	_dress_ground()
	_connect_fog()
	_sync(null)  # the player's own body is in the picture too
	if current().ortho:
		_command_camera(delta)
	elif body:
		_chase_camera(body)
	_tune_labels()
	_effects.update(delta)
	for i in range(_damage.size() - 1, -1, -1):
		_damage[i].left -= delta
		if _damage[i].left <= 0.0:
			_damage.remove_at(i)


func _command_camera(delta: float) -> void:
	var view := WorldView.of(get_tree()) as ThreeDView
	if view == null or view.camera == null:
		return
	var center := view.camera.get_screen_center_position() + view.camera.offset
	_focus_height = lerpf(_focus_height, ground_y(center), 1.0 - exp(-3.0 * delta))
	var basis := Basis.from_euler(Vector3(-deg_to_rad(current().pitch), 0.0, 0.0))
	# As many metres top to bottom as the top-down view shows ground.
	var size: float = get_viewport().get_visible_rect().size.y / view.camera.zoom.x * SCALE
	var pixel := size / ART_ROWS
	var local := basis.inverse() * (_to_3d(center, _focus_height) + basis.z * BOOM)
	local.x = roundf(local.x / pixel) * pixel
	local.y = roundf(local.y / pixel) * pixel
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = size
	_camera.far = BOOM * 2.0
	_camera.transform = Transform3D(basis, basis * local)
	_camera.force_update_transform()
	_environment.fog_enabled = false
	_environment.glow_enabled = false
	_sun.directional_shadow_max_distance = BOOM + 150.0
	var origin := _screen_of(Vector2.ZERO, _focus_height)
	view.place_marks(Transform2D((_screen_of(Vector2(1000, 0), _focus_height) - origin) / 1000.0,
		(_screen_of(Vector2(0, 1000), _focus_height) - origin) / 1000.0, origin))


func _chase_camera(body: Unit) -> void:
	var forward := Vector2.from_angle(yaw)
	var behind: Vector2 = body.global_position - forward * (current().back / SCALE)
	var height := maxf(ground_y(body.global_position) + current().up, ground_y(behind) + 2.5)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = CHASE_FOV
	_camera.far = 500.0
	_camera.position = _to_3d(behind, height)
	_camera.rotation = Vector3(pitch, -yaw - PI * 0.5, 0.0)
	_environment.fog_enabled = true
	_environment.glow_enabled = true
	_sun.directional_shadow_max_distance = 130.0


## In the command view the sharp 2D marks replace the 3D tags, bars and hatch;
## from behind, only units close by keep their name tags.
func _tune_labels() -> void:
	var body := player()
	var command: bool = current().ortho
	for node: Node2D in _proxies:
		var unit := node as Unit
		if unit == null:
			continue
		var proxy: Node3D = _proxies[node]
		var near := not command and body != null and unit != body \
			and unit.global_position.distance_to(body.global_position) * SCALE <= NAME_RANGE
		for child in ["Empty", "Info", "Health"]:
			var label := proxy.get_node_or_null(child) as Node3D
			if label and not near:
				label.visible = false
		var hatch := proxy.get_node_or_null("Hull/Hatch") as Node3D
		if hatch:
			hatch.visible = not command and unit != body


## A scrap piece's own sprite, lying just over the ground.
static func _scrap_proxy(pick: int) -> Node3D:
	var root := Node3D.new()
	for layer in ["", "_glow"]:
		var texture := SpriteCatalog.texture("sprites/scrap_%d%s.png" % [pick, layer])
		if texture == null:
			continue
		var sprite := Sprite3D.new()
		sprite.texture = texture
		sprite.axis = Vector3.AXIS_Y
		sprite.pixel_size = SpriteCatalog.ART_PIXEL * SCALE
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.position.y = 0.5 if layer == "" else 0.52
		root.add_child(sprite)
	return root


func _make_proxy(node: Node2D) -> Node3D:
	if node is ScrapPickup:
		return _scrap_proxy(node.get_instance_id() % 3)
	var proxy := super(node)
	var block := node as Block
	if block and block.style == Block.Style.BOUNDARY:
		var mesh := proxy.get_child(0) as MeshInstance3D
		(mesh.mesh as BoxMesh).size.y = BOUNDARY_HEIGHT
		mesh.position.y = BOUNDARY_HEIGHT * 0.5
		var tile := SpriteCatalog.texture(BOUNDARY_TILE)
		if tile:
			var skin := StandardMaterial3D.new()
			skin.albedo_texture = tile
			skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			skin.uv1_triplanar = true
			skin.uv1_world_triplanar = true
			skin.uv1_scale = Vector3.ONE / (tile.get_width() * SpriteCatalog.ART_PIXEL * SCALE)
			mesh.material_override = skin
	return proxy


# --- Screen and ground --------------------------------------------------------

## Where the point at `height` (m) appears, in the game's screen coordinates.
func _screen_of(ground: Vector2, height: float) -> Vector2:
	return _camera.unproject_position(_to_3d(ground, height)) * _container.scale


func ground_to_screen(ground: Vector2) -> Vector2:
	return _screen_of(ground, ground_y(ground))


func screen_to_ground(screen: Vector2) -> Vector2:
	var art := screen / _container.scale
	return ray_ground(_camera.project_ray_origin(art), _camera.project_ray_normal(art), _heights)


func lift(point: Vector2) -> Vector2:
	var rise := (ground_y(point) - _focus_height) / SCALE
	return Vector2(0.0, -rise / tan(deg_to_rad(current().pitch)))


## The ground point (px) a downward ray in metres first meets; `field` may be
## null (flat ground). `skip` metres of the ray are passed over.
static func ray_ground(origin: Vector3, direction: Vector3, field: Heightfield, skip := 0.0) -> Vector2:
	if direction.y >= -0.001:
		var far := origin + direction * FAR_AIM * SCALE
		return Vector2(far.x, far.z) / SCALE
	var distance := maxf((RAY_CEILING - origin.y) / direction.y, skip)
	var hilly := field != null and not field.is_flat()
	if not hilly:
		var level := origin + direction * (-origin.y / direction.y)
		return Vector2(level.x, level.z) / SCALE
	while true:
		var at := origin + direction * distance
		var point := Vector2(at.x, at.z) / SCALE
		if at.y <= field.height_at(point) * SCALE or at.y < -RAY_CEILING:
			return point
		distance += RAY_STEP
	return Vector2.ZERO


func crosshair_ground() -> Vector2:
	if current().ortho:
		var view := WorldView.of(get_tree())
		return view.mouse_ground() if view else Vector2.ZERO
	var forward := -_camera.global_basis.z
	return ray_ground(_camera.global_position, forward, _heights, current().back)


func crosshair_distance_m() -> float:
	var body := player()
	if body == null or (-_camera.global_basis.z).y >= -0.001:
		return -1.0
	return body.global_position.distance_to(crosshair_ground()) * SCALE


# --- Ground -------------------------------------------------------------------

## Gives the hills (or the flat plane) the pixel-art ground.
func _dress_ground() -> void:
	if _ground_material or _heights == null:
		return
	_ground_material = ThreeDGround.material(_heights)
	for node in _world.get_children():
		var mesh := node as MeshInstance3D
		if mesh == null:
			continue
		if not _heights.is_flat() and mesh.mesh is ArrayMesh:
			mesh.mesh = FirstPersonTerrain.mesh(_heights, get_tree().get_nodes_in_group(TerrainZone.GROUP), ThreeDGround.zone_weights)
			mesh.material_override = _ground_material
		elif _heights.is_flat() and mesh == _plane:
			mesh.material_override = _ground_material


func _connect_fog() -> void:
	var visibility := Visibility.of(get_tree())
	if _fog_connected or visibility == null or _ground_material == null:
		return
	_fog_connected = true
	visibility.updated.connect(_on_fog_updated)


func _on_fog_updated(team: Team.Id) -> void:
	if team != Visibility.player_team(get_tree()):
		return
	var on := GameRules.fog_of_war()
	_ground_material.set_shader_parameter(&"fogged", on)
	if on:
		var grid := Visibility.of(get_tree()).grid(team)
		_fog.update(grid)
		var area := FogTexture.area_of(grid)
		_ground_material.set_shader_parameter(&"fog", _fog.texture)
		_ground_material.set_shader_parameter(&"fog_area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
