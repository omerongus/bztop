class_name CrtOverlay
extends ColorRect
## Old-tube look laid over a menu: scanlines, a slow rolling band, flicker and
## darkened corners. Only over menus (it would cost readability in a match);
## never takes the mouse.

const SHADER := preload("res://ui/crt_overlay.gdshader")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader_material := ShaderMaterial.new()
	shader_material.shader = SHADER
	material = shader_material
