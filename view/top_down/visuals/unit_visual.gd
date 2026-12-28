class_name UnitVisual
extends Node2D
## Top-down look of a Unit: the pixel art of its type (SpriteCatalog), hull
## frame by the Hull pivot's rotation and turret frame by the Turret pivot's,
## in the colours of Unit.look_team, swapped for scorched sheets as it gets
## hurt (and burning when critical). Layers, bottom to top: shadow, ground
## light and hover dust (under every unit), the body (this node), glowing
## pixels, then (above the screen effects, MarkLayer) the marks: hatch (the sniper's target), rings, tags,
## cargo and health bar. Vehicles nobody drives are greyed out, dark and
## marked EMPTY; a stolen vehicle that is yours says DISGUISED. Unit types
## without art draw placeholder shapes.

## Health bar size in px.
const BAR_SIZE := Vector2(36, 4)
## Tint of a vehicle nobody drives.
const EMPTY_TINT := Color(0.6, 0.6, 0.6, 0.85)
## Shadow offset in px, of a hovering unit and of a structure or pilot.
const HOVER_SHADOW := Vector2(6, 8)
const GROUND_SHADOW := Vector2(2, 3)
const SHADOW_TINT := Color(0, 0, 0, 0.6)
## Speed (px/s) from which a hovering unit raises dust.
const DUST_SPEED := 40.0

var unit: Unit
## Running hit-flash animation.
var _flash: Tween
var _art := ""
## The current sheets ({} where the type has no art or no turret).
var _hull := {}
var _top := {}
var _shadow: PaintLayer
var _light: PaintLayer
var _glow: PaintLayer
var _marks: PaintLayer
var _last_position := Vector2.ZERO
## What each layer group showed when last drawn (see _redraw_changes).
var _drawn_body := []
var _drawn_light := []
var _drawn_marks := []
var _moving := false
## Seconds, offset per unit so flames, dust and breath don't pulse together.
var _time := 0.0


func _ready() -> void:
	unit = get_parent() as Unit
	z_index = 1  # above buildings (e.g. a harvester unloading at the Foundry)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art = SpriteCatalog.art_name(SpriteCatalog.key_of(unit))
	_shadow = PaintLayer.add(self, "Shadow", _paint_shadow)
	_light = PaintLayer.add(self, "Light", _paint_light, true)
	for under in [_shadow, _light]:
		under.z_as_relative = false  # under every unit, over the ground
		under.z_index = 0
	_glow = PaintLayer.add(self, "Glow", _paint_glow, true)
	_marks = MarkLayer.attach(self, _paint_marks)
	_time = randf() * 10.0
	if unit:
		_last_position = unit.global_position
		if unit.health:
			unit.health.damaged.connect(_on_damaged)
		for weapon in [unit.primary, unit.secondary]:
			if weapon:
				weapon.winding_up.connect(_on_winding_up)


func _process(delta: float) -> void:
	visible = Visibility.player_sees_node(get_tree(), unit)  # fog of war
	_time += delta
	if delta > 0.0:
		_moving = unit.global_position.distance_to(_last_position) / delta > DUST_SPEED
		_last_position = unit.global_position
	if not visible or unit.stats == null or unit.health == null:
		return
	self_modulate = EMPTY_TINT if _is_empty() else Color.WHITE
	var damage := SpriteCatalog.damage_level(unit.health.ratio())
	_hull = SpriteCatalog.sheet(_art, "hull", unit.look_team(), damage)
	_top = SpriteCatalog.sheet(_art, "top", unit.look_team(), damage)
	var paint := SpriteCatalog.team_material(unit.look_team())
	if material != paint:  # the team paint (a disguise or a colour change alters it)
		material = paint
		_glow.material = SpriteCatalog.team_material(unit.look_team(), true)
		_drawn_body = []
	_glow.visible = not _is_empty()  # nobody aboard: the engines are off
	_glow.modulate.a = breath(_hull, _time)
	_light.visible = not _is_empty()
	_redraw_changes()


