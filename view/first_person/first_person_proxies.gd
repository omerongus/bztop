class_name FirstPersonProxies
## Builds the 3D stand-ins FirstPersonView shows for 2D entities, in the
## FirstPersonLook style: olive military armour with glowing team trims.
## Each unit's silhouette comes from its UnitStats look (hull_shape: hover
## wedge, chamfered box, bunker, pad tower, pilot; top_part: turret, twin
## guns, rocket pod, artillery tube, hopper, crane, dish, rifle), so units
## can be told apart at a glance. Terrain zones are flat or extruded
## polygons, shots glowing tracers or shells. `material` is a
## Callable(Color) -> Material shared by the view.
##
## A unit proxy has the children "Hull" and "Turret" (rotated each frame),
## "Empty" and "Info" (labels), "Health" (a billboard bar) and, for armed
## structures, "Range" (a ring on the ground at weapon range).

const S := FirstPersonView.SCALE
## Height (m) a hover vehicle's belly floats at.
const HOVER := 0.35
## Plain armour colour, tinted toward the team colour.
const ARMOUR := Color(0.27, 0.29, 0.24)
## How much of the team colour the armour takes.
const TEAM_TINT := 0.3
## Billboard health bar: green to red by `ratio`, faces the camera.
const BAR_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float ratio = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 uv = UV;
	bool border = uv.x < 0.02 || uv.x > 0.98 || uv.y < 0.12 || uv.y > 0.88;
	vec3 fill = mix(vec3(1.0, 0.3, 0.2), vec3(0.45, 1.0, 0.55), clamp((ratio - 0.25) * 2.0, 0.0, 1.0));
	vec3 col = border ? vec3(0.05) : (uv.x < ratio ? fill : vec3(0.1, 0.12, 0.1));
	ALBEDO = col;
	ALPHA = border ? 0.9 : 0.85;
}
"""

static var _bar_shader: Shader


# --- Units --------------------------------------------------------------------

## Proxy of a unit (see the class comment for its children).
static func unit(u: Unit, material: Callable) -> Node3D:
	return build(u.stats, u.is_mobile(), u.look_team(), u.cockpit, threat_range(u), material)


## Adds the pixel-art model of `art` in `layer` under `parent` (the same part
## list as the sprites), or returns null when there is none.
static func _model(parent: Node3D, art: String, layer: String, team: Team.Id) -> MeshInstance3D:
	var mesh := PixelModels.mesh(art, layer, team)
	if mesh == null:
		return null
	var instance := MeshInstance3D.new()
	instance.name = "Model"
	instance.mesh = mesh
	parent.add_child(instance)
	return instance


## Proxy from data: the unit's look (`stats`), whether it moves, the team it
## shows, its cockpit (or null) and its threat range in px (0 = no ring).
static func build(stats: UnitStats, mobile: bool, look_team: Team.Id, cockpit: Cockpit, reach: float, material: Callable) -> Node3D:
	var root := Node3D.new()
	var r := stats.radius * S
	var team := Team.color_of(look_team)
	var armour := armour_color(look_team)
	var hull := Node3D.new()
	hull.name = "Hull"
	root.add_child(hull)
	var turret := Node3D.new()
	turret.name = "Turret"
	root.add_child(turret)
	var paint: Array[MeshInstance3D] = []
	var top := 0.0  # where the top part sits
	var art := SpriteCatalog.art_name(stats.resource_path.get_file().get_basename())
	var models: Array[MeshInstance3D] = []
	var body_model := _model(hull, art, "hull", look_team)
	if body_model:
		models.append(body_model)
		top = body_model.mesh.get_aabb().end.y
		if mobile and not stats.on_foot:
			_hover_glow(hull, r, team)  # the lift fans light the ground
		var gun := _model(turret, art, "top", look_team)
		if gun:
			models.append(gun)
			top = maxf(top, gun.mesh.get_aabb().end.y)
	elif stats.on_foot:
		top = _pilot(hull, r, armour, team, material, paint)
	elif stats.hull_shape == UnitStats.HullShape.PAD:
		top = _tower(hull, stats, r, armour, team, material, paint)
	elif not mobile:
		top = _bunker(hull, r, armour, team, material, paint)
	elif stats.hull_shape == UnitStats.HullShape.BOX:
		top = _hover_box(hull, r, armour, team, material, paint)
	else:
		top = _hover_wedge(hull, r, armour, team, material, paint)
	if models.is_empty():
		turret.position.y = top
		_top_part(turret, stats, r, armour, team, material, paint)
	root.set_meta(&"models", models)
	if cockpit:
		var hatch := _mesh(_sphere(cockpit.hatch_radius * S * 1.15, 0.6), FirstPersonLook.glow(Color(0.65, 0.95, 1.0), 1.4))
		hatch.name = "Hatch"
		var off := cockpit.hatch_offset * r
		hatch.position = Vector3(off.x, top - 0.02, off.y)
		hull.add_child(hatch)
	root.set_meta(&"paint", paint)
	var empty_label := _label("Empty", "EMPTY", top + r + 0.6, Color(0.85, 0.85, 0.85), 32)
	empty_label.offset = Vector2(0, 40)  # a line above the name, at any distance
	root.add_child(empty_label)
	var info := _label("Info", stats.display_name.to_upper(), top + r + 0.6, team.lightened(0.3), 32)
	root.add_child(info)
	var bar := _mesh(_quad(Vector2(maxf(r * 1.4, 1.0), 0.14)), _health_bar_material())
	bar.name = "Health"
	bar.position.y = top + r + 0.3
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bar)
	if reach > 0.0:
		var ring := _mesh(_ring(reach * S, 0.18), FirstPersonLook.fading(Color(FirstPersonLook.HUD_RED, 0.55), true))
		ring.name = "Range"
		ring.position.y = 0.2
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		root.add_child(ring)
	return root


## Per-frame state of a unit proxy. `state`: flash (bool, just hit), info
## (bool, show name and damaged health), ring (bool, show the weapon range),
## time (s, for the hatch pulse).
static func update_unit(u: Unit, proxy: Node3D, material: Callable, state: Dictionary) -> void:
	proxy.get_node("Hull").rotation.y = -u.hull.global_rotation
	proxy.get_node("Turret").rotation.y = -u.turret.global_rotation
	var empty := u.cockpit != null and u.cockpit.is_empty()
	proxy.get_node("Empty").visible = empty
	var look := u.look_team()
	var paint_state := "flash" if state.get("flash", false) else ("empty" if empty else "team%d" % look)
	if proxy.get_meta(&"paint_state", "") != paint_state:
		proxy.set_meta(&"paint_state", paint_state)
		var base := armour_color(look)
		for mesh: MeshInstance3D in proxy.get_meta(&"paint"):
			var shade: float = mesh.get_meta(&"shade", 0.0)
			var color := base.darkened(shade) if shade >= 0.0 else base.lightened(-shade)
			if paint_state == "flash":
				color = Color(1.0, 0.95, 0.85)
			elif empty:
				color = color.darkened(0.3)
			mesh.material_override = material.call(color)
		# A model keeps its own colours (the EMPTY tag marks a hulk): only a hit repaints it.
		var override: Material = material.call(Color(1.0, 0.95, 0.85)) if paint_state == "flash" else null
		for model: MeshInstance3D in proxy.get_meta(&"models"):
			model.material_override = override
	var hatch := proxy.get_node_or_null("Hull/Hatch") as MeshInstance3D
	if hatch:
		var pulse := 1.0 + 0.9 * (0.5 + 0.5 * sin(float(state.get("time", 0.0)) * 5.0))
		(hatch.material_override as StandardMaterial3D).emission_energy_multiplier = pulse
	var info := proxy.get_node("Info") as Label3D
	info.visible = state.get("info", false)
	var ratio := u.health.ratio()
	var bar := proxy.get_node("Health") as GeometryInstance3D
	bar.visible = info.visible and ratio < 0.999
	(bar.material_override as ShaderMaterial).set_shader_parameter(&"ratio", ratio)
	var ring := proxy.get_node_or_null("Range")
	if ring:
		ring.visible = state.get("ring", false)


## Weapon range (px) worth warning a pilot about: armed structures only (0 otherwise).
static func threat_range(u: Unit) -> float:
	if u.is_mobile() or u.primary == null or u.primary.data == null or u.stats.on_foot:
		return 0.0
	return u.primary.data.projectile_range * u.primary.range_multiplier


## Armour paint: military olive leaning toward the team colour.
static func armour_color(team: Team.Id) -> Color:
	return ARMOUR.lerp(Team.color_of(team), TEAM_TINT)


static func _hover_wedge(hull: Node3D, r: float, _armour: Color, team: Color, material: Callable, paint: Array[MeshInstance3D]) -> float:
	var body_h := 0.55 * r
	_paint(hull, _extrude(_poly([1.35, 0.0, 0.35, 0.78, -1.05, 0.9, -1.05, -0.9, 0.35, -0.78], r), body_h), HOVER, 0.0, material, paint)
	var deck := _paint(hull, _extrude(_poly([0.5, 0.0, 0.0, 0.5, -0.85, 0.58, -0.85, -0.58, 0.0, -0.5], r), 0.2 * r), HOVER + body_h, 0.15, material, paint)
	deck.position.x = -0.05 * r
	_trims(hull, r, HOVER + body_h, -1.0, 0.3, 0.86, team)
	_hover_glow(hull, r, team)
	return HOVER + body_h


static func _hover_box(hull: Node3D, r: float, _armour: Color, team: Color, material: Callable, paint: Array[MeshInstance3D]) -> float:
	var body_h := 0.7 * r
	_paint(hull, _extrude(_poly([1.1, 0.55, 0.85, 0.82, -1.0, 0.82, -1.1, 0.7, -1.1, -0.7, -1.0, -0.82, 0.85, -0.82, 1.1, -0.55], r), body_h),
		HOVER, 0.0, material, paint)
	var cab := _paint(hull, _box(Vector3(0.45 * r, 0.3 * r, 1.2 * r)), HOVER + body_h + 0.15 * r, 0.2, material, paint)
	cab.position.x = 0.62 * r
	_trims(hull, r, HOVER + body_h, -1.05, 0.8, 0.83, team)
	_hover_glow(hull, r, team)
	return HOVER + body_h


static func _bunker(hull: Node3D, r: float, _armour: Color, team: Color, material: Callable, paint: Array[MeshInstance3D]) -> float:
	_paint(hull, _extrude(_poly([1.0, 0.45, 0.45, 1.0, -0.45, 1.0, -1.0, 0.45, -1.0, -0.45, -0.45, -1.0, 0.45, -1.0, 1.0, -0.45], r * 1.05), 0.25), 0.0, 0.35, material, paint)
	var body_h := 0.9 * r
	_paint(hull, _extrude(_poly([0.85, 0.4, 0.4, 0.85, -0.4, 0.85, -0.85, 0.4, -0.85, -0.4, -0.4, -0.85, 0.4, -0.85, 0.85, -0.4], r), body_h), 0.25, 0.0, material, paint)
	var band := _mesh(_box(Vector3(1.72 * r, 0.07, 0.6 * r)), FirstPersonLook.glow(team, 1.6))
	band.position.y = 0.25 + body_h - 0.15
	hull.add_child(band)
	return 0.25 + body_h


## Pad structures: Gun Tower (a column), Scrap Silo (a tank with a cone),
## Tech Center (a dome).
static func _tower(hull: Node3D, stats: UnitStats, r: float, _armour: Color, team: Color, material: Callable, paint: Array[MeshInstance3D]) -> float:
	_paint(hull, _cylinder(r, r * 1.1, 0.6), 0.3, 0.35, material, paint)
	var ring := _mesh(_cylinder(r * 1.01, r * 1.01, 0.08), FirstPersonLook.glow(team, 1.6))
	ring.position.y = 0.55
	hull.add_child(ring)
	match stats.top_part:
		UnitStats.TopPart.TURRET:
			_paint(hull, _cylinder(0.38 * r, 0.5 * r, 3.0), 2.1, 0.1, material, paint)
			return 3.6
		UnitStats.TopPart.DISH:
			_paint(hull, _sphere(0.8 * r, 0.8), 0.6, 0.0, material, paint)
			return 0.6 + 0.8 * r * 0.8
		_:
			_paint(hull, _cylinder(0.75 * r, 0.75 * r, 3.2), 2.2, 0.0, material, paint)
			_paint(hull, _cylinder(0.12 * r, 0.75 * r, 0.9), 4.25, 0.15, material, paint)
			return 4.7


static func _pilot(hull: Node3D, _r: float, _armour: Color, team: Color, material: Callable, paint: Array[MeshInstance3D]) -> float:
	var body := CapsuleMesh.new()
	body.radius = 0.28
	body.height = 1.5
	_paint(hull, body, 0.75, 0.0, material, paint)
	_paint(hull, _sphere(0.2, 1.0), 1.62, -0.15, material, paint)
	var visor := _mesh(_box(Vector3(0.12, 0.1, 0.3)), FirstPersonLook.glow(team, 2.0))
	visor.position = Vector3(0.16, 1.64, 0.0)
	hull.add_child(visor)
	return 1.15


static func _top_part(turret: Node3D, stats: UnitStats, r: float, _armour: Color, team: Color, material: Callable, paint: Array[MeshInstance3D]) -> void:
	var dark := Color(0.12, 0.12, 0.11)
	match stats.top_part:
		UnitStats.TopPart.TURRET, UnitStats.TopPart.TWIN:
			if stats.hull_shape == UnitStats.HullShape.PAD:  # gun tower: a squat head on the column
				_paint(turret, _box(Vector3(1.1 * r, 0.5 * r, 0.9 * r)), 0.0, -0.1, material, paint)
			else:
				_paint(turret, _extrude(_poly([0.6, 0.0, 0.3, 0.45, -0.5, 0.52, -0.5, -0.52, 0.3, -0.45], r), 0.34 * r), 0.0, -0.1, material, paint)
			var barrels := [0.0] if stats.top_part == UnitStats.TopPart.TURRET else [-0.2 * r, 0.2 * r]
			for z: float in barrels:
				var barrel := _mesh(_cylinder(0.08 * r, 0.08 * r, 1.3 * r), material.call(dark))
				barrel.rotation.z = -PI * 0.5
				barrel.position = Vector3(1.15 * r, 0.18 * r, z)
				turret.add_child(barrel)
				var brake := _mesh(_box(Vector3(0.18 * r, 0.2 * r, 0.2 * r)), material.call(dark))
				brake.position = Vector3(1.8 * r, 0.18 * r, z)
				turret.add_child(brake)
		UnitStats.TopPart.ROCKETS:
			_paint(turret, _box(Vector3(0.9 * r, 0.55 * r, 0.95 * r)), 0.0, -0.1, material, paint)
			for row in 2:
				for col in 3:
					var tube := _mesh(_cylinder(0.1 * r, 0.1 * r, 0.12), FirstPersonLook.glow(Color(1.0, 0.45, 0.2), 0.8))
					tube.rotation.z = -PI * 0.5
					tube.position = Vector3(0.46 * r, (0.15 + row * 0.25) * r, (col - 1) * 0.28 * r)
					turret.add_child(tube)
		UnitStats.TopPart.ARTILLERY:
			_paint(turret, _cylinder(0.5 * r, 0.6 * r, 0.25 * r), 0.12 * r, -0.1, material, paint)
			var tube := _mesh(_cylinder(0.11 * r, 0.14 * r, 2.2 * r), material.call(dark))
			var pivot := Node3D.new()
			pivot.position.y = 0.3 * r
			pivot.rotation.z = deg_to_rad(28.0)
			tube.rotation.z = -PI * 0.5
			tube.position.x = 1.0 * r
			pivot.add_child(tube)
			turret.add_child(pivot)
		UnitStats.TopPart.HOPPER:
			var w := 0.9 * r
			for side: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				var size := Vector3(0.08, 0.45 * r, w * 2.0) if side.x != 0.0 else Vector3(w * 2.0, 0.45 * r, 0.08)
				var wall := _paint(turret, _box(size), 0.22 * r, 0.1, material, paint)
				wall.position += side * w
			var load := _mesh(_box(Vector3(w * 1.8, 0.2 * r, w * 1.8)), material.call(Color(0.6, 0.52, 0.3)))
			load.position.y = 0.15 * r
			turret.add_child(load)
		UnitStats.TopPart.CRANE:
			_paint(turret, _box(Vector3(0.22 * r, 1.0 * r, 0.22 * r)), 0.5 * r, -0.1, material, paint)
			var arm := _mesh(_box(Vector3(1.5 * r, 0.14 * r, 0.14 * r)), material.call(Color(0.75, 0.6, 0.2)))
			arm.rotation.z = deg_to_rad(25.0)
			arm.position = Vector3(0.6 * r, 1.25 * r, 0.0)
			turret.add_child(arm)
		UnitStats.TopPart.DISH:
			_paint(turret, _cylinder(0.08 * r, 0.08 * r, 0.6 * r), 0.3 * r, 0.1, material, paint)
			var dish := _mesh(_cylinder(0.85 * r, 0.12 * r, 0.25 * r), material.call(Color(0.7, 0.72, 0.68)))
			dish.position.y = 0.7 * r
			dish.rotation.z = deg_to_rad(-40.0)
			turret.add_child(dish)
			var feed := _mesh(_sphere(0.08 * r, 1.0), FirstPersonLook.glow(team, 2.0))
			feed.position = Vector3(0.35 * r, 0.95 * r, 0.0)
			turret.add_child(feed)
		UnitStats.TopPart.RIFLE:
			var rifle := _mesh(_box(Vector3(0.75, 0.08, 0.08)), material.call(dark))
			rifle.position = Vector3(0.2, -0.05, 0.3)
			turret.add_child(rifle)


## Emissive team-colour strips along both upper side edges, from x0 to x1 (in r).
static func _trims(hull: Node3D, r: float, y: float, x0: float, x1: float, z: float, team: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var strip := _mesh(_box(Vector3((x1 - x0) * r, 0.07, 0.07)), FirstPersonLook.glow(team, 1.8))
		strip.position = Vector3((x0 + x1) * 0.5 * r, y - 0.04, side * z * r)
		hull.add_child(strip)
	var tail := _mesh(_box(Vector3(0.06, 0.1, 1.2 * z * r)), FirstPersonLook.glow(Color(1.0, 0.35, 0.25), 1.5))
	tail.position = Vector3(x0 * r - 0.06, y - 0.12, 0.0)
	hull.add_child(tail)


## The glow under a hover vehicle.
static func _hover_glow(hull: Node3D, r: float, team: Color) -> void:
	var glow := _mesh(_cylinder(0.8 * r, 0.8 * r, 0.03), FirstPersonLook.glow(team.lerp(Color(0.5, 0.8, 1.0), 0.4).darkened(0.35), 0.7))
	glow.position.y = HOVER * 0.45
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(glow)


# --- Buildings ----------------------------------------------------------------

## Proxy of a Foundry or Factory: its "Packed" and "Open" models (one shown),
## a "Beacon" on top, and the same "Info" and "Health" as units.
static func building(b: MobileBuilding, _material: Callable) -> Node3D:
	var root := Node3D.new()
	var art := SpriteCatalog.art_name(SpriteCatalog.key_of(b))
	var team := Team.color_of(b.team)
	for part in [["Packed", art + "_packed"], ["Open", art]]:
		var node := Node3D.new()
		node.name = part[0]
		root.add_child(node)
		_model(node, part[1], "hull", b.team)
	var beacon := _mesh(_sphere(0.35, 1.0), FirstPersonLook.glow(Color(1.0, 0.75, 0.3), 2.5))
	beacon.name = "Beacon"
	root.add_child(beacon)
	root.add_child(_label("Info", b.display_name().to_upper(), 0.0, team.lightened(0.3), 40))
	var bar := _mesh(_quad(Vector2(4.0, 0.25)), _health_bar_material())
	bar.name = "Health"
	root.add_child(bar)
	return root


## Shows the packed or the open model and places the labels over it.
static func update_building(b: MobileBuilding, proxy: Node3D, state: Dictionary) -> void:
	var deployed := b.deploy_ratio()
	var packed := proxy.get_node("Packed") as Node3D
	var open := proxy.get_node("Open") as Node3D
	packed.visible = deployed < 0.5
	open.visible = not packed.visible
	packed.rotation.y = -b.hull.global_rotation
	var shown := (packed if packed.visible else open).get_node_or_null("Model") as MeshInstance3D
	var top := shown.mesh.get_aabb().end.y if shown else 4.0
	var beacon := proxy.get_node("Beacon") as MeshInstance3D
	beacon.position.y = top + 0.4
	beacon.visible = deployed >= 1.0 or fmod(float(state.get("time", 0.0)), 0.8) < 0.4  # blinks while (un)deploying
	var info := proxy.get_node("Info") as Label3D
	info.position.y = top + 2.2
	info.visible = state.get("info", false)
	var bar := proxy.get_node("Health") as GeometryInstance3D
	bar.position.y = top + 1.5
	bar.visible = info.visible and b.health.ratio() < 0.999
	(bar.material_override as ShaderMaterial).set_shader_parameter(&"ratio", b.health.ratio())


# --- Terrain, scrap and shots ---------------------------------------------------

## Proxy of a terrain zone: a flat coloured polygon, or a block for zones
## that stop shots (mountains).
static func zone(z: TerrainZone, material: Callable) -> Node3D:
	var root := Node3D.new()
	if z.type == null or z.polygon.size() < 3:
		return root
	var solid := z.type.passability == TerrainType.Passability.BLOCKS_ALL
	var color := z.type.color
	color.a = 1.0
	var mesh := MeshInstance3D.new()
	mesh.mesh = prism(z.polygon, 9.0 if solid else 0.0)
	mesh.material_override = material.call(color.darkened(0.2) if solid else color.darkened(0.35))
	root.add_child(mesh)
	root.position = FirstPersonView._to_3d(z.global_position, 0.0 if solid else 0.12)  # flat zones just above the ground
	return root


## A scrap piece: a few bent plates, slightly glinting.
static func scrap(material: Callable) -> Node3D:
	var root := Node3D.new()
	var metal := Color(0.78, 0.66, 0.32)
	var plates := [[Vector3(0.6, 0.12, 0.4), Vector3(0, 0.1, 0), Vector3(0.2, 0.4, 0.1)],
		[Vector3(0.35, 0.3, 0.35), Vector3(0.15, 0.25, 0.12), Vector3(0.5, -0.3, 0.6)],
		[Vector3(0.5, 0.08, 0.2), Vector3(-0.15, 0.3, -0.1), Vector3(-0.4, 1.1, 0.3)]]
	for plate: Array in plates:
		var mesh := _mesh(_box(plate[0]), material.call(metal))
		mesh.position = plate[1]
		mesh.rotation = plate[2]
		root.add_child(mesh)
	var glint := _mesh(_sphere(0.05, 1.0), FirstPersonLook.glow(Color(1.0, 0.9, 0.5), 3.0))
	glint.position = Vector3(0.1, 0.42, 0.0)
	root.add_child(glint)
	return root


## Proxy of a mine: a low dark disc with four prongs and a glowing light in
## its team's colour on top (child "Light", hidden while it blinks off).
static func mine(team_color: Color, material: Callable) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.45
	disc.bottom_radius = 0.55
	disc.height = 0.18
	disc.radial_segments = 12
	body.mesh = disc
	body.material_override = material.call(Color(0.2, 0.2, 0.17))
	body.position.y = 0.09
	root.add_child(body)
	for i in 4:
		var prong := _mesh(_box(Vector3(0.06, 0.2, 0.06)), material.call(Color(0.35, 0.35, 0.3)))
		var angle := i * PI * 0.5 + PI * 0.25
		prong.position = Vector3(cos(angle) * 0.3, 0.25, sin(angle) * 0.3)
		root.add_child(prong)
	var light := _mesh(_sphere(0.07, 1.0), FirstPersonLook.glow(team_color, 3.0))
	light.name = "Light"
	light.position = Vector3(0, 0.22, 0)
	root.add_child(light)
	return root


## Proxy of a shot: a bright tracer along +X, or a glowing shell (lobbed).
static func shot(p: Projectile, _material: Callable) -> Node3D:
	var root := Node3D.new()
	var color := p.data.projectile_color.lightened(0.25)
	var width := maxf(p.data.projectile_width, 1.5) * S * 0.7
	var mesh := MeshInstance3D.new()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if p.data.lobbed:
		mesh.mesh = _sphere(width * 1.4, 1.0)
	else:
		mesh.mesh = _box(Vector3(3.2, width, width))
		mesh.position.x = -1.2  # the streak trails behind the shot
	mesh.material_override = FirstPersonLook.fading(color, true)
	root.add_child(mesh)
	var core := _mesh(_sphere(width * 0.9, 1.0), FirstPersonLook.glow(color, 4.0))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	return root


# --- Mesh helpers ---------------------------------------------------------------

## Mesh of `polygon` (ground px) raised to `height` metres (0 = a flat top
## only). Works for either winding: every triangle is ordered to face its
## intended normal (up for the top, outward for the sides), so none is culled.
## `scale` turns polygon units into metres (S for ground px, 1 for metres).
static func prism(polygon: PackedVector2Array, height: float, scale := S) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, indices.size(), 3):
		var a := polygon[indices[i]] * scale
		var b := polygon[indices[i + 1]] * scale
		var c := polygon[indices[i + 2]] * scale
		_face(st, Vector3(a.x, height, a.y), Vector3(b.x, height, b.y), Vector3(c.x, height, c.y), Vector3.UP)
	if height > 0.0:
		var clockwise := Geometry2D.is_polygon_clockwise(polygon)
		for i in polygon.size():
			var a := polygon[i] * scale
			var b := polygon[(i + 1) % polygon.size()] * scale
			var edge := (b - a).normalized()
			var out_2d := -edge.orthogonal() if clockwise else edge.orthogonal()
			var outward := Vector3(out_2d.x, 0, out_2d.y)
			var a0 := Vector3(a.x, 0, a.y)
			var b0 := Vector3(b.x, 0, b.y)
			var a1 := a0 + Vector3.UP * height
			var b1 := b0 + Vector3.UP * height
			_face(st, a0, b0, b1, outward)
			_face(st, a0, b1, a1, outward)
	return st.commit()


## Adds triangle (p0, p1, p2) facing `normal`. Godot's front faces wind
## clockwise seen from the front, i.e. (p2 - p0) x (p1 - p0) points out of them.
static func _face(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, normal: Vector3) -> void:
	var order := [p0, p1, p2] if (p2 - p0).cross(p1 - p0).dot(normal) > 0.0 else [p0, p2, p1]
	for v in order:
		st.set_normal(normal)
		st.add_vertex(v)


## A polygon from flat x, y pairs, times `r` (metres).
static func _poly(xy: Array, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]) * r)
	return points


static func _extrude(polygon_m: PackedVector2Array, height: float) -> ArrayMesh:
	return prism(polygon_m, height, 1.0)


## Adds a painted (armour) mesh at height `y`; `shade` darkens (or, below 0,
## lightens) the armour colour. Returns it.
static func _paint(parent: Node3D, mesh: Mesh, y: float, shade: float, material: Callable, paint: Array[MeshInstance3D]) -> MeshInstance3D:
	var instance := _mesh(mesh, material.call(Color.WHITE))
	instance.position.y = y
	instance.set_meta(&"shade", shade)
	parent.add_child(instance)
	paint.append(instance)
	return instance


static func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	return instance


static func _box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 16
	return cylinder


## A sphere of `radius`, squashed to `flatten` of its height.
static func _sphere(radius: float, flatten: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0 * flatten
	sphere.radial_segments = 16
	sphere.rings = 8
	return sphere


static func _quad(size: Vector2) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	return quad


## A flat ring on the ground: outer radius `radius`, `width` wide.
static func _ring(radius: float, width: float) -> TorusMesh:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - width
	torus.outer_radius = radius
	torus.rings = 96
	torus.ring_segments = 4
	return torus


static func _label(node_name: String, text: String, y: float, color: Color, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font = HudTheme.font()
	label.font_size = font_size
	label.pixel_size = 0.0015  # fixed_size: a constant size on screen, big enough for 360 rows
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.fixed_size = true
	label.outline_size = 8
	label.position.y = y
	label.modulate = color
	label.no_depth_test = false
	label.visible = false
	return label


## A health bar's own material (each bar has its ratio; the shader is shared).
static func _health_bar_material() -> ShaderMaterial:
	if _bar_shader == null:
		_bar_shader = Shader.new()
		_bar_shader.code = BAR_SHADER
	var material := ShaderMaterial.new()
	material.shader = _bar_shader
	return material
