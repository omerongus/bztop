class_name FirstPersonView
extends CanvasLayer
## First-person presentation: the pilot on foot (on by default) and,
## optionally, the cockpit of the vehicle the player drives (Y toggles
## either). The simulation stays a 2D ground plane: this layer mirrors it into
## a 3D SubViewport every frame, between the world and the HUD, as proxies
## kept by Node2D (units, buildings, rocks, terrain, scrap, shots). Ground
## point (x, y) px maps to 3D (x, 0, y) * SCALE metres; a 2D heading a maps to
## a rotation of -a about Y. The look (sky, light, ground, CRT pass) is
## FirstPersonLook; shapes are FirstPersonProxies; explosions and muzzle
## flashes FirstPersonEffects; the overlay FirstPersonHud.
##
## Input while active: the mouse is captured and turns the view (yaw is the
## aim); WASD moves relative to it (move_dir()); WorldView.mouse_on_ground
## returns the ground point under the crosshair, so aiming and the E order
## work unchanged. Explosions come through WorldView.effect().

## Group of the view (see of()).
const GROUP := "first_person_view"
## Height in pixels of the 3D picture (the same art pixels as the top-down view).
const ART_ROWS := 360
## Metres per ground px.
const SCALE := 0.1
## Eye height of the pilot, in metres.
const EYE_HEIGHT := 1.7
## Group projectiles join so the view can mirror them.
const PROJECTILE_GROUP := "projectiles"
## Aim distance (px) when the crosshair points above the horizon.
const FAR_AIM := 2000.0
## Units closer than this (m) show their name (and health when damaged).
const INFO_RANGE := 70.0
## A structure's weapon range ring shows within this many times its range.
const RING_SHOW := 1.6
## Seconds a unit flashes white when hit.
const FLASH_TIME := 0.1

## Step (px) of the crosshair's search over hilly ground.
const AIM_STEP := 12.0

## Mouse look speed (radians per px).
@export var mouse_sensitivity := 0.0025
## Use first person whenever the player is on foot (Y toggles it).
@export var prefer_first_person := true
## Use the cockpit view while driving a vehicle (Y toggles it).
@export var cockpit_view := false

## Look direction: heading on the ground plane (radians, like a 2D angle)
## and pitch (radians, up is positive).
var yaw := 0.0
var pitch := 0.0

var _viewport: SubViewport
var _container: SubViewportContainer
var _hud_layer: CanvasLayer
var _camera: Camera3D
var _world: Node3D
## The flat ground plane, replaced by the relief mesh on hilly maps.
var _plane: MeshInstance3D
## The map's height field once looked at (null = not yet).
var _heights: Heightfield
var _effects: FirstPersonEffects
var _hud: FirstPersonHud
## Node2D -> its 3D proxy.
var _proxies := {}
## Materials by colour (shared).
var _materials := {}
var _active := false
var _match_over := false
## Seconds since the view started (scaled game time).
var _time := 0.0
## Unit -> _time of its last hit (for the white flash).
var _hit_at := {}
## _time of the player's last hit on someone (hit marker).
var _hit_marker_at := -10.0
## Damage arcs: [{bearing: radians (2D heading toward the attacker), left: s}].
var _damage := []
## The body whose damage is watched for damage arcs.
var _watched_body: Unit
## Units whose damage is already connected (instance id -> true).
var _watched := {}


## The view, or null.
static func of(tree: SceneTree) -> FirstPersonView:
	return tree.get_first_node_in_group(GROUP) as FirstPersonView if tree else null


## Whether the view has the mouse now (first person, or a chase camera).
static func is_on(tree: SceneTree) -> bool:
	var view := of(tree)
	return view != null and view.immersive()


## Whether this view has taken over the controls.
func immersive() -> bool:
	return _active


## Whether a vehicle's canopy frames the picture.
func shows_canopy() -> bool:
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 5  # above the 2D world, below the HUD (10)
	process_mode = Node.PROCESS_MODE_ALWAYS  # releases the mouse when paused
	EventBus.match_ended.connect(func(_w, _l): _match_over = true)
	_container = SubViewportContainer.new()
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_container.add_child(_viewport)
	get_viewport().size_changed.connect(_fit_viewport)
	_fit_viewport()
	_world = Node3D.new()
	_viewport.add_child(_world)
	_build_scene()
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 7  # sharp, above the screen effects (6)
	add_child(_hud_layer)
	_hud = FirstPersonHud.new()
	_hud.view = self
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud)
	_set_active(false)


