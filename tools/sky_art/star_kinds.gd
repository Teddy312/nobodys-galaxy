extends SceneTree
## Pictures of the proposed kinds of star, seen from the cockpit. It patches the sky
## shader while it runs; the game itself still draws one kind of sun.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 540x1200 -s tools/sky_art/star_kinds.gd -- out_dir [name ...]

const CODE := """
uniform vec3 star_dir = vec3(0.0, 0.0, -1.0);
uniform float star_size = 0.15;       // half the angle the star fills
uniform vec3 hot : source_color = vec3(1.0);
uniform vec3 cool : source_color = vec3(0.5);
uniform vec3 halo : source_color = vec3(1.0);
uniform int star_kind = 0;
uniform float cells = 30.0;      // how many convection cells across
uniform float rough = 0.5;       // how strongly they show
uniform float spots = 0.0;
uniform float glow = 1.0;
uniform float loops = 0.0;       // prominences at the edge
uniform float star_t = 0.0;

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
vec3 h33(vec3 p) { return vec3(h3(p), h3(p + 19.19), h3(p + 47.47)); }
float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	return vn(p) * 0.5 + vn(p * 2.03) * 0.25 + vn(p * 4.01) * 0.15 + vn(p * 8.05) * 0.1;
}
// Cells of rising gas: bright in the middle, dark down the lanes between.
float worley(vec3 p) {
	vec3 i = floor(p);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 c = i + vec3(float(x), float(y), float(z));
		float d = length(c + h33(c) - p);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return b - a;
}

vec3 bands(vec3 c) { return floor(c * 24.0 + 0.5) / 24.0; }

// One ball of gas. q is in star radii from its middle. Returns colour and cover.
vec4 ball(vec2 q, vec3 hi, vec3 lo, float n_cells, float contrast, float spotty, float limb, float swell, float soft) {
	float lump = 1.0 + swell * (fbm(vec3(normalize(q + 1e-5) * 2.6, 3.0)) - 0.5);
	float r = length(q) / lump;
	if (r > 1.0) return vec4(0.0);
	vec3 n = vec3(q / lump, sqrt(max(1.0 - r * r, 0.0)));
	vec3 p = n + (vec3(fbm(n * 5.0), fbm(n * 5.0 + 7.0), fbm(n * 5.0 + 13.0)) - 0.5) * 0.5 + vec3(star_t * 0.02, 0.0, 0.0);
	float cell = smoothstep(0.0, 0.55, worley(p * n_cells * 0.5));
	float fine = fbm(p * n_cells * 1.6);
	float big = fbm(p * 3.0 + 4.0);
	float v = 0.55 + contrast * ((cell - 0.55) * 0.75 + (fine - 0.5) * 0.9 + (big - 0.5) * 0.8);
	vec3 c = mix(lo, hi, clamp(v, 0.0, 1.0));
	c += hi * smoothstep(0.85, 1.25, v) * 0.35;
	// Starspots: dark hearts in a paler ring, keeping to two belts.
	float sp = fbm(n * 4.2 + 21.0) - abs(abs(n.y) - 0.35) * 0.12;
	float thr = 0.74 - spotty * 0.14;
	if (spotty > 0.0) {
		c = mix(c, lo * 0.55, smoothstep(thr - 0.02, thr + 0.01, sp));
		c = mix(c, lo * 0.15, smoothstep(thr + 0.035, thr + 0.05, sp));
	}
	float mu = n.z;
	c *= 1.0 - limb * (1.0 - mu);
	c = mix(c, c * lo * 1.5, (1.0 - mu) * limb);
	float cover = 1.0 - smoothstep(1.0 - soft - fine * soft, 1.0, r);
	return vec4(c, cover);
}

// Light spilling round a star.
vec3 glare(vec2 q, vec3 tint, float power) {
	float r = max(length(q), 1.0);
	float out_by = r - 1.0;
	return tint * power * (0.75 * exp(-out_by * 7.0) + 0.3 * exp(-out_by * 1.6) + 0.07 / (r * r));
}

// Thin rays, as a camera makes of a fierce point.
float spikes(vec2 q, float len) {
	float a = exp(-abs(q.y) * 30.0) * exp(-abs(q.x) / len);
	float b = exp(-abs(q.x) * 30.0) * exp(-abs(q.y) / len);
	return a + b;
}

vec2 spin(vec2 v, float a) { return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y); }

vec3 star_view(vec3 ray, vec3 back) {
	float ahead = dot(ray, star_dir);
	if (ahead < 0.4) return back;
	vec3 sx = normalize(cross(star_dir, vec3(0.0, 1.0, 0.0)));
	vec3 sy = cross(sx, star_dir);
	vec2 at = vec2(dot(ray, sx), dot(ray, sy)) / ahead;
	at = (floor(at / 0.0042) + 0.5) * 0.0042;   // square pixels, like the planets
	vec2 q = at / star_size;
	float r = length(q);
	float ang = atan(q.y, q.x);
	vec3 col = back;

	if (star_kind == 0) {          // an ordinary star, and most giants
		col += glare(q, halo, glow);
		float fringe = fbm(vec3(cos(ang) * 9.0, sin(ang) * 9.0, r * 5.0 - star_t * 0.3));
		col += halo * step(1.0, r) * exp(-(r - 1.0) * 14.0) * smoothstep(0.35, 0.75, fringe) * min(glow, 1.0);
		if (loops > 0.0) {
			for (int i = 0; i < 4; i++) {
				float fi = float(i);
				float a0 = h3(vec3(fi, 3.0, 1.0)) * 6.283;
				vec2 foot = vec2(cos(a0), sin(a0)) * 1.0;
				float high = 0.09 + 0.17 * h3(vec3(fi, 5.0, 2.0));
				float d = abs(length((q - foot)) - high) + (fbm(vec3(q * 14.0, fi)) - 0.5) * 0.07;
				col += mix(halo, hot, 0.3) * loops * step(0.99, r) * smoothstep(0.035, 0.0, d);
			}
		}
		vec4 s = ball(q, hot, cool, cells, rough, spots, 0.55, 0.0, 0.015);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 1) {   // red giant: swollen, soft edged, breathing off its skin
		col += glare(q, halo, glow * 0.7);
		float air = fbm(vec3(q * 2.4, 2.0));
		col += halo * step(0.96, r) * exp(-(r - 1.0) * 4.5) * (0.2 + 0.7 * air) * 0.7;
		vec4 s = ball(q, hot, cool, cells, rough, 0.0, 0.75, 0.05, 0.09);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 2) {   // red supergiant: lumpy, a few enormous cells, its own dust
		col += glare(q, halo, glow * 0.6);
		float dust = fbm(vec3(q * 1.7, 9.0));
		float plume = smoothstep(0.46, 0.72, fbm(vec3(spin(q, r * 0.7) * 1.3, 4.0)));
		col = mix(col, cool * 0.55, plume * smoothstep(2.6, 1.1, r) * 0.75);
		col += halo * step(0.9, r) * exp(-(r - 1.0) * 3.0) * smoothstep(0.35, 0.8, dust) * 0.8;
		vec4 s = ball(q, hot, cool, cells, rough, 0.0, 0.7, 0.28, 0.13);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 3) {   // blue supergiant: vast, smooth, pouring out a wind
		col += glare(q, halo, glow);
		float wind = fbm(vec3(cos(ang) * 4.0, sin(ang) * 4.0, r * 1.8 - star_t * 0.5));
		col += halo * step(1.0, r) * smoothstep(0.42, 0.8, wind) * exp(-(r - 1.0) * 1.6) * 0.8;
		col += halo * spikes(q, 1.3) * 0.45;
		vec4 s = ball(q, hot, cool, cells, rough, 0.0, 0.45, 0.02, 0.04);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 4) {   // white dwarf: an Earth-sized ember, blinding
		col += glare(q, halo, 1.3);
		col += halo * spikes(q, 9.0) * 0.7;
		// The thin shell it threw off long ago.
		float wisp = fbm(vec3(q * 0.33, 5.0));
		float rr = length(q * vec2(1.0, 1.25));
		col += mix(vec3(0.1, 0.55, 0.5), vec3(0.6, 0.12, 0.25), smoothstep(9.5, 12.5, rr)) * exp(-pow((rr - 10.0 - wisp * 4.0 + 2.0) / 1.5, 2.0)) * smoothstep(0.25, 0.75, wisp) * 0.65;
		if (r < 1.0) col = mix(vec3(1.0), hot, smoothstep(0.55, 1.0, r));
	} else if (star_kind == 5) {   // pulsar: a city-sized core with two sweeping beams
		vec2 ax = spin(q, -0.55);
		float along = abs(ax.y);
		float wide = 0.6 + along * 0.09;
		float beam = exp(-pow(ax.x / wide, 2.0)) * exp(-along / 38.0);
		float core = exp(-pow(ax.x / (wide * 0.3), 2.0)) * exp(-along / 30.0);
		col += halo * beam * (0.45 + 0.55 * fbm(vec3(ax.x * 0.7, along * 0.25 - star_t * 3.0, 1.0))) + vec3(0.8, 0.9, 1.0) * core * 0.8;
		// Magnetic field lines, loops from pole to pole.
		vec2 m = spin(q, -0.55);
		float th = atan(abs(m.x), m.y);
		float L = length(m) / max(pow(sin(th), 2.0), 0.02);
		for (int i = 1; i <= 3; i++) {
			float d = abs(L - 4.0 * float(i)) / float(i);
			col += halo * smoothstep(0.35, 0.0, d) * (0.3 - 0.06 * float(i));
		}
		float cloud = fbm(vec3(spin(q, r * 0.03) * 0.16, 12.0));
		col += mix(vec3(0.5, 0.16, 0.45), vec3(0.1, 0.3, 0.6), fbm(vec3(q * 0.08, 2.0))) * smoothstep(0.45, 0.8, cloud) * exp(-r / 22.0) * 0.8;
		col += glare(q, halo, 1.2);
		if (r < 1.0) col = vec3(1.0);
	} else if (star_kind == 6) {   // brown dwarf: never caught light; banded weather
		col += halo * step(1.0, r) * exp(-(r - 1.0) * 16.0) * 0.45;
		if (r < 1.0) {
			vec3 n = vec3(q, sqrt(1.0 - r * r));
			n.xy = spin(n.xy, -0.25);
			float warp = fbm(n * 4.0) - 0.5;
			float lat = n.y + warp * 0.16 + (fbm(n * 12.0) - 0.5) * 0.05;
			float band = vn(vec3(lat * 9.0, 0.5, 0.5)) * 0.65 + vn(vec3(lat * 23.0, 2.5, 0.5)) * 0.35;
			vec3 c = mix(cool, hot, smoothstep(0.25, 0.75, band));
			float storm = length((n.xy - vec2(0.3, -0.28)) * vec2(1.0, 2.0));
			c = mix(c, hot * 1.35, smoothstep(0.17, 0.11, storm));
			c = mix(c, cool * 0.7, smoothstep(0.08, 0.05, storm));
			c += vec3(1.0, 0.3, 0.1) * smoothstep(0.62, 0.8, fbm(n * 6.0 + 2.0)) * 0.18;   // heat through gaps
			c *= 0.25 + 0.75 * pow(n.z, 0.6);
			// Aurora round the pole.
			float oval = abs(length(vec2(n.x, (n.y - 0.86) * 2.6)) - 0.3);
			c += vec3(0.2, 1.0, 0.7) * smoothstep(0.07, 0.0, oval) * (0.4 + 0.8 * fbm(n * 22.0));
			col = bands(c);
		}
	} else if (star_kind == 7) {   // Wolf-Rayet: a bare hot core inside what it has blown off
		float a = fbm(vec3(spin(q, r * 0.18) * 0.9, 31.0));
		float lumps = smoothstep(0.5, 0.78, fbm(vec3(q * 2.1, 8.0)));
		float shell = exp(-pow((r - 4.6 - a * 2.6 + 1.3) / 0.9, 2.0));
		col += mix(vec3(0.55, 0.15, 0.55), vec3(0.15, 0.6, 0.75), a) * shell * (0.25 + lumps) * 0.9;
		float jet = smoothstep(0.45, 0.8, fbm(vec3(cos(ang) * 7.0, sin(ang) * 7.0, r * 0.8 - star_t)));
		col += halo * jet * exp(-(r - 1.0) * 0.6) * 0.55 * step(1.0, r);
		col += glare(q, halo, 1.2);
		col += halo * spikes(q, 2.5) * 0.5;
		vec4 s = ball(q, hot, cool, 6.0, 0.4, 0.0, 0.3, 0.1, 0.15);
		col = mix(col, bands(s.rgb), s.a);
	} else if (star_kind == 8) {   // carbon star: deep ruby, wrapped in its own soot
		col += glare(q, halo, glow);
		col += halo * step(0.95, r) * exp(-(r - 1.0) * 3.0) * fbm(vec3(q * 2.0, 3.0)) * 0.8;
		vec4 s = ball(q, hot, cool, cells, rough, 0.0, 0.7, 0.1, 0.12);
		col = mix(col, bands(s.rgb), s.a);
		float soot = smoothstep(0.5, 0.68, fbm(vec3(spin(q, r * 0.9) * 1.8, 17.0)));
		col = mix(col, vec3(0.05, 0.015, 0.02), soot * smoothstep(2.4, 1.2, r) * 0.85);
	} else if (star_kind == 9) {   // young star: still gathering out of its disc, jets at the poles
		vec2 d = spin(q, 0.28);
		vec2 flat_d = vec2(d.x, d.y / 0.2);
		float dr = length(flat_d);
		float ring = vn(vec3(dr * 3.1, 1.0, 1.0)) * 0.6 + vn(vec3(dr * 9.0, 4.0, 1.0)) * 0.4;
		float inring = smoothstep(1.25, 1.55, dr) * smoothstep(5.2, 3.0, dr);
		vec3 dust = mix(vec3(0.95, 0.55, 0.25), vec3(0.2, 0.09, 0.07), smoothstep(1.4, 4.2, dr)) * (0.45 + 0.9 * ring);
		float jx = abs(d.x) / (0.07 + abs(d.y) * 0.03);
		col += vec3(0.5, 0.75, 1.0) * exp(-jx * jx) * exp(-abs(d.y) / 3.2) * step(0.8, abs(d.y)) * (0.4 + fbm(vec3(d.x * 3.0, abs(d.y) * 2.0 - star_t, 1.0)));
		col += glare(q, halo, glow);
		if (d.y > 0.0) col = mix(col, bands(dust), inring * 0.93);
		vec4 s = ball(q, hot, cool, cells, rough, 0.8, 0.55, 0.0, 0.04);
		col = mix(col, bands(s.rgb), s.a);
		if (d.y <= 0.0) col = mix(col, bands(dust * 0.75), inring * 0.95);
	} else if (star_kind == 10) {  // close double: a swollen star feeding its small hot partner
		vec2 a = q - vec2(-0.75, -0.25);
		vec2 b = (q - vec2(1.25, 0.42)) / 0.42;
		col += glare(a, vec3(1.0, 0.45, 0.15), 0.7) + glare(b, vec3(0.45, 0.6, 1.0), 1.0);
		vec2 pull = normalize(vec2(2.0, 0.67));
		float along = dot(a, pull);
		a -= pull * max(along, 0.0) * 0.2;       // drawn out into a teardrop
		vec4 s = ball(a, hot, cool, cells, rough, 0.3, 0.6, 0.0, 0.03);
		col = mix(col, bands(s.rgb), s.a);
		// The stream, and the ring it winds into.
		vec2 from = vec2(0.35, 0.12);
		vec2 to = vec2(1.2, 0.0);
		float k = clamp((q.x - from.x) / (to.x - from.x), 0.0, 1.0);
		float path = mix(from.y, to.y, k) + sin(k * 3.14) * 0.12;
		float w = mix(0.13, 0.04, k);
		float stream = exp(-pow((q.y - path) / w, 2.0)) * step(from.x, q.x) * step(q.x, to.x);
		col = mix(col, vec3(1.0, 0.7, 0.35) * (0.6 + fbm(vec3(q.x * 9.0 - star_t * 3.0, q.y * 20.0, 1.0))), clamp(stream, 0.0, 1.0));
		vec2 e = spin(q - vec2(1.25, 0.42), 0.2);
		float er = length(vec2(e.x, e.y / 0.3));
		float disc_on = smoothstep(0.45, 0.6, er) * smoothstep(1.05, 0.8, er);
		vec3 dc = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.5, 0.2), smoothstep(0.5, 1.0, er)) * (0.5 + vn(vec3(er * 14.0, atan(e.y / 0.3, e.x) * 2.0, 1.0)));
		if (e.y > 0.0) col = mix(col, bands(dc), disc_on);
		vec4 s2 = ball(b, vec3(0.92, 0.96, 1.0), vec3(0.45, 0.6, 1.0), 40.0, 0.2, 0.0, 0.4, 0.0, 0.04);
		col = mix(col, bands(s2.rgb), s2.a);
		if (e.y <= 0.0) col = mix(col, bands(dc), disc_on);
	} else if (star_kind == 11) {  // wide double: two suns, far apart
		vec2 a = q - vec2(-0.35, -0.2);
		vec2 b = (q - vec2(1.35, 1.35)) / 0.28;
		col += glare(a, halo, glow) + glare(b, vec3(1.0, 0.4, 0.2), 0.8);
		vec4 s = ball(a, hot, cool, cells, rough, spots, 0.55, 0.0, 0.015);
		col = mix(col, bands(s.rgb), s.a);
		vec4 s2 = ball(b, vec3(1.0, 0.56, 0.3), vec3(0.6, 0.13, 0.05), 14.0, 0.8, 0.5, 0.55, 0.0, 0.03);
		col = mix(col, bands(s2.rgb), s2.a);
	}
	return col;
}
"""

