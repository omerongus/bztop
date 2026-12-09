shader_type canvas_item;
render_mode blend_add;
#include "team_paint.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;  // the item's modulate, kept
}

void fragment() {
	COLOR = team_paint(texture(TEXTURE, UV)) * tint;
}