## The 3D world is drawn ART_ROWS pixels high and scaled up without smoothing.
func _fit_viewport() -> void:
	var size := get_viewport().get_visible_rect().size
	if size.y <= 0.0:
		return
	var art := Vector2i(maxi(roundi(ART_ROWS * size.x / size.y), 1), ART_ROWS)
	_viewport.size = art
	_container.size = Vector2(art)
	_container.scale = size / Vector2(art)


func _build_scene() -> void:
	var world_env := WorldEnvironment.new()
	world_env.environment = FirstPersonLook.environment()
	_world.add_child(world_env)
	_world.add_child(FirstPersonLook.sun())
	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.near = 0.15  # less depth fighting between flat terrain and the ground
	_camera.far = 400.0
	_world.add_child(_camera)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1200, 1200)
	ground.mesh = plane
	ground.material_override = FirstPersonLook.ground_material()
	_world.add_child(ground)
	_plane = ground
	_effects = FirstPersonEffects.new()
	_world.add_child(_effects)


# --- Control ------------------------------------------------------------------

## Movement for the player: `input` (WASD, y = -1 forward) turned into a
## ground direction relative to where the view looks.
func move_dir(input: Vector2) -> Vector2:
	var forward := Vector2.from_angle(yaw)
	var right := forward.rotated(PI * 0.5)  # clockwise on the y-down plane
	return (forward * -input.y + right * input.x).limit_length(1.0)


## Builds the hilly ground the first time it is needed.
func _read_heights() -> void:
	if _heights:
		return
	_heights = Terrain.heights(get_tree())
	if _heights == null or _heights.is_flat():
		return
	var hills := MeshInstance3D.new()
	hills.mesh = FirstPersonTerrain.mesh(_heights, get_tree().get_nodes_in_group(TerrainZone.GROUP))
	var look := FirstPersonLook.ground_material()
	look.set_shader_parameter(&"paint", 1.0)
	hills.material_override = look
	_world.add_child(hills)
	_plane.visible = false


## Altitude (m) of the ground at the point.
func ground_y(point: Vector2) -> float:
	return _heights.height_at(point) * SCALE if _heights else 0.0


## First point along the view ray that meets the hills, or Vector2.INF.
func _ray_hit() -> Vector2:
	var body := player()
	if body == null or _heights == null or _heights.is_flat():
		return Vector2.INF
	var eye := ground_y(body.global_position) + eye_height(body)
	var forward := Vector2.from_angle(yaw)
	var distance := AIM_STEP
	while distance < FAR_AIM:
		var point := body.global_position + forward * distance
		if eye + tan(pitch) * distance * SCALE <= ground_y(point):
			return point
		distance += AIM_STEP
	return Vector2.INF


## Ground point under the crosshair (far ahead when looking above the horizon).
func crosshair_ground() -> Vector2:
	var hit := _ray_hit()
	if hit != Vector2.INF:
		return hit
	var body := player()
	var origin := body.global_position if body else Vector2.ZERO
	var forward := Vector2.from_angle(yaw)
	if pitch >= -0.01 or (_heights and not _heights.is_flat()):
		return origin + forward * FAR_AIM
	var distance := minf(eye_height(body) / tan(-pitch) / SCALE, FAR_AIM)
	return origin + forward * distance


## Distance (m) to the ground under the crosshair, or -1 above the horizon.
func crosshair_distance_m() -> float:
	var body := player()
	var hilly := _heights != null and not _heights.is_flat()
	if body == null or (_ray_hit() == Vector2.INF if hilly else pitch >= -0.01):
		return -1.0
	return body.global_position.distance_to(crosshair_ground()) * SCALE


## Eye height (m) in `body`: a standing pilot, or the top of a vehicle's hull.
static func eye_height(body: Unit) -> float:
	if body == null or body.stats.on_foot:
		return EYE_HEIGHT
	return FirstPersonProxies.HOVER + body.stats.radius * SCALE * 0.9 + 0.5


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("view_toggle") and not event.is_echo():
		var body := player()
		if body and not body.stats.on_foot:
			cockpit_view = not cockpit_view
		else:
			prefer_first_person = not prefer_first_person
		get_viewport().set_input_as_handled()
	elif _active and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw + event.relative.x * mouse_sensitivity, -PI, PI)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -1.2, 1.0)


## Whether first person is wanted for `body` now.
func wants(body: Unit) -> bool:
	if body == null or _match_over:
		return false
	return prefer_first_person if body.stats.on_foot else cockpit_view