## name, kind, size, hot, cool, halo, cells, rough, spots, glow, loops
const STARS := [
	["o_blue", 0, 0.17, "#cfdcff", "#6f8cf0", "#6e8cff", 60.0, 0.22, 0.0, 1.35, 0.0],
	["b_bluewhite", 0, 0.155, "#e6eeff", "#93acf2", "#8fabff", 55.0, 0.22, 0.0, 1.1, 0.0],
	["a_white", 0, 0.14, "#ffffff", "#c3d0f2", "#c4d2ff", 50.0, 0.2, 0.0, 0.95, 0.0],
	["f_yellowwhite", 0, 0.13, "#fffdf2", "#e8d6a8", "#fff2cc", 42.0, 0.42, 0.15, 0.8, 0.4],
	["g_yellow", 0, 0.125, "#fff0b8", "#eeaa3c", "#ffd066", 32.0, 0.62, 0.45, 0.7, 0.8],
	["k_orange", 0, 0.115, "#ffc878", "#d8661c", "#ff9a3c", 26.0, 0.68, 0.65, 0.6, 0.7],
	["m_reddwarf", 0, 0.1, "#ff9a58", "#a82a12", "#ff4a22", 18.0, 0.8, 0.9, 0.65, 1.0],
	["red_giant", 1, 0.2, "#ffa550", "#a82a0c", "#ff5a20", 9.0, 0.85, 0.0, 0.8, 0.0],
	["red_supergiant", 2, 0.215, "#ffb060", "#7a1606", "#e8481a", 3.6, 1.15, 0.0, 0.8, 0.0],
	["blue_supergiant", 3, 0.205, "#e4eeff", "#5f86ee", "#5f86ff", 7.0, 0.45, 0.0, 1.0, 0.0],
	["white_dwarf", 4, 0.014, "#dce8ff", "#9fb8ff", "#a8c4ff", 1.0, 0.0, 0.0, 1.0, 0.0],
	["pulsar", 5, 0.0075, "#ffffff", "#9fc8ff", "#5a9cff", 1.0, 0.0, 0.0, 1.0, 0.0],
	["brown_dwarf", 6, 0.12, "#a63a5c", "#3a1030", "#a02858", 1.0, 0.0, 0.0, 0.0, 0.0],
	["wolf_rayet", 7, 0.045, "#eaf2ff", "#7f9cff", "#7fa0ff", 6.0, 0.4, 0.0, 1.0, 0.0],
	["carbon_star", 8, 0.17, "#ff4a2a", "#4a0408", "#c01010", 10.0, 0.9, 0.0, 0.7, 0.0],
	["young_star", 9, 0.07, "#ffd088", "#d85a18", "#ff9840", 16.0, 0.75, 0.8, 0.8, 0.0],
	["double_close", 10, 0.11, "#ffb45c", "#b8400e", "#ff8030", 12.0, 0.75, 0.0, 1.0, 0.0],
	["double_wide", 11, 0.105, "#fff0b8", "#eeaa3c", "#ffd066", 32.0, 0.62, 0.45, 0.7, 0.0],
]

