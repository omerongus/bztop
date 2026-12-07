class_name UnitVisual
extends Node2D
## Top-down look of a Unit: its sprites (SpriteCatalog: hull and top part,
## team-tinted), or placeholder shapes: hull (UnitStats.hull_shape) rotated
## with the unit's Hull pivot, turret or cargo hopper (UnitStats.top_part)
## rotated with its Turret pivot, a health bar while damaged, and a hit flash.
## Pilots on foot are a small figure with a rifle; vehicles nobody drives
## (empty cockpit) are greyed out and marked EMPTY. Crewed vehicles show
## their hatch (the sniper's target); a stolen vehicle keeps its old colours
## (Unit.look_team) and, while yours, says DISGUISED.

## Health bar size in px.
const BAR_SIZE := Vector2(36, 4)
## Cargo hopper size in px.
const HOPPER_SIZE := Vector2(18, 18)
## Tint of a vehicle nobody drives.
const EMPTY_TINT := Color(0.6, 0.6, 0.6, 0.85)

var unit: Unit
## Running hit-flash animation.
var _flash: Tween
## This unit type's sprites: {hull, top} (SpriteCatalog.unit_sprites).
var _sprites := {}


func _ready() -> void:
	unit = get_parent() as Unit
	z_index = 1  # above buildings (e.g. a harvester unloading at the Foundry)
	material = SpriteCatalog.team_material()
	_sprites = SpriteCatalog.unit_sprites(unit)
	if unit and unit.health:
		unit.health.damaged.connect(_on_damaged)


func _process(_delta: float) -> void:
	visible = Visibility.player_sees_node(get_tree(), unit)  # fog of war
	if visible:
		self_modulate = EMPTY_TINT if _is_empty() else Color.WHITE
		queue_redraw()  # follows hull/turret rotation


func _draw() -> void:
	if unit == null or unit.stats == null:
		return
	var color := Team.color_of(unit.look_team())
	var r := unit.stats.radius
	(material as ShaderMaterial).set_shader_parameter("team_color", color)
	var hull_sprite: Texture2D = _sprites.get("hull")
	var top_sprite: Texture2D = _sprites.get("top")
	draw_set_transform(Vector2.ZERO, unit.hull.rotation)
	if hull_sprite:
		draw_texture_rect(hull_sprite, SpriteCatalog.unit_rect(r), false)
	elif not (top_sprite and unit.stats.hull_shape == UnitStats.HullShape.PERSON):  # a pilot's sprite is all in the top part
		_draw_hull(r, color)
	if unit.cockpit:
		var hatch := unit.cockpit.hatch_offset * r
		draw_circle(hatch, unit.cockpit.hatch_radius, Color(0.75, 0.95, 1.0, 0.9))
		draw_arc(hatch, unit.cockpit.hatch_radius, 0.0, TAU, 12, Color(0.1, 0.15, 0.2), 1.0)
	draw_set_transform(Vector2.ZERO, unit.turret.rotation)
	if top_sprite:
		draw_texture_rect(top_sprite, SpriteCatalog.unit_rect(r), false)
		if unit.stats.top_part == UnitStats.TopPart.HOPPER:
			_draw_cargo_fill(r * SpriteCatalog.SPAN * SpriteCatalog.HOPPER_INSIDE)
	else:
		_draw_top(r, color)
	draw_set_transform(Vector2.ZERO)
	_draw_rings_and_tags(r, color)


## The placeholder top part (when the unit type has no top sprite).
func _draw_top(r: float, color: Color) -> void:
	match unit.stats.top_part:
		UnitStats.TopPart.TURRET:
			draw_rect(Rect2(Vector2(0, -3), Vector2(26, 6)), color.lightened(0.3))
			draw_circle(Vector2.ZERO, 8.0, color.lightened(0.1))
		UnitStats.TopPart.HOPPER:
			_draw_hopper()
		UnitStats.TopPart.ARTILLERY:  # long gun on a wide mount
			draw_rect(Rect2(Vector2(0, -2.5), Vector2(36, 5)), color.lightened(0.35))
			draw_rect(Rect2(Vector2(-9, -9), Vector2(18, 18)), color.lightened(0.1))
		UnitStats.TopPart.CRANE:  # boom with a hook
			draw_line(Vector2(-6, 0), Vector2(r + 10.0, 0), Color(0.95, 0.8, 0.3), 3.0)
			draw_circle(Vector2(r + 10.0, 0), 3.5, Color(0.95, 0.8, 0.3))
			draw_circle(Vector2.ZERO, 7.0, color.lightened(0.1))
		UnitStats.TopPart.ROCKETS:  # two launcher pods
			for y in [-6.0, 6.0]:
				draw_rect(Rect2(Vector2(-6, y - 4.0), Vector2(22, 8)), color.lightened(0.25))
				draw_circle(Vector2(16, y), 2.5, Color(1, 0.5, 0.3))
		UnitStats.TopPart.TWIN:  # big turret, two barrels
			for y in [-5.0, 5.0]:
				draw_rect(Rect2(Vector2(0, y - 2.5), Vector2(r + 12.0, 5)), color.lightened(0.3))
			draw_circle(Vector2.ZERO, 12.0, color.lightened(0.1))
		UnitStats.TopPart.RIFLE:  # held across the body
			draw_line(Vector2(0, 3), Vector2(r + 9.0, 3), Color(0.15, 0.15, 0.15), 2.5)
		UnitStats.TopPart.DISH:  # sensor dish (Tech Center)
			draw_arc(Vector2(4, 0), r * 0.55, -PI * 0.4, PI * 0.4, 12, color.lightened(0.4), 4.0)
			draw_line(Vector2.ZERO, Vector2(r * 0.6, 0), color.lightened(0.4), 2.0)
			draw_circle(Vector2.ZERO, 8.0, color.lightened(0.1))


