shader_type canvas_item;
// Cockpit and on-foot view: scratched periscope. Full-rect ColorRect, above the 3D view, below the HUD.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.5) = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Specks and scratches that stay put on the glass.
float dirt(vec2 p) {
	vec2 cell = floor(p / 190.0);
	vec2 at = (vec2(hash(cell + 3.1), hash(cell + 8.7)) * 0.8 + 0.1) * 190.0;
	float speck = (1.0 - smoothstep(0.8, 2.6, length(mod(p, 190.0) - at))) * step(0.35, hash(cell + 1.7));
	cell = floor(p / vec2(520.0, 270.0));
	vec2 q = mod(p, vec2(520.0, 270.0)) - vec2(60.0, 60.0 + hash(cell + 5.5) * 150.0);
	float slope = hash(cell + 2.2) * 0.7 - 0.4;
	float line = (1.0 - smoothstep(0.4, 1.3, abs(q.y - q.x * slope))) * step(0.0, q.x) * step(q.x, 80.0 + hash(cell + 4.4) * 280.0);
	return clamp(speck * 0.6 + line * 0.3 * step(0.25, hash(cell + 9.9)), 0.0, 1.0);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	float k = 1.0 / (px.y * 1080.0); // effect sizes are given for 1080p
	vec2 c = SCREEN_UV - 0.5;
	vec2 d = c * 2.0 * vec2(1.0, px.x / px.y);
	vec2 fringe = d * dot(d, d) * 5.2 * k * strength * px;
	float soft = 0.5 + 0.9 * clamp(dot(c, c) * 3.2 - 0.22, 0.0, 1.0);
	vec3 col = vec3(
		textureLod(screen_tex, SCREEN_UV - fringe, soft).r,
		textureLod(screen_tex, SCREEN_UV, soft).g,
		textureLod(screen_tex, SCREEN_UV + fringe, soft).b);
	vec3 wide = textureLod(screen_tex, SCREEN_UV, 3.6).rgb * 0.6 + textureLod(screen_tex, SCREEN_UV, 5.0).rgb * 0.5;
	float hot = clamp(dot(wide, vec3(0.30, 0.59, 0.11)) - 0.30, 0.0, 1.0);
	col += hot * vec3(1.0, 0.46, 0.24) * 0.75 * strength;
	float lum = dot(col, vec3(0.30, 0.59, 0.11));
	float film = hash(floor(SCREEN_UV / px / 2.0) + floor(TIME * 12.0) * 7.0) - 0.5;
	col = col * (1.0 + film * 0.26 * strength * (1.25 - lum * 0.6)) + film * 0.03 * strength;
	float around = dot(textureLod(screen_tex, SCREEN_UV, 6.5).rgb, vec3(0.30, 0.59, 0.11));
	vec2 p = SCREEN_UV / px / k;
	float spots = dirt(p);
	float smear = smoothstep(0.55, 0.9, soft_noise(p / 230.0 + 4.0) * 0.65 + soft_noise(p / 90.0) * 0.35);
	col = col * (1.0 - spots * 0.35) + spots * (around * 1.5 + 0.045) * vec3(1.0, 0.93, 0.8) * strength
		+ smear * (around * 0.30 + 0.006) * vec3(1.0, 0.9, 0.74) * strength;
	col *= 1.0 - 0.42 * strength * clamp((c.x * c.x * 1.15 + c.y * c.y) * 2.6 - 0.18, 0.0, 1.0);
	COLOR = vec4(col * vec3(1.03, 1.0, 0.95), 1.0);
}
