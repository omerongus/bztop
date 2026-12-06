class_name FoundryVisual
extends Node2D
## Top-down Foundry: team-coloured block, health bar and name under it,
## production bar above it, the unload (deposit) ring, the repair ring of its
## ServiceAura, and the rally flag of the player's own Foundry.

## Height of the health and production bars in px.
const BAR_HEIGHT := 6.0

var foundry: Foundry


func _ready() -> void:
	foundry = get_parent() as Foundry


func _process(_delta: float) -> void:
	# Fog of war: an enemy Foundry shows once found (buildings don't move).
	visible = foundry.is_players() or Visibility.player_explored(get_tree(), foundry.global_position)
	if visible:
		queue_redraw()  # health, production and rally change often enough


func _draw() -> void:
	if foundry == null or foundry.health == null:
		return
	var color := Team.color_of(foundry.team)
	var size := foundry.size
	var mine := foundry.is_players()
	var font := ThemeDB.fallback_font
	var r := Rect2(-size * 0.5, size)
	draw_rect(r, color.darkened(0.55))
	draw_rect(r, color, false, 3.0)
	draw_rect(r.grow(-size.x * 0.3), color.darkened(0.2))
	draw_arc(Vector2.ZERO, foundry.deposit_radius, 0.0, TAU, 48, Color(color, 0.2), 1.0)
	if mine:
		_centered(font, Vector2(0, -foundry.deposit_radius - 4.0), "UNLOAD SCRAP", 11, Color(color, 0.45))
	_draw_service_ring(font)
	# Health bar and name under the building.
	var bar := Rect2(-size.x * 0.5, size.y * 0.5 + 8.0, size.x, BAR_HEIGHT)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	var ratio := foundry.health.ratio()
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(1, 0.3, 0.2).lerp(Color(0.3, 1, 0.4), ratio))
	_centered(font, bar.position + Vector2(bar.size.x * 0.5, BAR_HEIGHT + 15.0),
		"YOUR FOUNDRY" if mine else "ENEMY FOUNDRY", 13, color.lightened(0.35))
	# Production progress above the building.
	var item := foundry.production.current()
	if item:
		var top := Rect2(-size.x * 0.5, -size.y * 0.5 - 8.0 - BAR_HEIGHT, size.x, BAR_HEIGHT)
		draw_rect(top, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top.position, Vector2(top.size.x * foundry.production.current_ratio(), top.size.y)), color.lightened(0.3))
		draw_string(font, top.position + Vector2(0, -4), "Building " + item.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
	if mine:
		var exit := foundry.exit_offset
		var rally := foundry.rally_offset
		draw_dashed_line(exit, rally, Color(color, 0.5), 1.5, 8.0)
		draw_line(rally, rally + Vector2(0, -26), color.lightened(0.4), 2.0)
		draw_colored_polygon(PackedVector2Array([rally + Vector2(0, -26), rally + Vector2(14, -21),
			rally + Vector2(0, -16)]), color.lightened(0.4))


func _draw_service_ring(font: Font) -> void:
	var aura := foundry.get_node_or_null("ServiceAura") as ServiceAura
	if aura == null:
		return
	var color := Color(0.4, 1.0, 0.6, 0.12)
	draw_arc(aura.position, aura.radius, 0.0, TAU, 64, color, 2.0)
	_centered(font, aura.position + Vector2(0, aura.radius + 14.0), "REPAIR + REARM", 11, Color(color, 0.4))


## Draws `text` centred horizontally on `pos` (baseline at pos.y).
func _centered(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, pos - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
