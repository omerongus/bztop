shader_type spatial;
// The 3D view's ground, in the top-down view's tiles and rules: zones by
// vertex colour (frayed), climbs with scree that thickens with the slope, and
// walls (the cliff mask) as pale rock with a lit lip and a dark foot.
render_mode specular_disabled;

uniform sampler2D plain : filter_nearest, repeat_enable, source_color;
uniform sampler2D rock : filter_nearest, repeat_enable, source_color;
uniform sampler2D swamp : filter_nearest, repeat_enable, source_color;
uniform sampler2D rubble : filter_nearest, repeat_enable, source_color;
uniform sampler2D lake : filter_nearest, repeat_enable, source_color;
uniform sampler2D cliffs : filter_linear, repeat_disable;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec4 fog_area;
uniform bool fogged = false;
uniform bool hills = false;
uniform float tile_size = 576.0;
uniform float metre = 0.1; // metres per ground px
uniform vec2 grid_origin;
uniform vec2 grid_size = vec2(1.0);
uniform float cell = 24.0;
uniform float climb_slope = 0.45;
uniform float cliff_slope = 1.2;

varying vec3 world_pos;
varying vec3 world_normal;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float cliff_at(vec2 p) {
	p += (vec2(grain(floor(p / 9.0)), grain(floor(p / 9.0) + 31.0)) - 0.5) * 9.0;
	return step(0.5, textureLod(cliffs, ((p - grid_origin) / cell + 0.5) / grid_size, 0.0).r);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec2 p = world_pos.xz / metre; // ground px
	vec2 pixel = floor(p / 1.8);
	p = (pixel + 0.5) * 1.8; // one colour per art pixel
	vec2 uv = p / tile_size;
	vec3 colour = texture(plain, uv).rgb * 1.25;
	vec3 stone = texture(rock, uv).rgb;
	float light = 1.0;
	if (hills) {
		vec3 zone = COLOR.rgb;
		float fray = 0.25 + 0.5 * grain(floor(pixel / 3.0));
		colour = mix(colour, texture(swamp, uv).rgb * 1.2, step(fray, zone.r));
		colour = mix(colour, texture(rubble, uv).rgb * 1.2, step(fray, zone.g));
		colour = mix(colour, texture(lake, uv).rgb * 1.2, step(fray, zone.b));
		float ny = clamp(normalize(world_normal).y, 0.05, 1.0);
		float rise = sqrt(1.0 / (ny * ny) - 1.0);
		float band = smoothstep(climb_slope * 0.7, cliff_slope * 0.75, rise);
		float scree = step(grain(floor(pixel / vec2(2.0, 3.0)) + 3.0), band * 0.6);
		colour = mix(colour, stone * vec3(1.35, 1.15, 0.9), max(band * 0.7, scree));
		float wall = cliff_at(p);
		vec2 toward = vec2(-0.707, -0.707) * 1.8;
		colour = mix(colour, stone * 1.55, wall);
		float lip = wall * (1.0 - cliff_at(p + toward * 4.0));
		float foot = wall * (1.0 - cliff_at(p - toward * 5.0));
		light = mix(1.0, 1.45, lip);
		light *= 1.0 - 0.7 * max(foot, (1.0 - wall) * cliff_at(p + toward * 5.0));
		light *= 1.0 + clamp(world_pos.y / 60.0, -0.2, 0.35);
	}
	if (fogged) {
		float dark = texture(fog, (p - fog_area.xy) / fog_area.zw).a;
		light *= 1.0 - dark * 0.9;
	}
	ALBEDO = colour * light;
	ROUGHNESS = 1.0;
}