## Canvas items keep what they drew and move with the unit, so each layer is
## redrawn only when what it shows changes.
func _redraw_changes() -> void:
	var damage := SpriteCatalog.damage_level(unit.health.ratio())
	var body := [SpriteCatalog.frame_of(_hull_angle(), 32), SpriteCatalog.frame_of(unit.turret.rotation, 32),
		unit.look_team(), damage, _effect_frame("fire") % 8 if damage == 2 else -1]
	if body != _drawn_body:
		_drawn_body = body
		queue_redraw()
		_shadow.queue_redraw()
		_glow.queue_redraw()
	var light := [body[0], body[2], Team.paint_colors.get(body[2]), _effect_frame("dust") % 8 if _moving and unit.is_mobile() else -1]
	if light != _drawn_light:
		_drawn_light = light
		_light.queue_redraw()
	var marks := [unit.health.ratio(), unit.cargo.ratio() if unit.cargo else 0.0, _is_empty(), unit.disguise_team,
		Visibility.player_team(get_tree()), unit.look_team(), Team.paint_colors.get(unit.look_team()), _drop_and_aura()]
	if marks != _drawn_marks:
		_drawn_marks = marks
		_marks.queue_redraw()


## How strong the glow of `sheet` is at `seconds`: the Brood's swells and fades
## like breath, everything else's is steady (1). The sheet's "breath" is
## [seconds per breath, dimmest, brightest]; same curve as breath() in the
## art's palette.py, so previews and game agree.
static func breath(sheet: Dictionary, seconds: float) -> float:
	var b: Array = sheet.get("breath", [])
	if b.is_empty():
		return 1.0
	return lerpf(b[1], b[2], 0.5 - 0.5 * cos(TAU * seconds / b[0]))


## Which of the unload and repair rings are on.
func _drop_and_aura() -> int:
	var drop := unit.get_node_or_null("DropOff") as DropOff
	var aura := unit.get_node_or_null("ServiceAura") as ServiceAura
	return int(drop != null and drop.enabled) + 2 * int(aura != null and aura.enabled)


func _on_foot() -> bool:
	return unit.stats.hull_shape == UnitStats.HullShape.PERSON


## A pilot's single sprite faces where he aims.
func _hull_angle() -> float:
	return unit.turret.rotation if _on_foot() else unit.hull.rotation


func _draw() -> void:
	if unit == null or unit.stats == null:
		return
	if _hull.is_empty():
		_draw_placeholder()
		return
	SpriteCatalog.draw_frame(self, _hull, _hull_angle())
	if not _top.is_empty():
		SpriteCatalog.draw_frame(self, _top, unit.turret.rotation)
	if unit.cockpit:  # the sniper's target, part of the vehicle
		var hatch := (unit.cockpit.hatch_offset * unit.stats.radius).rotated(unit.hull.rotation)
		draw_circle(hatch, unit.cockpit.hatch_radius, Color(0.75, 0.95, 1.0, 0.9))
		draw_arc(hatch, unit.cockpit.hatch_radius, 0.0, TAU, 12, Color(0.1, 0.15, 0.2), 1.0)
	if SpriteCatalog.damage_level(unit.health.ratio()) == 2:
		SpriteCatalog.draw_effect(self, "fire", _effect_frame("fire"), Vector2(-unit.stats.radius * 0.3, -2))


func _effect_frame(key: String) -> int:
	return int(_time * float(SpriteCatalog.effect(key).get("fps", 10)))


func _paint_shadow(layer: PaintLayer) -> void:
	if _hull.is_empty():
		return
	var offset := GROUND_SHADOW if _on_foot() or not unit.is_mobile() else HOVER_SHADOW
	SpriteCatalog.draw_frame(layer, _hull, _hull_angle(), offset, "texture", SHADOW_TINT)
	if not _top.is_empty():
		SpriteCatalog.draw_frame(layer, _top, unit.turret.rotation, offset, "texture", SHADOW_TINT)


func _paint_light(layer: PaintLayer) -> void:
	if _hull.is_empty() or _on_foot():
		return
	GroundLight.draw(layer, _hull, _hull_angle(), unit.look_team(), unit.is_mobile())
	if _moving and unit.is_mobile():
		SpriteCatalog.draw_effect(layer, "dust", _effect_frame("dust"), Vector2(0, 2))


