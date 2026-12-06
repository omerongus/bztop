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


func _draw() -> void:
	var data := projectile.data
	var length := clampf(data.projectile_speed * 0.02, 8.0, 40.0)
	var color := data.projectile_color.lerp(Team.color_of(projectile.team).lightened(0.3), 0.7)
	draw_line(Vector2(-length, 0), Vector2.ZERO, color, data.projectile_width)