func _process(delta: float) -> void:
	var body := player()
	var want := wants(body)
	if want != _active:
		if want:
			yaw = body.turret.global_rotation
			pitch = 0.0 if body.stats.on_foot else -0.06
		_set_active(want)
	if not _active:
		return
	var paused := get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		return
	var scaled := delta  # _process delta already follows Engine.time_scale
	_time += scaled
	_watch_body(body)
	_read_heights()
	var eye := _to_3d(body.global_position, eye_height(body))
	if not body.stats.on_foot:  # sit at the hatch, near the front of the hull
		var hatch := body.cockpit.hatch_position() if body.cockpit else body.global_position
		eye = _to_3d(hatch, eye_height(body))
	eye.y += ground_y(body.global_position)
	_camera.position = eye
	_camera.rotation = Vector3(pitch, -yaw - PI * 0.5, 0.0)
	_sync(body)
	_effects.update(scaled)
	for i in range(_damage.size() - 1, -1, -1):
		_damage[i].left -= scaled
		if _damage[i].left <= 0.0:
			_damage.remove_at(i)


func _set_active(active: bool) -> void:
	_active = active
	visible = active
	if _hud_layer:
		_hud_layer.visible = active
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for proxy in _proxies.values():
			proxy.queue_free()
		_proxies.clear()
		_damage.clear()


## The body the player controls, or null.
func player() -> Unit:
	return get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit


# --- Feedback (read by FirstPersonHud) ------------------------------------------------

## Seconds left of the hit marker (0 = none).
func hit_marker_left() -> float:
	return maxf(FirstPersonHud.HIT_TIME - (_time - _hit_marker_at), 0.0)


## Live damage arcs: [{bearing, left}].
func damage_arcs() -> Array:
	return _damage


## The closest structure whose weapon range the player is inside:
## {name: "RED SENTRY", distance: m}, or {} when safe.
func threat() -> Dictionary:
	var body := player()
	if body == null:
		return {}
	var best := {}
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit == null or not _hostile(body, unit) or not Visibility.player_sees_node(get_tree(), unit):
			continue
		var reach := FirstPersonProxies.threat_range(unit)
		var distance := unit.global_position.distance_to(body.global_position)
		if reach > 0.0 and distance <= reach and (best.is_empty() or distance * SCALE < best.distance):
			best = {name = AlertMonitor.describe(unit).to_upper(), distance = distance * SCALE}
	return best


## Whether `unit` is on a team that fights `body` (its real team: a
## disguise fools the AI, not the warnings).
static func _hostile(body: Unit, unit: Unit) -> bool:
	return unit.team != body.team and unit.team != Team.Id.NEUTRAL


func _watch_body(body: Unit) -> void:
	if body == _watched_body:
		return
	_watched_body = body
	_watch(body)


## Hit flashes, the hit marker and damage arcs all come from health.damaged.
func _watch(unit: Unit) -> void:
	if unit.health and not _watched.has(unit.get_instance_id()):
		_watched[unit.get_instance_id()] = true
		unit.health.damaged.connect(_on_damaged.bind(unit))


func _on_damaged(_amount: float, source: Node, unit: Unit) -> void:
	if not _active or not is_instance_valid(unit):
		return
	_hit_at[unit] = _time
	var body := player()
	if body == null:
		return
	if is_instance_valid(source) and source == body and unit != body:
		_hit_marker_at = _time
	if unit == body and is_instance_valid(source) and source is Node2D:
		_damage.append({bearing = ((source as Node2D).global_position - body.global_position).angle(), left = FirstPersonHud.DAMAGE_TIME})


# --- Mirroring the 2D world ---------------------------------------------------------

static func _to_3d(ground: Vector2, height := 0.0) -> Vector3:
	return Vector3(ground.x * SCALE, height, ground.y * SCALE)


