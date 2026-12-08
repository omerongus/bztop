shader_type canvas_item;
// Top-down view: old colour screen. Full-rect ColorRect, above the world, below the HUD.
// Does not bend the picture, so clicks still land where they should.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.5) = 1.0;
uniform float art_rows = 360.0; // art pixels from top to bottom

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 tap(vec2 uv, float spread) {
	vec2 o = vec2(spread, 0.0);
	return textureLod(screen_tex, uv, 0.0).rgb * 0.5 + (textureLod(screen_tex, uv - o, 0.0).rgb + textureLod(screen_tex, uv + o, 0.0).rgb) * 0.25;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	float k = 1.0 / (px.y * 1080.0); // effect sizes are given for 1080p
	vec2 d = (SCREEN_UV - 0.5) * 2.0 * vec2(1.0, px.x / px.y);
	float r2 = dot(d, d);
	vec2 fringe = d * r2 * 4.2 * k * strength * px;
	vec2 slip = vec2(1.15 * k * strength * px.x, 0.0);
	vec3 col = vec3(
		tap(SCREEN_UV - fringe + slip, 1.3 * k * px.x).r,
		tap(SCREEN_UV, 0.9 * k * px.x).g,
		tap(SCREEN_UV + fringe - slip, 1.5 * k * px.x).b);
	float lum = clamp(dot(col, vec3(0.30, 0.59, 0.11)), 0.0, 1.0);
	float row = abs(fract(SCREEN_UV.y * art_rows) - 0.5) * 2.0;
	col *= (1.0 - pow(row, 1.6) * (0.62 - 0.48 * sqrt(lum)) * strength) * 1.17;
	float stripe = mod(floor(SCREEN_UV.x / px.x), 3.0);
	vec3 mask = vec3(1.0 - 0.13 * strength);
	if (stripe < 0.5) { mask.r = 1.0; } else if (stripe < 1.5) { mask.g = 1.0; } else { mask.b = 1.0; }
	col *= mask * 1.05;
	col += (textureLod(screen_tex, SCREEN_UV, 2.5).rgb * 0.15 + textureLod(screen_tex, SCREEN_UV, 4.2).rgb * 0.13
		+ textureLod(screen_tex, SCREEN_UV, 5.8).rgb * 0.08) * strength;
	float tint = (soft_noise(SCREEN_UV * vec2(3.6, 2.1) + 7.0) - 0.5) * 0.45 * strength;
	col *= vec3(1.0 + tint, 1.0, 1.0 - tint);
	col *= 1.0 + (hash(floor(SCREEN_UV / px / 2.0) + floor(TIME * 12.0)) - 0.5) * 0.08 * strength;
	vec2 c = SCREEN_UV - 0.5;
	col *= 1.0 - 0.5 * strength * clamp((c.x * c.x * 1.15 + c.y * c.y) * 2.6 - 0.18, 0.0, 1.0);
	COLOR = vec4(col + vec3(0.006, 0.010, 0.009), 1.0);
}
