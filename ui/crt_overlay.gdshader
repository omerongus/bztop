shader_type canvas_item;
// CrtOverlay: darkens and faintly tints what is under it; no screen read.

void fragment() {
	float scan = step(0.5, fract(FRAGCOORD.y / 3.0)) * 0.12;
	vec2 from_centre = UV - 0.5;
	float vignette = smoothstep(0.35, 0.8, length(from_centre)) * 0.55;
	float flicker = 0.012 * sin(TIME * 47.0);
	float band = smoothstep(0.08, 0.0, abs(fract(UV.y - TIME * 0.09) - 0.5)) * 0.035;
	float dark = clamp(scan + vignette + flicker, 0.0, 1.0);
	COLOR = vec4(vec3(0.3, 1.0, 0.45) * step(dark, 0.001 + band), max(dark, band));
}
