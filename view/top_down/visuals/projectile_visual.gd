class_name ProjectileVisual
extends Node2D
## Top-down shot: the pixel art of its kind (bullet, shell, rocket, mortar
## bomb) facing its flight, a muzzle flash where it left the barrel and, for
## rockets, a ragged smoke trail. Lobbed shots rise over a ground shadow.

## Ground px between rocket smoke puffs (each nudged).
const PUFF_SPACING := 14.0

var projectile: Projectile
var _kind := "shell"
var _glow: PaintLayer
var _last_puff := Vector2.ZERO


## Which shot art a weapon fires.
static func kind_of(data: WeaponData) -> String:
	if data.lobbed:
		return "mortar_bomb"
	if data.resource_path.get_file() == "rockets.tres":
		return "rocket_shot"
	return "bullet" if data.projectile_width <= 2.5 else "shell"


func _ready() -> void:
	projectile = get_parent() as Projectile
	z_index = 2  # over units and buildings
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kind = kind_of(projectile.data)
	_glow = PaintLayer.add(self, "Glow", _paint_glow, true)
	_last_puff = projectile.global_position
	global_rotation = 0.0
	var view := WorldView.of(get_tree())  # (the frame carries the direction, so no turning)
	if view and Visibility.player_sees(get_tree(), projectile.global_position):
		var gun := _kind == "bullet"
		PixelBurst.spawn(view, "muzzle_gun" if gun else "muzzle_cannon", muzzle_point(),
			projectile.direction.angle(), 24.0 if gun else 60.0)


## Where the flash goes: the tip of the barrel as drawn (the shot itself starts
## at the weapon, which may be a little off the art), else the shot's start.
func muzzle_point() -> Vector2:
	var unit := projectile.shooter as Unit if is_instance_valid(projectile.shooter) else null
	if unit and unit.turret:
		var top := SpriteCatalog.sheet(SpriteCatalog.art_name(SpriteCatalog.key_of(unit)), "top")
		if top.has("muzzle_x"):
			return unit.global_position + Vector2.from_angle(unit.turret.global_rotation) * float(top.muzzle_x)
	return projectile.global_position


func _process(_delta: float) -> void:
	visible = Visibility.player_sees(get_tree(), projectile.global_position)  # fog of war
	if projectile.data.lobbed:  # only a lobbed shot looks different as it flies
		queue_redraw()
		_glow.queue_redraw()
	var view := WorldView.of(get_tree())
	if _kind == "rocket_shot" and visible and view and projectile.global_position.distance_to(_last_puff) >= PUFF_SPACING:
		_last_puff = projectile.global_position
		PixelBurst.spawn(view, "smoke", _last_puff - projectile.direction * 14.0
			+ Vector2(randf_range(-3, 3), randf_range(-3, 3)), 0.0, 0.0, 1)


func _draw() -> void:
	if projectile.data.lobbed:
		draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.45))  # shadow on the ground
	_draw_shot(self, "texture")


func _paint_glow(layer: PaintLayer) -> void:
	_draw_shot(layer, "glow")


func _draw_shot(canvas: CanvasItem, key: String) -> void:
	var height := projectile.altitude()
	SpriteCatalog.draw_frame(canvas, SpriteCatalog.sheet(_kind, "hull"), projectile.direction.angle(),
		Vector2(0, -height * 0.5), key, Color.WHITE, 1.0 + height * 0.005)
