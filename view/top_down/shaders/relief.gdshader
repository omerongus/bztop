shader_type canvas_item;
// Shades flat ground art by the map's height field: lit slopes, cast shadows,
// brighter tops, broken contour lines and bare rock exactly where the ground is
// too steep to drive (the cliff mask). Zones also pass a mask to fray their edge. Snapped to
// the art pixel grid, in steps with irregular grain. Sun at the upper left,
// like the sprites.

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D rock : filter_nearest, repeat_enable;
uniform sampler2D cliffs : filter_linear, repeat_disable;
uniform sampler2D zone_mask : filter_linear, repeat_disable;
uniform bool masked = false;
uniform vec2 mask_origin;
uniform vec2 mask_extent;
uniform vec2 grid_origin;
uniform vec2 grid_size; // grid points
uniform float cell = 24.0;
uniform float art_pixel = 1.8;
uniform float rock_size = 576.0; // ground px covered by one rock tile

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float height(vec2 p) {
	return textureLod(heights, ((p - grid_origin) / cell + 0.5) / grid_size, 0.0).r;
}

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 pixel = floor(world / art_pixel);
	vec2 p = (pixel + 0.5) * art_pixel;
	float h = height(p);
	vec2 g = vec2(height(p + vec2(cell, 0.0)) - height(p - vec2(cell, 0.0)),
		height(p + vec2(0.0, cell)) - height(p - vec2(0.0, cell))) / (cell * 2.0);
	vec3 sun = normalize(vec3(-1.0, -1.0, 1.0));
	vec3 n = normalize(vec3(-g * 1.6, 1.0));
	float light = 1.0 + (dot(n, sun) - sun.z) * 0.95;
	float shadow = 0.0;
	for (int i = 1; i <= 16; i++) {
		float d = float(i) * 18.0;
		shadow = max(shadow, clamp((height(p + vec2(-0.707, -0.707) * d) - (h + d * 0.42)) / 10.0, 0.0, 1.0));
	}
	light *= 1.0 - shadow * 0.35;
	light *= 1.0 + clamp(h / 280.0, -0.25, 0.5);
	light = max(light, 0.35);
	float n0 = grain(pixel);
	light = floor(light * 9.0 + n0) / 9.0;
	vec4 base = COLOR; // already the texture times the draw colour
	float cliff = textureLod(cliffs, ((p - grid_origin) / cell + 0.5) / grid_size, 0.0).r;
	float steep = step(0.5, cliff + (grain(floor(pixel / 3.0)) - 0.5) * 0.35);
	vec3 stone = texture(rock, p / rock_size).rgb * 0.85;
	vec3 colour = mix(base.rgb, stone * 1.15, steep * 0.8 * step(0.01, base.a));
	// A dark foot line round the walls, so they read at a glance.
	light *= 1.0 - 0.3 * steep * (1.0 - step(0.75, cliff));
	// A contour every 24 px of height, one art pixel wide, with gaps.
	float level = floor(h / 24.0);
	float edge = float(level != floor(height(p + vec2(art_pixel, 0.0)) / 24.0)
		|| level != floor(height(p + vec2(0.0, art_pixel)) / 24.0));
	light += edge * step(0.35, grain(floor(pixel / 5.0))) * 0.2;
	vec3 tint = mix(vec3(0.85, 0.92, 1.12), vec3(1.1, 1.02, 0.9), clamp(h / 150.0 + 0.2, 0.0, 1.0));
	float alpha = base.a;
	if (masked) {
		float inside = textureLod(zone_mask, (p - mask_origin) / mask_extent, 0.0).r;
		alpha *= step(0.5, inside + (grain(floor(pixel / 2.0) + 7.0) - 0.5) * 0.8);
	}
	COLOR = vec4(colour * light * tint, alpha);
}
