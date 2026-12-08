@tool
class_name GroundLight
## The light a vehicle or building throws on the ground (draw on an additive
## layer): team-coloured blobs under its lift fans and warm headlight cones,
## from the positions in the sprite's JSON turned with the real angle.

const WARM := Color(1.0, 0.72, 0.36)
const FAN_ALPHA := 0.45
## Headlight cone: length in px, half width in radians, strength.
const CONE_LENGTH := 130.0
const CONE_HALF := 0.26
const CONE_ALPHA := 0.3


static func team_light(team: Team.Id) -> Color:
	return Color(1.0, 0.24, 0.15) if team == Team.Id.RED else Color(0.2, 0.5, 1.0)


static func draw(canvas: CanvasItem, sheet: Dictionary, angle: float, team: Team.Id, lamps: bool) -> void:
	var tex := SpriteCatalog.light_texture()
	for fan in sheet.get("fans", []):
		var at := Vector2(fan[0] - 3.0, fan[1] * 1.5).rotated(angle)
		var radius: float = 20.0 + fan[2] * 3.0
		canvas.draw_texture_rect(tex, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false,
			Color(team_light(team), FAN_ALPHA))
	for glow in sheet.get("ground_glow", []):  # [x, y, radius, channel, amount]
		var at := Vector2(glow[0], glow[1]).rotated(angle)
		var color := team_light(team) if glow[3] == "team" else WARM
		canvas.draw_texture_rect(tex, Rect2(at - Vector2.ONE * glow[2], Vector2.ONE * glow[2] * 2.0), false,
			Color(color, minf(glow[4] * 0.3, 0.4)))
	if not lamps:
		return
	for head in sheet.get("headlights", []):
		var from := Vector2(head[0], head[1]).rotated(angle)
		var left := from + Vector2.from_angle(angle - CONE_HALF) * CONE_LENGTH
		var right := from + Vector2.from_angle(angle + CONE_HALF) * CONE_LENGTH
		canvas.draw_polygon(PackedVector2Array([from, left, right]),
			PackedColorArray([Color(WARM, CONE_ALPHA), Color(WARM, 0.0), Color(WARM, 0.0)]))
