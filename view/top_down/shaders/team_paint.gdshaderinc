// Team paint swap. The sprites' team paint is drawn in marker colours (see
// sfgfx/palette.py KEY_*): five ramp shades, the same five worn, and the
// bright and deep lights. Each marker is replaced by the matching colour of
// the chosen team; every other pixel passes through. Needs nearest filtering.
uniform vec4 ramp0;
uniform vec4 ramp1;
uniform vec4 ramp2;
uniform vec4 ramp3;
uniform vec4 ramp4;
uniform vec4 worn0;
uniform vec4 worn1;
uniform vec4 worn2;
uniform vec4 worn3;
uniform vec4 worn4;
uniform vec4 bright;
uniform vec4 deep;

vec4 team_paint(vec4 c) {
	vec3 k = round(c.rgb * 255.0);
	if (k.b != 1.0 || k.r > 33.0 || mod(k.r - 1.0, 8.0) != 0.0) {
		return c;  // not a marker
	}
	vec4 swap = c;
	float level = (k.r - 1.0) / 8.0;
	if (k.g == 254.0) {
		swap = level < 0.5 ? ramp0 : level < 1.5 ? ramp1 : level < 2.5 ? ramp2 : level < 3.5 ? ramp3 : ramp4;
	} else if (k.g == 253.0) {
		swap = level < 0.5 ? worn0 : level < 1.5 ? worn1 : level < 2.5 ? worn2 : level < 3.5 ? worn3 : worn4;
	} else if (k.g == 252.0 && k.r == 1.0) {
		swap = bright;
	} else if (k.g == 251.0 && k.r == 1.0) {
		swap = deep;
	}
	return vec4(swap.rgb, c.a);
}
