class_name FirstPersonProxies
## Builds the 3D stand-ins FirstPersonView shows for 2D entities (placeholder
## shapes, like the top-down visuals): vehicles are a hovering hull with a
## turret and a glowing hatch, structures a pad, pilots a capsule, terrain zones flat or extruded
## polygons, shots glowing streaks. `material` is a Callable(Color) ->
## Material shared by the view.

const S := FirstPersonView.SCALE


## Proxy of a unit: children "Hull", "Turret" (and "Empty", a label).
static func unit(u: Unit, material: Callable) -> Node3D:
	var root := Node3D.new()
	var r := u.stats.radius * S
	var color := Team.color_of(u.look_team())
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	var turret := Node3D.new()
	turret.name = "Turret"
	if u.stats.on_foot:
		var body := CapsuleMesh.new()
		body.radius = r * 0.6
		body.height = 1.8
		hull.mesh = body
		hull.position.y = 0.9
	elif not u.is_mobile():  # structure: a pad
		var pad := CylinderMesh.new()
		pad.top_radius = r
		pad.bottom_radius = r * 1.1
		pad.height = 1.6
		hull.mesh = pad
		hull.position.y = 0.8
		turret.position.y = 1.9
	else:  # hover vehicle
		var box := BoxMesh.new()
		box.size = Vector3(r * 2.4, r * 0.9, r * 1.8)
		hull.mesh = box
		hull.position.y = 0.5 + r * 0.45
		turret.position.y = 0.5 + r * 0.9 + r * 0.3
	hull.material_override = material.call(color.darkened(0.3))
	root.add_child(hull)
	if u.cockpit:  # the hatch on top of the hull: the sniper's target
		var hatch := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = u.cockpit.hatch_radius * S
		dome.height = dome.radius * 1.2
		hatch.mesh = dome
		var off := u.cockpit.hatch_offset * r
		hatch.position = Vector3(off.x, r * 0.45, off.y)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.7, 0.95, 1.0)
		glass.emission_enabled = true
		glass.emission = Color(0.4, 0.8, 1.0)
		glass.emission_energy_multiplier = 0.8
		hatch.material_override = glass
		hull.add_child(hatch)
	if u.stats.top_part != UnitStats.TopPart.NONE and not u.stats.on_foot:
		var head := MeshInstance3D.new()
		var head_box := BoxMesh.new()
		head_box.size = Vector3(r * 1.1, r * 0.6, r * 1.0)
		head.mesh = head_box
		head.material_override = material.call(color.lightened(0.1))
		turret.add_child(head)
		if u.primary:
			var barrel := MeshInstance3D.new()
			var barrel_box := BoxMesh.new()
			barrel_box.size = Vector3(r * 1.6, r * 0.18, r * 0.18)
			barrel.mesh = barrel_box
			barrel.position.x = r * 1.1
			barrel.material_override = material.call(color.lightened(0.3))
			turret.add_child(barrel)
	root.add_child(turret)
	var label := Label3D.new()
	label.name = "Empty"
	label.text = "EMPTY"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.01
	label.position.y = 0.5 + r * 2.2
	label.modulate = Color(0.9, 0.9, 0.9)
	label.visible = false
	root.add_child(label)
	return root


static func update_unit(u: Unit, proxy: Node3D, material: Callable) -> void:
	proxy.get_node("Hull").rotation.y = -u.hull.global_rotation
	proxy.get_node("Turret").rotation.y = -u.turret.global_rotation
	var empty := u.cockpit != null and u.cockpit.is_empty()
	proxy.get_node("Empty").visible = empty
	var color := Team.color_of(u.look_team()).darkened(0.3)
	(proxy.get_node("Hull") as MeshInstance3D).material_override = material.call(color.darkened(0.4) if empty else color)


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


## Mesh of `polygon` (ground px) raised to `height` metres (0 = a flat top
## only). Works for either winding: every triangle is ordered to face its
## intended normal (up for the top, outward for the sides), so none is culled.
static func prism(polygon: PackedVector2Array, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, indices.size(), 3):
		var a := polygon[indices[i]]
		var b := polygon[indices[i + 1]]
		var c := polygon[indices[i + 2]]
		_face(st, Vector3(a.x * S, height, a.y * S), Vector3(b.x * S, height, b.y * S), Vector3(c.x * S, height, c.y * S), Vector3.UP)
	if height > 0.0:
		var clockwise := Geometry2D.is_polygon_clockwise(polygon)
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			var edge := (b - a).normalized()
			var out_2d := -edge.orthogonal() if clockwise else edge.orthogonal()
			var outward := Vector3(out_2d.x, 0, out_2d.y)
			var a0 := Vector3(a.x * S, 0, a.y * S)
			var b0 := Vector3(b.x * S, 0, b.y * S)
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


## Proxy of a shot: a short glowing streak along +X.
static func shot(p: Projectile, _material: Callable) -> Node3D:
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	var width := maxf(p.data.projectile_width, 1.5) * S * 0.6
	box.size = Vector3(1.6, width, width)
	mesh.mesh = box
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = p.data.projectile_color
	mesh.material_override = glow
	root.add_child(mesh)
	return root