var out := ""
var main: Node


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _patched() -> String:
	var code: String = Sky3D.CODE
	code = code.replace("#include \"res://scripts/worlds.gdshaderinc\"",
		"#include \"res://scripts/worlds.gdshaderinc\"\n" + CODE)
	var from := code.find("\t\tfloat sun = dot(ray, sun_dir);")
	var to := code.find("\t\tfor (int i = 0; i < dot_count")
	assert(from > 0 and to > from)
	return code.substr(0, from) + "\t\tcolor = star_view(ray, color);\n" + code.substr(to)


func _run() -> void:
	var only := OS.get_cmdline_user_args().slice(1)
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://star_save.cfg"
	DirAccess.remove_absolute(main.save_path)
	root.add_child(main)
	for i in 10:
		await process_frame
	main.docked = false
	main.docking.phase = Docking.Phase.FREE
	main.hangar.close()
	main.controls.active = true
	# Out in the open, well away from the station and every world.
	main.flight.position = Vector3(2.0e7, 4.0e6, 2.0e7)
	main.flight.velocity = Vector3.ZERO
	var pole := Vector3(-0.45, 0.85, 0.27).normalized()
	var way := Vector3(0.55, 0.22, 0.8)
	main.flight.basis = Basis.looking_at((way - pole * way.dot(pole)).normalized(), pole)
	main.space.advance(main.flight, 0.016)
	for i in 3:
		await physics_frame
	main.set_physics_process(false)
	for rock: Node3D in main.space.rocks:
		rock.visible = false
	main.controls.damage.clear()
	for node: Node in main.find_children("*", "", true, false):
		if node is Glare:
			node.visible = false
	var shader := Shader.new()
	shader.code = _patched()
	var m: ShaderMaterial = main.space.sky.material
	m.shader = shader
	m.set_shader_parameter("neb_a", Color("#3c58c8") * 0.45)
	m.set_shader_parameter("neb_b", Color("#1a5a76") * 0.45)
	for slot: String in ["planet", "moon"]:
		m.set_shader_parameter(slot + "_far", 1.0e7)
	m.set_shader_parameter("dot_count", 0)
	var fwd: Vector3 = main.flight.forward()
	var up: Vector3 = main.flight.basis.y
	# A little above the nose, so the crosshair does not sit on its middle.
	m.set_shader_parameter("star_dir", (fwd + up * 0.19).normalized())
	for s: Array in STARS:
		if not only.is_empty() and not s[0] in only:
			continue
		var keys := ["star_kind", "star_size", "hot", "cool", "halo", "cells", "rough", "spots", "glow", "loops"]
		for i in keys.size():
			var v: Variant = s[i + 1]
			m.set_shader_parameter(keys[i], Color(v) if v is String else v)
		m.set_shader_parameter("star_t", 0.0)
		main.controls.flash = 0.0
		main.controls.queue_redraw()
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print("saved ", s[0])
	quit()
