class_name BracketStyleBox
extends StyleBox
## Panel style of the HUD and menus: a riveted gunmetal bezel with two cut
## corners around a dark scanlined screen, with bright brackets in the screen's
## corners. A transparent bracket color draws the bezel and screen only.

## Width (px) of the metal bezel.
const BEZEL := 4.0
## Size (px) of the cut corners (top right and bottom left).
const CHAMFER := 9.0
## Distance (px) between scanlines.
const SCANLINE_STEP := 3.0

var bg_color := HudTheme.PANEL_COLOR
var bracket_color := HudTheme.PHOSPHOR
## Length (px) of each bracket arm.
var bracket := 8.0
## How solid the bezel and the screen are (0..1); the brackets always show.
var opacity := 1.0:
	set(value):
		opacity = value
		emit_changed()


func _init(p_bg := HudTheme.PANEL_COLOR, p_bracket := HudTheme.PHOSPHOR, margin := 6.0) -> void:
	bg_color = p_bg
	bracket_color = p_bracket
	content_margin_left = margin + BEZEL + 3.0
	content_margin_right = margin + BEZEL + 3.0
	content_margin_top = margin + BEZEL
	content_margin_bottom = margin + BEZEL


## `rect` as a polygon with its top right and bottom left corners cut.
static func chamfered(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := clampf(cut, 0.0, minf(rect.size.x, rect.size.y) * 0.4)
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([a, Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), b,
		Vector2(a.x + c, b.y), Vector2(a.x, b.y - c)])


func _draw(item: RID, rect: Rect2) -> void:
	var outer := chamfered(rect, CHAMFER)
	RenderingServer.canvas_item_add_polygon(item, outer, PackedColorArray([Color(HudTheme.METAL, 0.96 * opacity)]))
	# Bevel: lit from the top left.
	for i in outer.size():
		var lit := i == 0 or i == 1 or i == 5
		RenderingServer.canvas_item_add_line(item, outer[i], outer[(i + 1) % outer.size()],
			Color(HudTheme.METAL_LIGHT if lit else HudTheme.METAL_DARK, opacity), 1.0)
	var screen := rect.grow(-BEZEL)
	var inner := chamfered(screen, CHAMFER - 2.0)
	RenderingServer.canvas_item_add_polygon(item, inner, PackedColorArray([Color(bg_color, bg_color.a * opacity)]))
	for i in inner.size():
		RenderingServer.canvas_item_add_line(item, inner[i], inner[(i + 1) % inner.size()], Color(HudTheme.METAL_DARK, opacity), 1.0)
	var y := screen.position.y + SCANLINE_STEP
	while y < screen.end.y - CHAMFER:
		RenderingServer.canvas_item_add_rect(item, Rect2(screen.position.x + 1.0, y, screen.size.x - 2.0, 1.0), Color(0, 0, 0, 0.22 * opacity))
		y += SCANLINE_STEP
	# Rivets in the two square corners.
	for rivet: Vector2 in [rect.position + Vector2(2, 2), rect.end - Vector2(2, 2)]:
		RenderingServer.canvas_item_add_circle(item, rivet, 1.5, Color(HudTheme.METAL_LIGHT, opacity))
	if bracket_color.a <= 0.0:
		return
	var r := screen.grow(-2.0)
	var arm := minf(bracket, minf(r.size.x, r.size.y) * 0.3)
	for corner: Vector2 in [r.position, r.end]:
		var s := 1.0 if corner == r.position else -1.0
		RenderingServer.canvas_item_add_line(item, corner, corner + Vector2(arm * s, 0), bracket_color, 2.0)
		RenderingServer.canvas_item_add_line(item, corner, corner + Vector2(0, arm * s), bracket_color, 2.0)
