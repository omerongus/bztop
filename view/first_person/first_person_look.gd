class_name FirstPersonLook
## The first-person art direction in one place: military retro-futurism, a
## cold-war tank crew on a dead moon. Dark sky with stars and a ringed planet,
## low sun, night regolith ground with a faint survey grid, and phosphor-green
## and amber HUD colours (the glass over it is ScreenEffects).
## All shaders and colours are original.

## HUD phosphor green (normal readouts).
const HUD_GREEN := Color(0.45, 1.0, 0.55)
## HUD amber (warnings, hits).
const HUD_AMBER := Color(1.0, 0.72, 0.25)
## HUD red (danger).
const HUD_RED := Color(1.0, 0.32, 0.25)
## Night haze: fog and sky band.
const DUST := Color(0.13, 0.15, 0.21)
## Cool fill light, so the shaded sides keep their colours at night.
const MOONLIGHT := Color(0.52, 0.58, 0.74)
## Rotation of the sun (low, for long shadows).
const SUN_ROTATION := Vector3(-27.0, 38.0, 0.0)


static func environment() -> Environment:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = _shader(SKY_SHADER)
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MOONLIGHT
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true  # emissive trims, hatches and tracers bloom a little
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = DUST
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.12
	return env


static func sun() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = SUN_ROTATION
	light.light_color = Color(1.0, 0.9, 0.78)
	light.light_energy = 1.15
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 100.0
	return light


static func ground_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _shader(GROUND_SHADER)
	return material


## Emissive material: team trims, hover glow, hatch glass.
static func glow(color: Color, energy := 1.5) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


## Unshaded material that fades (explosions, smoke, tracers).
static func fading(color: Color, additive := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return material


static func _shader(code: String) -> Shader:
	var shader := Shader.new()
	shader.code = code
	return shader


const SKY_SHADER := """
shader_type sky;
uniform vec3 zenith = vec3(0.015, 0.02, 0.05);
uniform vec3 horizon = vec3(0.13, 0.15, 0.21);
uniform vec3 below = vec3(0.04, 0.045, 0.065);
uniform vec3 planet_dir = vec3(-0.55, 0.32, -0.77);
uniform float planet_size = 0.2;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = h > 0.0 ? mix(horizon, zenith, pow(clamp(h, 0.0, 1.0), 0.4)) : mix(horizon * 0.7, below, clamp(-h * 5.0, 0.0, 1.0));
	if (h > 0.0) {
		float star = step(0.9978, hash(floor(d * 260.0)));
		col += star * vec3(0.85, 0.9, 1.0) * clamp(h * 2.5 - 0.1, 0.0, 1.0);
	}
	vec3 pd = normalize(planet_dir);
	vec3 right = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, pd);
	float facing = dot(d, pd);
	if (facing > 0.0) {
		vec2 uv = vec2(dot(d, right), dot(d, up)) / sin(planet_size);
		float r2 = dot(uv, uv);
		float tilt = uv.y + uv.x * 0.28;
		float ring_r = length(vec2(uv.x, tilt * 4.2));
		float ring = smoothstep(1.32, 1.36, ring_r) * (1.0 - smoothstep(1.86, 1.92, ring_r)) * (0.55 + 0.25 * sin(ring_r * 40.0));
		bool behind = r2 < 1.0 && tilt > 0.0;
		if (r2 < 1.0) {
			vec3 n = vec3(uv, sqrt(1.0 - r2));
			float lit = clamp(dot(n, normalize(vec3(0.65, 0.35, 0.65))), 0.0, 1.0);
			float bands = 0.5 + 0.5 * sin(uv.y * 17.0 + sin(uv.x * 3.0 + uv.y * 5.0) * 1.4);
			vec3 surface = mix(vec3(0.42, 0.27, 0.2), vec3(0.72, 0.58, 0.4), bands);
			col = mix(col, surface * (0.08 + 0.92 * lit), smoothstep(1.0, 0.97, r2));
		}
		if (!behind) {
			col = mix(col, vec3(0.75, 0.66, 0.52), ring * 0.8);
		}
	}
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += vec3(1.0, 0.86, 0.62) * pow(s, 900.0) * 4.0 + vec3(0.55, 0.38, 0.22) * pow(s, 6.0) * 0.35;
	COLOR = col;
}
"""

const GROUND_SHADER := """
shader_type spatial;
uniform vec3 base_color = vec3(0.115, 0.13, 0.17);
uniform vec3 dark_color = vec3(0.055, 0.063, 0.095);
uniform vec3 line_color = vec3(0.2, 0.225, 0.265);
// 1 on the hills mesh, whose vertex colours carry the terrain zones; the flat
// plane has no vertex colours (they would read as white).
uniform float paint = 0.0;
varying vec3 world_pos;
varying float slope;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = 1.0 - NORMAL.y;
}

void fragment() {
	vec2 q = world_pos.xz;
	float n = noise(q * 0.08) * 0.6 + noise(q * 0.5) * 0.3 + noise(q * 3.0) * 0.1;
	vec3 ground = mix(dark_color, base_color, n);
	// Hilly maps: terrain colour from the vertices, bare rock when steep, paler tops.
	ground = mix(ground, COLOR.rgb * (0.6 + n * 0.5), COLOR.a * paint);
	ground = mix(ground, vec3(0.16, 0.15, 0.15) * (0.5 + noise(q * 0.9)), smoothstep(0.1, 0.3, slope));
	ground *= 1.0 + clamp(world_pos.y / 22.0, -0.3, 0.7);
	vec2 p = q / 10.0;
	vec2 g = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float line = (1.0 - min(min(g.x, g.y), 1.0)) * 0.55;
	ALBEDO = mix(ground, line_color, line);
	EMISSION = line_color * line * 0.25;
	ROUGHNESS = 1.0;
}
"""
