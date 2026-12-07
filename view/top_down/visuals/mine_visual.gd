class_name MineVisual
extends Node2D
## Top-down mine: a small dark disc with a team-coloured rim and a light that
## blinks once armed. Hidden unless the player's team sees it (Mine.seen_by).

## Seconds until the next visibility check.
var _check := 0.0
## The mine sprite (SpriteCatalog.MINE), or null.
var _sprite: Texture2D


func _ready() -> void:
	material = SpriteCatalog.team_material()
	_sprite = SpriteCatalog.texture(SpriteCatalog.MINE)


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		var mine := get_parent() as Mine
		visible = mine != null and mine.seen_by(Visibility.player_team(get_tree()))
	queue_redraw()


func _draw() -> void:
	var mine := get_parent() as Mine
	if mine == null:
		return
	var color := Team.color_of(mine.team)
	(material as ShaderMaterial).set_shader_parameter("team_color", color.darkened(0.2))
	if _sprite:
		draw_texture_rect(_sprite, Rect2(-11, -11, 22, 22), false)
	else:
		draw_circle(Vector2.ZERO, 7.0, Color(0.12, 0.12, 0.1))
		draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 16, color.darkened(0.2), 1.5)
		for i in 4:
			var dir := Vector2.RIGHT.rotated(i * PI * 0.5 + PI * 0.25)
			draw_line(dir * 7.0, dir * 10.0, Color(0.3, 0.3, 0.28), 1.5)
	var lit := not mine.is_armed() or fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.3
	if lit:
		draw_circle(Vector2.ZERO, 2.2, Color(1.0, 0.35, 0.25) if mine.is_armed() else Color(1.0, 0.8, 0.3))