func _paint_glow(layer: PaintLayer) -> void:
	if _hull.is_empty():
		return
	SpriteCatalog.draw_frame(layer, _hull, _hull_angle(), Vector2.ZERO, "glow")
	if not _top.is_empty():
		SpriteCatalog.draw_frame(layer, _top, unit.turret.rotation, Vector2.ZERO, "glow")
	if SpriteCatalog.damage_level(unit.health.ratio()) == 2:
		SpriteCatalog.draw_effect(layer, "fire", _effect_frame("fire"), Vector2(-unit.stats.radius * 0.3, -2), 0.0, true)


## Placeholder for a unit type without art: a wedge in team colour.
func _draw_placeholder() -> void:
	var color := Team.color_of(unit.look_team())
	var r := unit.stats.radius
	draw_set_transform(Vector2.ZERO, unit.hull.rotation)
	draw_colored_polygon(PackedVector2Array([Vector2(r * 1.2, 0), Vector2(-r, -r * 0.8), Vector2(-r, r * 0.8)]), color.darkened(0.3))
	draw_set_transform(Vector2.ZERO, unit.turret.rotation)
	draw_rect(Rect2(Vector2(0, -3), Vector2(r + 8.0, 6)), color.lightened(0.3))
	draw_set_transform(Vector2.ZERO)


## Unload and repair rings, the EMPTY / DISGUISED tag, cargo and health bar.
func _paint_marks(layer: PaintLayer) -> void:
	if unit == null or unit.stats == null or unit.health == null:
		return
	var color := Team.color_of(unit.look_team())
	var r := unit.stats.radius
	var yours := unit.team == Visibility.player_team(get_tree())
	var drop := unit.get_node_or_null("DropOff") as DropOff
	if drop and drop.enabled and yours:
		layer.draw_arc(Vector2.ZERO, drop.radius, 0.0, TAU, 32, Color(color, 0.25), 1.0)  # unload ring (Scrap Silo)
	var aura := unit.get_node_or_null("ServiceAura") as ServiceAura
	if aura and aura.enabled and yours:
		layer.draw_arc(Vector2.ZERO, aura.radius, 0.0, TAU, 48, Color(0.4, 1.0, 0.6, 0.18), 1.5)  # repair ring (Repair Depot)
	var tag := ""
	if _is_empty():
		tag = "EMPTY"
	elif unit.disguise_team >= 0 and yours:
		tag = "DISGUISED"
	if tag != "":
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		layer.draw_string(font, Vector2(-width * 0.5, r + 20.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.85, 0.85, 0.8))
	var top := -r - 22.0
	if unit.stats.top_part == UnitStats.TopPart.HOPPER and unit.cargo and yours and unit.cargo.ratio() > 0.0:
		_draw_bar(layer, Vector2(0, top - 6.0), unit.cargo.ratio(), Color(0.95, 0.72, 0.3))  # the load
	if unit.health.ratio() < 1.0:
		_draw_bar(layer, Vector2(0, top), unit.health.ratio(), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), unit.health.ratio()))


func _is_empty() -> bool:
	return unit.cockpit != null and unit.cockpit.is_empty()


func _draw_bar(canvas: CanvasItem, at: Vector2, ratio: float, color: Color) -> void:
	var origin := at - Vector2(BAR_SIZE.x * 0.5, 0)
	canvas.draw_rect(Rect2(origin, BAR_SIZE), Color(0, 0, 0, 0.6))
	canvas.draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, BAR_SIZE.y)), color)


func _on_damaged(_amount: float, _source: Node) -> void:
	if _flash:
		_flash.kill()
	modulate = Color(3, 3, 3)
	_flash = create_tween()
	_flash.tween_property(self, "modulate", Color.WHITE, 0.12)


## The unit glows while its weapon winds up, so the coming shot can be read.
func _on_winding_up(_weapon: WeaponComponent, seconds: float) -> void:
	if _flash:
		_flash.kill()
	modulate = Color.WHITE
	_flash = create_tween()
	_flash.tween_property(self, "modulate", Color(2.4, 2.2, 1.7), seconds)
	_flash.tween_property(self, "modulate", Color.WHITE, 0.1)
