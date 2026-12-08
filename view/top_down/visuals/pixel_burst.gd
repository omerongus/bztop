class_name PixelBurst
extends Node2D
## One animated effect from assets/gfx/effects (explosion, hit, muzzle flash,
## smoke puff...), played once and freed, with its glowing pixels added on top
## and, for hot ones, a warm light on the ground that dies by the middle.

var key := "hit"
## Direction for effects drawn per heading (muzzle flashes).
var angle := 0.0
## Radius (px) of the warm light; 0 = none.
var light := 0.0
var _t := 0.0
var _shown := -1
var _glow: PaintLayer
var _light: PaintLayer


## Adds the effect `p_key` at ground point `at` under `parent`.
static func spawn(parent: Node, p_key: String, at: Vector2, p_angle := 0.0, p_light := 0.0, layer := 2) -> PixelBurst:
	var burst := PixelBurst.new()
	burst.key = p_key
	burst.angle = p_angle
	burst.light = p_light
	burst.position = at
	burst.z_index = layer
	parent.add_child(burst)
	return burst


## Seconds the effect lasts.
func duration() -> float:
	var info := SpriteCatalog.effect(key)
	return float(info.get("frames", 1)) / float(info.get("fps", 10))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if light > 0.0:
		_light = PaintLayer.add(self, "Light", _paint_light, true)
		_light.show_behind_parent = true
		_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if SpriteCatalog.texture("effects/%s_glow.png" % key):
		_glow = PaintLayer.add(self, "Glow", _paint_glow, true)


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration():
		queue_free()
		return
	if _frame() != _shown:
		_shown = _frame()
		queue_redraw()
		if _glow:
			_glow.queue_redraw()
	if _light and _t < duration() * 0.6:
		_light.queue_redraw()


func _frame() -> int:
	var info := SpriteCatalog.effect(key)
	return mini(int(_t * float(info.get("fps", 10))), int(info.get("frames", 1)) - 1)


func _draw() -> void:
	SpriteCatalog.draw_effect(self, key, _frame(), Vector2.ZERO, angle)


func _paint_glow(layer: PaintLayer) -> void:
	SpriteCatalog.draw_effect(layer, key, _frame(), Vector2.ZERO, angle, true)


func _paint_light(layer: PaintLayer) -> void:
	var strength := 0.6 * (1.0 - _t / (duration() * 0.5))
	if strength > 0.0:
		layer.draw_texture_rect(SpriteCatalog.light_texture(), Rect2(-light, -light, light * 2.0, light * 2.0), false,
			Color(GroundLight.WARM, strength))
