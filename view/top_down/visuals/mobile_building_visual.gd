class_name MobileBuildingVisual
extends Node2D
## Top-down MobileBuilding (Foundry, Factory), drawn with its sprites
## (SpriteCatalog, team-tinted) or placeholder shapes. Packed: a long, heavy vehicle
## turned by its hull. Deploying / packing: the building unfolds from it
## (footprint outline and progress). Deployed: team-coloured block (the
## Factory's with a chimney stack), production bar above it, the rally flag of
## the player's own buildings and, for the Foundry, the unload (deposit) ring
## and the repair ring of its ServiceAura. Always: health bar and name under it.

## Height of the health and production bars in px.
const BAR_HEIGHT := 6.0

var building: MobileBuilding
## This building's sprites: {packed, deployed} (SpriteCatalog.building_sprites).
var _sprites := {}


func _ready() -> void:
	building = get_parent() as MobileBuilding
	material = SpriteCatalog.team_material()
	_sprites = SpriteCatalog.building_sprites(building)


## Size of the packed vehicle (length along the hull, width).
const PACKED_SIZE := Vector2(96, 64)


func _process(_delta: float) -> void:
	# Fog of war: a deployed enemy building stays shown once found; a packed
	# one only while seen (it moves).
	var tree := get_tree()
	visible = building.is_players() or Visibility.player_sees(tree, building.global_position) \
		or (building.is_deployed() and Visibility.player_explored(tree, building.global_position))
	if visible:
		queue_redraw()  # health, production and rally change often enough


