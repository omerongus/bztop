class_name ProjectileVisual
extends Node2D
## Top-down shot: a short streak tinted toward the shooter's team colour (tells
## who is firing and keeps tracers apart from yellow scrap).

var projectile: Projectile


func _ready() -> void:
	projectile = get_parent() as Projectile
	z_index = 2  # over units and buildings


func _process(_delta: float) -> void:
	visible = Visibility.player_sees(get_tree(), projectile.global_position)  # fog of war
	if projectile.data.lobbed:
		queue_redraw()  # the arc changes every frame


## Lobbed shell, top-down: a shadow on the ground and the shell lifted "up"
## the screen by its altitude, growing as it climbs.
func _draw_shell(data: WeaponData) -> void:
	var height := projectile.altitude()
	draw_set_transform(Vector2.ZERO, -projectile.rotation)  # screen-aligned offsets
	draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.35))
	var color := data.projectile_color.lerp(Team.color_of(projectile.team).lightened(0.3), 0.5)
	draw_circle(Vector2(0, -height * 0.5), 4.0 + height * 0.02, color)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var data := projectile.data
	if data.lobbed:
		_draw_shell(data)
		return
	var length := clampf(data.projectile_speed * 0.02, 8.0, 40.0)
	var color := data.projectile_color.lerp(Team.color_of(projectile.team).lightened(0.3), 0.7)
	draw_line(Vector2(-length, 0), Vector2.ZERO, Color(color, 0.3), data.projectile_width * 3.0)  # glow
	draw_line(Vector2(-length, 0), Vector2.ZERO, color, data.projectile_width)
