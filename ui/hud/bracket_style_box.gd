class_name BracketStyleBox
extends StyleBox
## Panel style of the HUD: a dark fill, a faint frame and bright corner
## brackets, like the frame of a military vector display.

var bg_color := Color(0.02, 0.05, 0.03, 0.82)
var frame_color := Color(0.3, 0.6, 0.35, 0.35)
var bracket_color := Color(0.5, 1.0, 0.6, 0.85)
## Length (px) of each bracket arm.
var bracket := 7.0


func _init(p_bg := Color(0.02, 0.05, 0.03, 0.82), p_bracket := Color(0.5, 1.0, 0.6, 0.85), margin := 6.0) -> void:
	bg_color = p_bg
	bracket_color = p_bracket
	frame_color = Color(p_bracket, p_bracket.a * 0.35)
	content_margin_left = margin + 2.0
	content_margin_right = margin + 2.0
	content_margin_top = margin
	content_margin_bottom = margin


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	RenderingServer.canvas_item_add_rect(to_canvas_item, rect, bg_color)
	var r := rect.grow(-0.5)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		RenderingServer.canvas_item_add_line(to_canvas_item, a, b, frame_color, 1.0)
	var arm := minf(bracket, minf(r.size.x, r.size.y) * 0.4)
	for corner: Vector2 in corners:
		var sx := 1.0 if corner.x <= r.get_center().x else -1.0
		var sy := 1.0 if corner.y <= r.get_center().y else -1.0
		RenderingServer.canvas_item_add_line(to_canvas_item, corner, corner + Vector2(arm * sx, 0), bracket_color, 2.0)
		RenderingServer.canvas_item_add_line(to_canvas_item, corner, corner + Vector2(0, arm * sy), bracket_color, 2.0)
