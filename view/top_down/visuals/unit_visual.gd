class_name UnitVisual
extends Node2D
## Top-down placeholder look of a Unit: hull (UnitStats.hull_shape) rotated
## with the unit's Hull pivot, turret or cargo hopper (UnitStats.top_part)
## rotated with its Turret pivot, a health bar while damaged, and a hit flash.

## Health bar size in px.
const BAR_SIZE := Vector2(36, 4)
## Cargo hopper size in px.
const HOPPER_SIZE := Vector2(18, 18)

var unit: Unit
## Running hit-flash animation.
var _flash: Tween


func _ready() -> void:
	unit = get_parent() as Unit
	z_index = 1  # above buildings (e.g. a harvester unloading at the Foundry)
	if unit and unit.health:
		unit.health.damaged.connect(_on_damaged)


func _process(_delta: float) -> void:
	visible = Visibility.player_sees_node(get_tree(), unit)  # fog of war
	if visible:
		queue_redraw()  # follows hull/turret rotation


func _draw() -> void:
	if unit == null or unit.stats == null:
		return
	var color := Team.color_of(unit.team)
	var r := unit.stats.radius
	draw_set_transform(Vector2.ZERO, unit.hull.rotation)
	_draw_hull(r, color)
	draw_set_transform(Vector2.ZERO, unit.turret.rotation)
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
		UnitStats.TopPart.DISH:  # sensor dish (Tech Center)
			draw_arc(Vector2(4, 0), r * 0.55, -PI * 0.4, PI * 0.4, 12, color.lightened(0.4), 4.0)
			draw_line(Vector2.ZERO, Vector2(r * 0.6, 0), color.lightened(0.4), 2.0)
			draw_circle(Vector2.ZERO, 8.0, color.lightened(0.1))
	draw_set_transform(Vector2.ZERO)
	var drop := unit.get_node_or_null("DropOff") as DropOff
	if drop and drop.enabled and unit.team == Visibility.player_team(get_tree()):
		draw_arc(Vector2.ZERO, drop.radius, 0.0, TAU, 32, Color(color, 0.25), 1.0)  # unload ring (Scrap Silo)
	_draw_health_bar(Vector2(0, -r - 16.0))


func _draw_hull(r: float, color: Color) -> void:
	var pts: PackedVector2Array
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
