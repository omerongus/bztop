shader_type canvas_item;
// Shades flat ground art by the map's height field: lit slopes, cast shadows,
// brighter tops and broken contour lines. Contrast and bare rock grow with the
// slope across the climbing band; the cliff mask (too steep to drive) gets a
// bright lip toward the sun and a dark foot away from it. Zones also pass a mask to fray their edge. Snapped to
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
uniform float climb_slope; // Heightfield.CLIMB_SLOPE
uniform float cliff_slope; // Heightfield.CLIFF_SLOPE
uniform float art_pixel = 1.8;
uniform float rock_size = 576.0; // ground px covered by one rock tile

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float height(vec2 p) {
	return textureLod(heights, ((p - grid_origin) / cell + 0.5) / grid_size, 0.0).r;
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 c = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)),
		dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

float cliff_at(vec2 p) {
	// Ragged by a few px, so the grid the mask comes from doesn't show.
	p += (vec2(value_noise(p / 17.0), value_noise(p / 17.0 + 31.0)) - 0.5) * 13.0;
	return step(0.5, textureLod(cliffs, ((p - grid_origin) / cell + 0.5) / grid_size, 0.0).r);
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
	// 0 on easy ground, near full well before the limit, so climbs read clearly.
	float band = smoothstep(climb_slope * 0.7, cliff_slope * 0.75, length(g));
	float wall = cliff_at(p);
	float light = 1.0 + (dot(n, sun) - sun.z) * (0.95 + band * 0.7 + wall * 0.4);
	float shadow = 0.0;
	for (int i = 1; i <= 16; i++) {
		float d = float(i) * 18.0;
		shadow = max(shadow, clamp((height(p + vec2(-0.707, -0.707) * d) - (h + d * 0.42)) / 10.0, 0.0, 1.0));
	}
	light *= 1.0 - shadow * 0.35;
	light *= 1.0 + clamp(h / 280.0, -0.25, 0.5);
	// Walls keep enough light on the shaded side to still read as rock.
	light = max(light, wall > 0.5 ? 0.34 : mix(0.35, 0.2, band));
	float n0 = grain(pixel);
	light = floor(light * 9.0 + n0) / 9.0;
	vec4 base = COLOR; // already the texture times the draw colour
	vec3 stone = texture(rock, p / rock_size).rgb;
	float solid = step(0.01, base.a);
	// Climbable slopes: broken streaks of scree, thicker the steeper.
	float scree = step(grain(floor(pixel / vec2(2.0, 3.0)) + 3.0), band * 0.6);
	vec3 colour = mix(base.rgb, stone * vec3(1.12, 1.0, 0.82), max(band * 0.7, scree) * solid);
	// Walls: pale rock, a lit lip on the sun side, a black foot on the far side.
	colour = mix(colour, stone * 1.5, wall * solid);
	vec2 toward = vec2(-0.707, -0.707) * art_pixel;
	float lip = wall * (1.0 - cliff_at(p + toward * 4.0));
	float foot = wall * (1.0 - cliff_at(p - toward * 5.0));
	float cast_edge = (1.0 - wall) * cliff_at(p + toward * 5.0);
	light = mix(light, max(light, 1.0) * 1.5, lip);
	light *= 1.0 - 0.75 * max(foot, cast_edge);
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