func _sync(player_body: Unit) -> void:
	var seen := {}
	for group in [Unit.ALL_GROUP, Block.GROUP, TerrainZone.GROUP, ScrapPickup.GROUP, Mine.GROUP, PROJECTILE_GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			if node == player_body or not node is Node2D or seen.has(node):
				continue
			seen[node] = true
			var proxy: Node3D = _proxies.get(node)
			if proxy == null:
				proxy = _make_proxy(node)
				_proxies[node] = proxy
				_world.add_child(proxy)
				if node is Unit:
					_watch(node as Unit)
				elif node is Projectile:
					_on_shot_made(node as Projectile)
			_update_proxy(node, proxy)
	for node in _proxies.keys():
		if not seen.has(node):
			_proxies[node].queue_free()
			_proxies.erase(node)
			_hit_at.erase(node)


## A new shot near its barrel gets a muzzle flash.
func _on_shot_made(shot: Projectile) -> void:
	if shot.traveled < 60.0 and Visibility.player_sees(get_tree(), shot.global_position):
		_effects.muzzle_flash(_to_3d(shot.global_position, ground_y(shot.global_position) + 1.2 + shot.altitude() * SCALE), shot.data.projectile_color)


func _make_proxy(node: Node2D) -> Node3D:
	if node is MobileBuilding:
		return FirstPersonProxies.building(node as MobileBuilding, _material)
	if node is Unit:
		return FirstPersonProxies.unit(node as Unit, _material)
	if node is Block:
		var block := node as Block
		var height := 14.0 if block.style == Block.Style.BOUNDARY else 6.0
		var color := Color(0.09, 0.09, 0.13) if block.style == Block.Style.BOUNDARY else Color(0.19, 0.2, 0.24)
		var proxy := _box_proxy(Vector3(block.size.x * SCALE, height, block.size.y * SCALE), color)
		proxy.get_child(0).position.y = height * 0.5
		proxy.position = _to_3d(block.global_position, ground_y(block.global_position))  # static: placed once here (see _update_proxy)
		return proxy
	if node is TerrainZone:
		if _heights and not _heights.is_flat() and (node as TerrainZone).type.passability != TerrainType.Passability.BLOCKS_ALL:
			return Node3D.new()  # painted into the hilly ground's colours
		return FirstPersonProxies.zone(node as TerrainZone, _material)
	if node is Mine:
		return FirstPersonProxies.mine(Team.color_of((node as Mine).team), _material)
	if node is ScrapPickup:
		return FirstPersonProxies.scrap(_material)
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
	proxy.position = _to_3d(node.global_position, ground_y(node.global_position))
	if node is Unit:
		var unit := node as Unit
		var seen := Visibility.player_sees_node(get_tree(), unit)
		proxy.visible = seen
		if not seen:
			return
		var body := player()
		var distance := unit.global_position.distance_to(body.global_position) * SCALE if body else INF
		var state := {
			time = _time,
			flash = _time - float(_hit_at.get(unit, -10.0)) < FLASH_TIME,
			info = distance <= INFO_RANGE,
		}
		if _heights and not _heights.is_flat() and not unit is MobileBuilding:  # lean with the slope
			var rise := _heights.gradient_at(unit.global_position)
			proxy.quaternion = Quaternion(Vector3.UP, Vector3(-rise.x, 1.0, -rise.y).normalized())
		if unit is MobileBuilding:
			FirstPersonProxies.update_building(unit as MobileBuilding, proxy, state)
			return
		var reach := FirstPersonProxies.threat_range(unit) * SCALE
		state.ring = reach > 0.0 and body != null and _hostile(body, unit) and distance <= reach * RING_SHOW
		FirstPersonProxies.update_unit(unit, proxy, _material, state)
		return
	if node is Projectile:
		var shot := node as Projectile
		proxy.position.y += 1.2 + shot.altitude() * SCALE
		proxy.rotation.y = -shot.rotation
		proxy.visible = Visibility.player_sees(get_tree(), shot.global_position)
		return
	if node is Mine:
		var mine := node as Mine
		proxy.visible = mine.seen_by(Visibility.player_team(get_tree()))
		(proxy.get_node("Light") as Node3D).visible = not mine.is_armed() or fmod(_time, 1.0) < 0.3
		return
	proxy.rotation.y = float(node.get_instance_id() % 628) / 100.0  # scrap: each piece turned its own way
	proxy.visible = Visibility.player_sees(get_tree(), node.global_position)


func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.75
		material.metallic = 0.15
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = material
	return _materials[key]


# --- Effects ------------------------------------------------------------------------

## An explosion at a ground point (WorldView.effect()).
func spawn_effect(_kind: StringName, ground_pos: Vector2, params: Dictionary) -> void:
	if not _active or not Visibility.player_sees(get_tree(), ground_pos):
		return
	var radius: float = params.get("radius", 20.0) * SCALE
	var color: Color = params.get("color", Color(1, 0.7, 0.3))
	var duration: float = params.get("duration", 0.4)
	_effects.explosion(_to_3d(ground_pos, ground_y(ground_pos)), radius, color, duration)
