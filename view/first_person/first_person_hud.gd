class_name FirstPersonHud
extends Control
## FirstPersonView's screen overlay, drawn like a vector display in phosphor
## green and amber: a bracket reticle with a range readout, a compass tape,
## a hit marker when your shots land, arcs pointing at whoever hits you, a
## warning inside a structure's weapon range, the "get in" prompt (below the
## reticle, so it never covers it), and in a vehicle the canopy struts.
## Everything it shows comes from `view`.

## Seconds the hit marker stays.
const HIT_TIME := 0.25
## Seconds a damage arc stays.
const DAMAGE_TIME := 1.4
## Degrees of heading shown across the compass tape.
const TAPE_SPAN := 100.0
## Width (px) of the compass tape.
const TAPE_WIDTH := 420.0

var view: FirstPersonView


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if view == null:
		return
	var center := size * 0.5
	var font := HudTheme.font()
	var green := FirstPersonLook.HUD_GREEN
	var amber := FirstPersonLook.HUD_AMBER
	var body := view.player()
	if body and not body.stats.on_foot and view.shows_canopy():
		_draw_canopy(Color(0.03, 0.04, 0.03, 0.85))
	_draw_reticle(center, green)
	var hit := view.hit_marker_left()
	if hit > 0.0:
		var k := hit / HIT_TIME
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(center + corner * 7.0, center + corner * 15.0, Color(amber, k), 2.5)
	var distance := view.crosshair_distance_m()
	var range_text := "RNG  %3d m" % roundi(distance) if distance >= 0.0 else "RNG  ---"
	draw_string(font, center + Vector2(34, 5), range_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(green, 0.8))
	_draw_compass(Vector2(center.x, center.y - 150.0), font, green)  # under the tutorial panel
	for arc in view.damage_arcs():
		_draw_damage_arc(center, arc.bearing - view.yaw, arc.left / DAMAGE_TIME)
	var threat := view.threat()
	if not threat.is_empty() and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.55:
		_centered(font, center + Vector2(0, -78), "!! IN RANGE: %s  %d m !!" % [threat.name, roundi(threat.distance)], 16, FirstPersonLook.HUD_RED)
	if body and body.stats.on_foot:
		var vehicle := Crew.nearest_boardable(body)
		if vehicle:
			var prompt := "[ SPACE ]  GET IN: %s" % vehicle.stats.display_name.to_upper()
			if vehicle.team != body.team:
				prompt += "  (STEAL)"
			_boxed(font, center + Vector2(0, 118), prompt, 16, green)
	var mode := "BEHIND  ·  mouse look  ·  WASD relative to view  ·  Y command view" if not view.shows_canopy() \
		else "ON FOOT  ·  mouse look  ·  Y top-down view" if body and body.stats.on_foot \
		else "COCKPIT  ·  mouse look  ·  WASD relative to view  ·  Y top-down view"
	_centered(font, center + Vector2(0, -104.0), mode, 11, Color(green, 0.55))  # under the compass, clear of the panels


func _draw_reticle(center: Vector2, color: Color) -> void:
	var c := Color(color, 0.9)
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var tip := center + corner * 18.0
		draw_line(tip, tip - Vector2(corner.x * 8.0, 0), c, 1.5)
		draw_line(tip, tip - Vector2(0, corner.y * 8.0), c, 1.5)
	draw_circle(center, 1.6, c)
	draw_line(center + Vector2(-60, 0), center + Vector2(-30, 0), Color(color, 0.35), 1.0)
	draw_line(center + Vector2(30, 0), center + Vector2(60, 0), Color(color, 0.35), 1.0)


## Heading tape: ticks every 5°, numbers every 15°, N/E/S/W letters.
func _draw_compass(at: Vector2, font: Font, color: Color) -> void:
	var heading := FirstPersonHud.bearing_degrees(view.yaw)
	var px_per_degree := TAPE_WIDTH / TAPE_SPAN
	draw_line(at + Vector2(-TAPE_WIDTH * 0.5, 10), at + Vector2(TAPE_WIDTH * 0.5, 10), Color(color, 0.4), 1.0)
	var first := int(floor((heading - TAPE_SPAN * 0.5) / 5.0)) * 5
	for deg in range(first, int(heading + TAPE_SPAN * 0.5) + 5, 5):
		var x := (deg - heading) * px_per_degree
		if absf(x) > TAPE_WIDTH * 0.5:
			continue
		var fade := 1.0 - absf(x) / (TAPE_WIDTH * 0.5) * 0.7
		var major := deg % 15 == 0
		draw_line(at + Vector2(x, 10), at + Vector2(x, 4 if major else 7), Color(color, 0.7 * fade), 1.0)
		if major:
			var wrapped := posmod(deg, 360)
			var label: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(wrapped, "%03d" % wrapped)
			_centered(font, at + Vector2(x, 0), label, 12 if label.length() == 1 else 10, Color(color, 0.85 * fade))
	draw_rect(Rect2(at + Vector2(-22, 13), Vector2(44, 17)), Color(color, 0.8), false, 1.0)
	_centered(font, at + Vector2(0, 26), "%03d" % posmod(roundi(heading), 360), 13, color)


## An arc around the reticle on the side the damage came from (`relative`:
## the attacker's bearing minus the view's, radians; 0 = ahead).
func _draw_damage_arc(center: Vector2, relative: float, k: float) -> void:
	var screen_angle := relative - PI * 0.5  # 0 ahead = up on screen
	draw_arc(center, 70.0, screen_angle - 0.35, screen_angle + 0.35, 16, Color(FirstPersonLook.HUD_RED, k * 0.9), 5.0)


## Dark canopy struts in the top corners and a dashboard edge (in a vehicle).
func _draw_canopy(color: Color) -> void:
	var w := size.x
	var h := size.y
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.2, 0), Vector2(w * 0.05, h * 0.45), Vector2(0, h * 0.5)]), color)
	draw_colored_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w * 0.8, 0), Vector2(w * 0.95, h * 0.45), Vector2(w, h * 0.5)]), color)
	draw_rect(Rect2(0, 0, w, 6), color)
	draw_line(Vector2(w * 0.2, 0), Vector2(w * 0.05, h * 0.45), Color(FirstPersonLook.HUD_GREEN, 0.25), 1.5)
	draw_line(Vector2(w * 0.8, 0), Vector2(w * 0.95, h * 0.45), Color(FirstPersonLook.HUD_GREEN, 0.25), 1.5)


## Compass bearing of a 2D heading, degrees: north (-y) is 0, east 90.
static func bearing_degrees(yaw: float) -> float:
	return fposmod(rad_to_deg(yaw) + 90.0, 360.0)


func _boxed(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_rect(Rect2(pos + Vector2(-width * 0.5 - 10, -font_size - 4), Vector2(width + 20, font_size + 12)), Color(0, 0.05, 0, 0.6))
	draw_rect(Rect2(pos + Vector2(-width * 0.5 - 10, -font_size - 4), Vector2(width + 20, font_size + 12)), Color(color, 0.8), false, 1.0)
	_centered(font, pos, text, font_size, color)


func _centered(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
