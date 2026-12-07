shader_type canvas_item;
// Team colours for top-down sprites: magenta areas of a texture (red and
// blue high, green low) take team_color, shaded by how bright the magenta
// is; every other pixel keeps its own colour. Modulate (draw colour, node
// modulate) still applies, so plain shapes drawn with this material look
// as before.

uniform vec4 team_color : source_color = vec4(1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 raw = texture(TEXTURE, UV);
	float mask = smoothstep(0.06, 0.2, min(raw.r, raw.b) - raw.g);  // low: anti-aliased magenta edges count too
	vec3 team = team_color.rgb * (raw.r + raw.b) * 0.5;
	COLOR = vec4(mix(raw.rgb, team, mask), raw.a) * v_modulate;
}