## Unload and repair rings, the EMPTY / DISGUISED tag and the health bar.
func _draw_rings_and_tags(r: float, color: Color) -> void:
	var drop := unit.get_node_or_null("DropOff") as DropOff
	if drop and drop.enabled and unit.team == Visibility.player_team(get_tree()):
		draw_arc(Vector2.ZERO, drop.radius, 0.0, TAU, 32, Color(color, 0.25), 1.0)  # unload ring (Scrap Silo)
	var aura := unit.get_node_or_null("ServiceAura") as ServiceAura
	if aura and aura.enabled and unit.team == Visibility.player_team(get_tree()):
		draw_arc(Vector2.ZERO, aura.radius, 0.0, TAU, 48, Color(0.4, 1.0, 0.6, 0.18), 1.5)  # repair ring (Repair Depot)
	var tag := ""
	if _is_empty():
		tag = "EMPTY"
	elif unit.disguise_team >= 0 and unit.team == Visibility.player_team(get_tree()):
		tag = "DISGUISED"
	if tag != "":
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2(-width * 0.5, r + 16.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.85, 0.85, 0.8))
	_draw_health_bar(Vector2(0, -r - 16.0))


func _is_empty() -> bool:
	return unit.cockpit != null and unit.cockpit.is_empty()


func _draw_hull(r: float, color: Color) -> void:
	var pts: PackedVector2Array
	if unit.stats.hull_shape == UnitStats.HullShape.PERSON:  # shoulders and head, seen from above
		draw_set_transform(Vector2.ZERO, unit.turret.rotation, Vector2(0.55, 1.0))
		draw_circle(Vector2.ZERO, r, color.darkened(0.3))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, color, 1.5)
		draw_set_transform(Vector2.ZERO, unit.turret.rotation)
		draw_circle(Vector2.ZERO, r * 0.5, Color(0.9, 0.8, 0.65))
		return
	if unit.stats.hull_shape == UnitStats.HullShape.PAD:  # octagonal base (structures)
		pts = PackedVector2Array()
		for i in 8:
			pts.append(Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
	elif unit.stats.hull_shape == UnitStats.HullShape.BOX:
		pts = PackedVector2Array([Vector2(r, -r * 0.7), Vector2(r, r * 0.7), Vector2(-r, r * 0.8), Vector2(-r, -r * 0.8)])
	else:  # wedge pointing toward +X (forward)
		pts = PackedVector2Array([Vector2(r * 1.2, 0), Vector2(-r * 0.6, -r), Vector2(-r, -r * 0.6),
			Vector2(-r, r * 0.6), Vector2(-r * 0.6, r)])
	draw_colored_polygon(pts, color.darkened(0.3))
	pts.append(pts[0])
	draw_polyline(pts, color, 2.0)


func _draw_hopper() -> void:
	var rect := Rect2(-HOPPER_SIZE * 0.5, HOPPER_SIZE)
	draw_rect(rect, Color(0, 0, 0, 0.5))
	if unit.cargo:
		var fill := HOPPER_SIZE.y * unit.cargo.ratio()
		draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - fill), Vector2(HOPPER_SIZE.x, fill)), Color(0.75, 0.7, 0.55))
	draw_rect(rect, Color(0.8, 0.8, 0.8), false, 1.5)


## The cargo in the hopper sprite: a square `side` px wide, filled from the back.
func _draw_cargo_fill(side: float) -> void:
	if unit.cargo == null:
		return
	var fill := side * unit.cargo.ratio()
	draw_rect(Rect2(Vector2(-side * 0.5, side * 0.5 - fill), Vector2(side, fill)), Color(0.75, 0.7, 0.55))


func _draw_health_bar(at: Vector2) -> void:
	var ratio := unit.health.ratio()
	if ratio >= 1.0:
		return
	var origin := at - Vector2(BAR_SIZE.x * 0.5, 0)
	draw_rect(Rect2(origin, BAR_SIZE), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, BAR_SIZE.y)), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), ratio))


func _on_damaged(_amount: float, _source: Node) -> void:
	if _flash:
		_flash.kill()
	modulate = Color(3, 3, 3)
	_flash = create_tween()
	_flash.tween_property(self, "modulate", Color.WHITE, 0.12)