func _draw() -> void:
	if building == null or building.health == null:
		return
	var color := Team.color_of(building.team)
	var size := building.size
	var mine := building.is_players()
	var font := ThemeDB.fallback_font
	var ratio_deployed := building.deploy_ratio()
	(material as ShaderMaterial).set_shader_parameter("team_color", color)
	var packed_sprite: Texture2D = _sprites.get("packed")
	var deployed_sprite: Texture2D = _sprites.get("deployed")
	if building.mode == MobileBuilding.Mode.PACKED:
		if packed_sprite:
			draw_set_transform(Vector2.ZERO, building.hull.rotation)
			draw_texture_rect(packed_sprite, Rect2(-PACKED_SIZE * 0.5, PACKED_SIZE), false)
			draw_set_transform(Vector2.ZERO)
		else:
			_draw_vehicle(color)
	elif deployed_sprite:
		# Unfolding: the building grows from the vehicle's size to the footprint.
		var grown := Vector2(PACKED_SIZE.x, PACKED_SIZE.y).lerp(size, ratio_deployed)
		draw_texture_rect(deployed_sprite, Rect2(-grown * 0.5, grown), false)
		if not building.is_deployed():
			_draw_dashed_rect(Rect2(-size * 0.5, size), Color(color, 0.7))
			var label := BuildPanel.status_text(building).to_upper()
			_centered(font, Vector2(0, -size.y * 0.5 - 10.0), label, 12, color.lightened(0.4))
	else:
		# Unfolding: the block grows from the vehicle's size to the footprint.
		var grown := Vector2(PACKED_SIZE.x, PACKED_SIZE.y).lerp(size, ratio_deployed)
		var r := Rect2(-grown * 0.5, grown)
		draw_rect(r, color.darkened(0.55))
		draw_rect(r, color, false, 3.0)
		draw_rect(r.grow(-grown.x * 0.3), color.darkened(0.2))
		if building is Factory:  # two stacks
			for x in [-0.25, 0.25]:
				draw_circle(Vector2(grown.x * x, -grown.y * 0.25), grown.x * 0.1, color.darkened(0.6))
				draw_arc(Vector2(grown.x * x, -grown.y * 0.25), grown.x * 0.1, 0.0, TAU, 16, color.lightened(0.2), 2.0)
		if not building.is_deployed():
			_draw_dashed_rect(Rect2(-size * 0.5, size), Color(color, 0.7))
			var label := BuildPanel.status_text(building).to_upper()
			_centered(font, Vector2(0, -size.y * 0.5 - 10.0), label, 12, color.lightened(0.4))
	var foundry := building as Foundry
	if foundry and foundry.is_deployed():
		draw_arc(Vector2.ZERO, foundry.drop_off.radius, 0.0, TAU, 48, Color(color, 0.2), 1.0)
		if mine:
			_centered(font, Vector2(0, -foundry.drop_off.radius - 4.0), "UNLOAD SCRAP", 11, Color(color, 0.45))
		_draw_service_ring(font)
	# Health bar and name under the building.
	var bottom := lerpf(PACKED_SIZE.x * 0.5, size.y * 0.5, ratio_deployed)  # under the vehicle or the block
	var bar := Rect2(-size.x * 0.5, bottom + 8.0, size.x, BAR_HEIGHT)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	var ratio := building.health.ratio()
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), ratio))
	_centered(font, bar.position + Vector2(bar.size.x * 0.5, BAR_HEIGHT + 15.0),
		("YOUR " if mine else "ENEMY ") + building.display_name().to_upper(), 13, color.lightened(0.35))
	# Production progress above the building.
	var item := building.production.current()
	if item and building.is_deployed():
		var top := Rect2(-size.x * 0.5, -size.y * 0.5 - 8.0 - BAR_HEIGHT, size.x, BAR_HEIGHT)
		draw_rect(top, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top.position, Vector2(top.size.x * building.production.current_ratio(), top.size.y)), color.lightened(0.3))
		draw_string(font, top.position + Vector2(0, -4), "Building " + item.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
	if mine and building.is_deployed():
		var exit := building.exit_offset
		var rally := building.rally_offset
		draw_dashed_line(exit, rally, Color(color, 0.5), 1.5, 8.0)
		draw_line(rally, rally + Vector2(0, -26), color.lightened(0.4), 2.0)
		draw_colored_polygon(PackedVector2Array([rally + Vector2(0, -26), rally + Vector2(14, -21),
			rally + Vector2(0, -16)]), color.lightened(0.4))


## The packed building: a long, heavy hauler with the folded building on its back.
func _draw_vehicle(color: Color) -> void:
	var angle := building.hull.rotation
	var half := PACKED_SIZE * 0.5
	var corners := PackedVector2Array()
	for c in [Vector2(half.x, -half.y * 0.7), Vector2(half.x, half.y * 0.7), Vector2(-half.x, half.y), Vector2(-half.x, -half.y)]:
		corners.append(c.rotated(angle))
	draw_colored_polygon(corners, color.darkened(0.5))
	corners.append(corners[0])
	draw_polyline(corners, color, 3.0)
	# Folded building on the back, and a cab at the front.
	var block := PackedVector2Array()
	for c in [Vector2(-half.x * 0.8, -half.y * 0.6), Vector2(half.x * 0.3, -half.y * 0.6),
			Vector2(half.x * 0.3, half.y * 0.6), Vector2(-half.x * 0.8, half.y * 0.6)]:
		block.append(c.rotated(angle))
	draw_colored_polygon(block, color.darkened(0.2))
	draw_circle(Vector2(half.x * 0.62, 0).rotated(angle), half.y * 0.32, color.lightened(0.2))


func _draw_dashed_rect(rect: Rect2, color: Color) -> void:
	var points := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	for i in 4:
		draw_dashed_line(points[i], points[i + 1], color, 1.5, 10.0)


func _draw_service_ring(font: Font) -> void:
	var aura := building.get_node_or_null("ServiceAura") as ServiceAura
	if aura == null:
		return
	var color := Color(0.4, 1.0, 0.6, 0.12)
	draw_arc(aura.position, aura.radius, 0.0, TAU, 64, color, 2.0)
	_centered(font, aura.position + Vector2(0, aura.radius + 14.0), "REPAIR + REARM", 11, Color(color, 0.4))


## Draws `text` centred horizontally on `pos` (baseline at pos.y).
func _centered(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
