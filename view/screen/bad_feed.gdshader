shader_type canvas_item;
// Failing video link. Fade strength up on heavy damage, jamming or a lost unit, then back to 0. Never leave it on.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.5) = 0.0;
uniform float art_rows = 360.0;

const vec3 LUMA = vec3(0.30, 0.59, 0.11);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	float k = 1.0 / (px.y * 1080.0); // effect sizes are given for 1080p
	float tick = floor(TIME * 15.0);
	float row = floor(SCREEN_UV.y * art_rows);
	float jump = (hash(vec2(row, tick)) - 0.5) * 2.2 + step(0.985, hash(vec2(row, tick + 3.0))) * 7.0;
	float tear = fract(0.8 - TIME * 0.11) * art_rows;
	jump += (1.0 - smoothstep(0.0, 3.0, abs(row - tear))) * 15.0;
	vec2 uv = SCREEN_UV - vec2(jump * k * strength * px.x, 0.0);
	float s = k * px.x;
	vec3 here = textureLod(screen_tex, uv, 0.0).rgb;
	float y = dot(here, LUMA);
	float around = (dot(textureLod(screen_tex, uv - vec2(2.6 * s, 0.0), 0.0).rgb, LUMA) + dot(textureLod(screen_tex, uv + vec2(2.6 * s, 0.0), 0.0).rgb, LUMA)) * 0.5;
	float bright = y + (y - around) * 0.75 * strength + dot(textureLod(screen_tex, uv - vec2(15.0 * s, 0.0), 0.0).rgb, LUMA) * 0.075 * strength;
	vec3 smear = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		smear += textureLod(screen_tex, uv - vec2((4.5 + (float(i) - 3.0) * 2.6) * s, 0.0), 1.0).rgb;
	}
	smear /= 7.0;
	vec3 chroma = mix(here - y, (smear - dot(smear, LUMA)) * 1.22, min(strength, 1.0));
	vec3 col = vec3(bright) + chroma;
	col += (hash(floor(SCREEN_UV / px / 2.0) + tick) - 0.5) * 0.06 * strength * (0.6 + y * 1.5);
	col *= 1.0 - 0.10 * strength * mod(row, 2.0);
	float start = hash(vec2(row, tick + 11.0));
	float along = (SCREEN_UV.x - start) / 0.11;
	col += step(0.993, hash(vec2(row, floor(TIME * 6.0)))) * step(0.0, along) * step(along, 1.0) * (0.42 - 0.37 * along) * strength;
	vec2 c = SCREEN_UV - 0.5;
	col *= 1.0 - 0.34 * strength * clamp((c.x * c.x * 1.15 + c.y * c.y) * 2.6 - 0.18, 0.0, 1.0);
	COLOR = vec4(mix(col, col * vec3(0.97, 1.02, 0.97) + vec3(0.012, 0.016, 0.018), min(strength, 1.0)), 1.0);
}
