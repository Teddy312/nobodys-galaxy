## Everything too far away to build: stars, the sun, the planet and its moon. It is
## painted behind the world by a sky shader, so it is right from any distance.
class_name Sky3D
extends RefCounted

const CODE := """
shader_type sky;

uniform sampler2D stars : filter_nearest, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir;
uniform vec3 planet_dir;
uniform float planet_far = 3.0;   // distance over radius
uniform vec3 moon_dir;
uniform float moon_far = 20.0;
uniform bool moon_in_front;
uniform int planet_kind = 3;
uniform int moon_kind = 12;
uniform float planet_hue = 0.0;   // turns a world's colours a little, so two differ
uniform float moon_hue = 0.0;
uniform mat3 planet_turn = mat3(1.0);  // into each world's own ground, which spins
uniform mat3 moon_turn = mat3(1.0);
uniform mat3 planet_rot = mat3(1.0);  // what sets one world of a kind apart
uniform mat3 moon_rot = mat3(1.0);
uniform vec4 planet_style;
uniform vec4 moon_style;
uniform sampler2D planet_map : filter_linear, repeat_enable;  // Sol's own worlds
uniform sampler2D moon_map : filter_linear, repeat_enable;
uniform float ringed = 0.0;       // the planet's rings
uniform vec3 ring_axis = vec3(0.0, 1.0, 0.0);
uniform vec3 ring_tint : source_color = vec3(0.85, 0.76, 0.6);
uniform sampler2D milky : filter_nearest, repeat_enable;
uniform vec4 neb_at[6];    // the way to each nebula in sight, and distance over radius
uniform vec4 neb_one[6];   // its first colour, and how strong
uniform vec4 neb_two[6];   // its second colour, and its shape
uniform int neb_count = 0;
uniform float hole_on = 0.0;      // a black hole stands where the sun would
uniform vec3 hole_dir = vec3(0.0, 0.0, -1.0);
uniform float hole_far = 60.0;    // distance in horizon radii
uniform float hole_disc = 0.0;    // whether it is feeding
uniform vec3 disc_axis = vec3(0.0, 1.0, 0.0);
uniform vec3 battle_dir = vec3(0.0, 0.0, 1.0);  // a fight too far off to see
uniform float battle = 0.0;
uniform vec3 dots[40];     // worlds too far off to show a face
uniform int dot_count = 0;
uniform vec4 planet_lights[3];   // towns: the way to each in the world's ground, and how big
uniform vec4 moon_lights[3];
uniform mat3 sky_turn = mat3(1.0);     // from the view's directions into the system's
uniform float air_thick = 0.0;         // under a world's sky
uniform vec3 air_up = vec3(0.0, 1.0, 0.0);
uniform float air_dip = 0.0;           // how far the horizon lies below level
uniform vec3 air_low : source_color;
uniform vec3 air_high : source_color;

#include "res://scripts/worlds.gdshaderinc"
#include "res://scripts/stars.gdshaderinc"

const float PIXEL = 0.0035;   // how wide a square of a world looks, in radians
const int LUMP = 16;

// Square facets on the ground, the same size on the glass from near or far. The size
// steps in doubles, so the squares hold still as you close in.
vec3 squared(vec3 local, float hit) {
	float side = exp2(floor(log2(max(hit * PIXEL, 0.00001))));
	return normalize((floor(local / side) + 0.5) * side);
}

// The sphere is one unit across at `far` units away. Returns the colour over what is
// behind. `turn` takes the world's directions into its own ground.
vec3 body(vec3 ray, vec3 behind, vec3 dir, float far, int kind, mat3 turn, float hue, sampler2D map, float rings, vec4 lights[3], mat3 rot, vec4 style) {
	vec3 c = dir * far;
	float b = dot(ray, c);
	if (far > 2000.0) {
		return behind;
	}
	float miss = length(c - ray * b);
	float hit = 1.0e9;
	vec3 color = behind;
	if (kind == LUMP) {
		// Too small to pull itself round: a long knobbly rock with flat sides.
		vec3 stretch = vec3(1.25, 0.85, 1.0);
		vec3 o = -(turn * c) / stretch;
		vec3 d = (turn * ray) / stretch;
		float near = -dot(o, d) / dot(d, d);
		vec3 closest = o + d * near;
		float size = 0.86 + 0.34 * paint(soil, normalize(closest), 0.35);
		float in2 = size * size - dot(closest, closest);
		if (near > 0.0 && in2 > 0.0) {
			vec3 p = o + d * (near - sqrt(in2 / dot(d, d)));
			vec3 facet = normalize(floor(normalize(p) * 3.0) + 0.5);
			vec3 local = squared(normalize(p), far);
			float light = dot(normalize(transpose(turn) * (facet / stretch)), sun_dir);
			vec3 stone = vec3(0.45, 0.38, 0.33) * (0.7 + 0.6 * paint(soil, local, 3.0));
			color = pocked(stone, local, 0.5, 0.5) * (0.08 + 0.92 * smoothstep(-0.12, 0.6, light));
			color = floor(color * 9.0 + 0.5) / 9.0;
		}
		return color;
	}
	if (miss < 1.0 && b > 0.0) {
		hit = b - sqrt(1.0 - miss * miss);
		vec3 n = normalize(ray * hit - c);
		float light = dot(n, sun_dir);
		Look o = ground(kind, squared(turn * n, hit), light, map, rot, style);
		float day = smoothstep(-0.12, 0.45, light);
		vec3 face = turned(o.color, hue) * (0.08 + 0.92 * day) + o.glow * (1.0 - 0.45 * day);
		if (rings > 0.0) {
			float t = dot(c - ray * hit, ring_axis) / dot(sun_dir, ring_axis);
			if (t > 0.0) {
				face *= 1.0 - 0.7 * ring_density(length(ray * hit + sun_dir * t - c));
			}
		}
		face = mix(face, o.air * (0.12 + day), clamp(pow(miss, 6.0) * o.thick * 0.55, 0.0, 0.85));
		color = floor(face * 9.0 + 0.5) / 9.0;
		// A city's lights are a dot, and a camp's a smaller one: only where they are.
		vec3 spot = normalize(turn * n);
		for (int i = 0; i < 3; i++) {
			if (lights[i].w > 0.0 && distance(spot, lights[i].xyz) < max(hit * PIXEL * lights[i].w, 0.0004)) {
				color = mix(color, vec3(1.0, 0.8, 0.42), 1.0 - 0.35 * day);
			}
		}
	} else if ((b > 0.0 ? miss : far) < 1.11) {
		// Low over a world the glow goes on round behind the horizon, without an edge.
		if (b <= 0.0) { miss = far; }
		vec3 n = normalize(ray * max(b, 0.0) - c);
		float light = dot(n, sun_dir);
		Look o = ground(kind, turn * n, light, map, rot, style);
		float air = clamp(1.0 - (miss - 1.0) / (0.035 + 0.035 * o.thick), 0.0, 1.0);
		color += o.air * air * air * 0.55 * min(o.thick, 1.2) * (0.1 + smoothstep(-0.2, 0.5, light));
	}
	if (rings > 0.0) {
		float t = dot(c, ring_axis) / dot(ray, ring_axis);
		if (t > 0.0 && t < hit) {
			vec3 p = ray * t - c;
			float r = length(p);
			float along = dot(p, sun_dir);
			float shade = (along < 0.0 && length(p - sun_dir * along) < 1.0) ? 0.18 : 1.0;
			vec3 tone = mix(ring_tint * 0.6, ring_tint * 1.12, texture(soil, vec2(r * 3.7, 0.5)).r);
			// Made of countless pieces: square grains in the ring's own plane, the
			// same size on the glass from near or far, and none right by the ship.
			vec3 side_a = normalize(cross(ring_axis, vec3(0.31, 0.2, 0.93)));
			vec2 flat_at = vec2(dot(p, side_a), dot(p, cross(ring_axis, side_a)));
			float cell = exp2(ceil(log2(max(t * PIXEL * 1.4 / max(sqrt(abs(dot(ray, ring_axis))), 0.3), 0.000001))));
			vec2 id = floor(flat_at / cell);
			float chance = fract(sin(dot(mod(id, 997.0), vec2(12.9898, 78.233))) * 43758.5453);
			float thick = ring_density(r);
			float grain_here = step(chance, thick * 0.85 + 0.05) * step(0.001, thick);
			float tint = fract(chance * 17.0);
			float amount = mix(thick * 0.45, 0.97, grain_here) * step(0.001, thick);
			// From far off it is one smooth band again; the pieces come out as you close in.
			float smooth_far = smoothstep(0.7, 2.2, t);
			vec3 piece = mix(tone * shade * (0.55 + 0.75 * tint), tone * shade, smooth_far);
			float cover = mix(amount * smoothstep(0.00002, 0.00012, t), thick * 0.93, smooth_far);
			color = mix(color, piece, cover);
		}
	}
	return color;
}

vec2 globe(vec3 r) {
	return vec2(atan(r.x, r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
}

float chance(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// Flashes and tracer fire from a battle a long way off.
vec3 far_battle(vec3 ray) {
	vec3 side = normalize(cross(battle_dir, vec3(0.0, 1.0, 0.05)));
	vec3 up = cross(side, battle_dir);
	vec2 at = vec2(dot(ray, side), dot(ray, up)) / 0.0055;  // in sky pixels
	if (dot(ray, battle_dir) < 0.99 || length(at) > 60.0) {
		return vec3(0.0);
	}
	at = floor(at);
	vec3 out_ = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		float n = float(i);
		float beat = TIME * (0.7 + chance(n) * 1.6) + chance(n + 3.0) * 7.0;
		float turn = floor(beat);
		vec2 spot = floor((vec2(chance(n * 7.0 + turn), chance(n * 13.0 + turn)) - 0.5) * vec2(46.0, 16.0));
		float life = 1.0 - 0.8 * fract(beat);
		float d = length(at - spot);
		vec3 tone = i % 3 == 0 ? vec3(0.5, 0.8, 1.0) : vec3(1.0, 0.6, 0.25);
		out_ += tone * life * life * (step(d, 1.0) * 1.8 + 0.7 * step(d, 2.2) + 0.2 * step(d, 4.5));
		// Ships firing: a short bright line.
		if (i < 4) {
			vec2 from = floor(vec2(chance(n + 20.0) - 0.5, chance(n + 30.0) - 0.5) * vec2(40.0, 14.0));
			vec2 rel = at - from;
			float along = rel.x * (i % 2 == 0 ? 1.0 : -1.0);
			float slope = (chance(n + 40.0) - 0.5) * 0.5;
			float head = fract(TIME * (0.9 + chance(n)) + n * 0.3) * 22.0;
			if (abs(rel.y - floor(rel.x * slope)) < 0.5 && along < head && along > head - 4.0) {
				out_ += tone * 0.8;
			}
		}
	}
	return out_ * battle;
}

// Soft lumps in space: the same noise read three ways, so it has no seam anywhere.
float lumps(vec3 p) {
	float v = texture(grain, p.xy).r + texture(grain, p.yz + 0.31).r + texture(grain, p.zx + 0.67).r;
	return clamp((v / 3.0 - 0.5) * 2.2 + 0.5, 0.0, 1.0);
}

// A real nebula: a small patch from far off, all round you from inside.
vec3 nebula(vec3 ray, vec4 at, vec4 one, vec4 two, float seed) {
	float far = at.w;
	float wide = far > 1.0 ? asin(1.0 / far) : mix(3.0, 1.5708, far);
	float ang = acos(clamp(dot(ray, at.xyz), -1.0, 1.0));
	if (ang > wide * 1.5) {
		return vec3(0.0);
	}
	float x = ang / wide;
	vec3 q = (ray - at.xyz) / max(sin(min(wide, 1.5708)), 0.004) + seed;
	float a = lumps(q * 0.22);
	float b = lumps(q * 0.6 + 0.43);
	float edge = x + (a - 0.5) * 1.1;
	float thick = (1.0 - smoothstep(0.15, 1.05, edge)) * (0.25 + 1.1 * b);
	if (two.a > 1.5) {
		// The remains of a star that blew up: threads of gas.
		float thread = 1.0 - smoothstep(0.0, 0.16, abs(b - 0.5));
		thick = (1.0 - smoothstep(0.6, 1.05, edge)) * (0.15 + 0.95 * thread);
	} else if (two.a > 0.5) {
		float band = (x - 0.62 + (a - 0.5) * 0.25) * 3.6;
		thick = exp(-band * band) * (0.6 + 0.8 * b) + 0.3 * (1.0 - smoothstep(0.4, 0.7, x));
	}
	// Close in and inside it is banks of cloud on every side, not one round patch.
	float within = 1.0 - smoothstep(0.6, 2.0, far);
	thick = mix(thick, smoothstep(0.3, 0.85, a) * (0.2 + 1.0 * b), within);
	// Dark lanes of dust across the brightest of it.
	thick *= 1.0 - 0.55 * smoothstep(0.55, 0.8, lumps(q * 0.45 + 0.19));
	vec3 tone = mix(two.rgb, one.rgb, smoothstep(0.3, 0.65, lumps(q * 0.3 + 0.77)));
	return tone * floor(thick * one.a * 24.0 + 0.5) / 24.0;
}

// The disc where a sight line crosses it: colour, and how much it hides what is behind.
vec4 disc_at(vec3 p, vec3 going) {
	float r = length(p);
	if (r < 2.6 || r > 13.0) {
		return vec4(0.0);
	}
	vec3 a = normalize(cross(disc_axis, vec3(0.31, 0.2, 0.93)));
	vec3 b = cross(disc_axis, a);
	float turn = atan(dot(p, b), dot(p, a)) / TAU - TIME * 0.35 / pow(r, 1.5);
	float streak = texture(soil, vec2(turn * 3.0, r * 0.23)).r * 0.6 + texture(soil, vec2(turn * 7.0, r * 0.71)).r * 0.4;
	streak = smoothstep(0.3, 0.72, streak);
	float heat = clamp(1.0 - (r - 2.6) / 9.5, 0.0, 1.0);
	vec3 tone = mix(vec3(0.45, 0.07, 0.02), vec3(1.0, 0.45, 0.06), smoothstep(0.0, 0.55, heat));
	tone = mix(tone, vec3(1.0, 0.93, 0.72), smoothstep(0.6, 1.0, heat));
	// The side coming toward you is the brighter one.
	float beta = sqrt(0.5 / (r - 1.0));
	float boost = pow(1.0 / (1.0 - beta * dot(normalize(cross(disc_axis, p)), -normalize(going))), 2.0);
	float cover = clamp(smoothstep(2.6, 3.1, r) * (1.0 - smoothstep(9.0, 13.0, r)) * (0.35 + 0.85 * streak), 0.0, 1.0);
	return vec4(tone * (0.45 + 0.95 * streak) * (0.35 + 0.9 * heat) * boost, cover);
}

// Follows one sight line past the hole, and returns where it ends up looking.
vec3 past_hole(vec3 ray, out vec3 light, out float through) {
	light = vec3(0.0);
	through = 1.0;
	float angle = acos(clamp(dot(ray, hole_dir), -1.0, 1.0));
	if (hole_far * sin(min(angle, 1.5)) > 16.0 || angle > 1.5) {
		// Far from the hole the bend is small and has a plain formula.
		float bend = 1.0 / max(hole_far * tan(angle * 0.5), 0.001);
		vec3 side = normalize(ray - hole_dir * dot(ray, hole_dir));
		return hole_dir * cos(angle - bend) + side * sin(angle - bend);
	}
	// Start no further out than the bending matters: the steps are better spent near.
	vec3 p = -hole_dir * hole_far;
	if (hole_far > 30.0) {
		float b = dot(p, ray);
		float c = dot(p, p) - 900.0;
		if (b * b > c && b < 0.0) {
			p += ray * (-b - sqrt(b * b - c));
		}
	}
	vec3 v = ray;
	vec3 h = cross(p, v);
	float h2 = dot(h, h);
	for (int i = 0; i < 110; i++) {
		float r2 = dot(p, p);
		float r = sqrt(r2);
		if (r < 1.02) {
			through = 0.0;
			break;
		}
		float dt = clamp(0.13 * (r - 0.8), 0.04, 5.0);
		if (r < 16.0) {
			dt = min(dt, 0.9);
		}
		vec3 before = p;
		v += -1.5 * h2 * p / (r2 * r2 * r) * dt;
		p += v * dt;
		float s0 = dot(before, disc_axis);
		float s1 = dot(p, disc_axis);
		if (hole_disc > 0.5 && s0 * s1 < 0.0) {
			vec4 d = disc_at(mix(before, p, s0 / (s0 - s1)), v);
			light += d.rgb * d.a * through;
			through *= 1.0 - d.a;
		}
		if (dot(p, v) > 0.0 && r > min(hole_far, 30.0)) {
			break;
		}
		if (i == 109) {
			through = 0.0;   // still circling: it never gets out
		}
	}
	return normalize(v);
}

void sky() {
	// Nothing is lit by the sky, so do not paint it a second time for reflections.
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(0.0);
	} else {
		vec3 ray = normalize(sky_turn * EYEDIR);
		vec3 light = vec3(0.0);
		float through = 1.0;
		if (hole_on > 0.5) {
			// Square pixels, like the planets, then the light bends.
			if (dot(ray, hole_dir) > 0.3) {
				vec3 sx = normalize(cross(hole_dir, vec3(0.0, 1.0, 0.001)));
				vec3 sy = cross(sx, hole_dir);
				vec2 at = vec2(dot(ray, sx), dot(ray, sy)) / dot(ray, hole_dir);
				at = (floor(at / 0.0042) + 0.5) * 0.0042;
				ray = normalize(hole_dir + sx * at.x + sy * at.y);
			}
			ray = past_hole(ray, light, through);
		}
		vec2 uv = globe(ray);
		vec3 color = textureLod(milky, uv, 0.0).rgb;
		for (int i = 0; i < neb_count; i++) {
			color += nebula(ray, neb_at[i], neb_one[i], neb_two[i], float(i) * 1.37);
		}
		color += textureLod(stars, uv, 0.0).rgb;
		if (hole_on < 0.5) {
			if (mate_size > 0.0) {
				color = mate_view(ray, color);
			}
			color = star_view(ray, color);
		}
		for (int i = 0; i < dot_count; i++) {
			color += vec3(0.85, 0.8, 0.95) * smoothstep(0.999990, 0.999996, dot(ray, dots[i]));
		}
		if (!moon_in_front) {
			color = body(ray, color, moon_dir, moon_far, moon_kind, moon_turn, moon_hue, moon_map, 0.0, moon_lights, moon_rot, moon_style);
		}
		color = body(ray, color, planet_dir, planet_far, planet_kind, planet_turn, planet_hue, planet_map, ringed, planet_lights, planet_rot, planet_style);
		if (moon_in_front) {
			color = body(ray, color, moon_dir, moon_far, moon_kind, moon_turn, moon_hue, moon_map, 0.0, moon_lights, moon_rot, moon_style);
		}
		if (battle > 0.0) {
			color += far_battle(ray);
		}
		if (air_thick > 0.0) {
			float e = dot(ray, air_up) + air_dip;
			float day = smoothstep(-0.15, 0.35, dot(air_up, sun_dir));
			vec3 air = mix(air_low, air_high, smoothstep(0.0, 0.45, e)) * (0.05 + 0.95 * day);
			float cover = air_thick * mix(0.6, 1.0, day) * (1.0 - 0.2 * smoothstep(0.1, 0.8, e));
			// The sun burns through.
			cover *= 1.0 - 0.8 * smoothstep(cos(star_size * 1.6 + 0.012), cos(star_size + 0.004), dot(ray, sun_dir));
			color = mix(color, floor(air * 40.0 + 0.5) / 40.0, clamp(cover, 0.0, 1.0));
		}
		if (hole_on > 0.5) {
			// Bright rings come out banded, as the rest of the game's art does.
			light = light / (1.0 + light * 0.35) * 1.3;
			color = color * through + floor(min(light, vec3(1.0)) * 10.0 + 0.5) / 10.0;
		}
		COLOR = color;
	}
}
"""

var material := ShaderMaterial.new()
var _soil: Image               ## the same noise the shader paints rings with


func build(sun_dir: Vector3) -> Sky:
	var shader := Shader.new()
	shader.code = CODE
	material.shader = shader
	material.set_shader_parameter("sun_dir", sun_dir)
	material.set_shader_parameter("pulse_lean", LEAN)
	material.set_shader_parameter("stars", _stars())
	material.set_shader_parameter("dice", _dice())
	material.set_shader_parameter("milky", load("res://art/sky/milkyway.png"))
	material.set_shader_parameter("grain", _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.022))
	# The worlds' ground is smoother than the sun's face: fewer layers, so coasts and
	# patches do not break into speckle.
	var soil := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.022, 3)
	_soil = soil.get_image()
	material.set_shader_parameter("soil", soil)
	material.set_shader_parameter("pits", _noise(FastNoiseLite.TYPE_CELLULAR, 0.05, 1))
	material.set_shader_parameter("cracks", _cracks())
	material.set_shader_parameter("craters", load("res://art/worlds/craters.png"))
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	return sky


## How full a ring is `out` radii from its planet: ring_density() in the shader again,
## so the rocks thin out where the paint does.
func ring_density(out: float) -> float:
	if out < 1.3 or out > 2.3:
		return 0.0
	var thick := 0.25 + 0.95 * smoothstep(0.3, 0.7, _ground(out * 1.9, 0.31))
	thick *= 0.65 + 0.7 * _ground(out * 9.0, 0.77)
	thick *= smoothstep(1.3, 1.45, out) * (1.0 - smoothstep(2.22, 2.3, out))
	thick *= 1.0 - 0.9 * (smoothstep(1.90, 1.92, out) - smoothstep(1.97, 1.99, out))
	return clampf(thick, 0.0, 1.0)


func _ground(x: float, y: float) -> float:
	var w := _soil.get_width()
	var h := _soil.get_height()
	return _soil.get_pixel(int(fposmod(x, 1.0) * w) % w, int(fposmod(y, 1.0) * h) % h).r


## The noise picture the worlds' ground is painted from.
func soil() -> Image:
	return _soil


const SPIN := 4.0              ## seconds for a pulsar to turn once
const LEAN := 1.3              ## how far its beams lie off the spin, in radians

var spun := 0.0               ## how far round it has spun


## Turns the pulsar, if that is what lights this system, and returns how much of a beam
## is coming straight at the ship: 0 to 1.
func spin(delta: float) -> float:
	spun = fposmod(spun + delta * TAU / SPIN, TAU)
	material.set_shader_parameter("pulse_turn", spun)
	return smoothstep(0.86, 0.96, absf(sin(LEAN) * cos(spun)))


## Another system: what kind of star lights it.
func dress(look: Dictionary) -> void:
	var drawn: Array = StarKinds.CLOSE_LOOK if look.get("close", false) else StarKinds.KINDS[look.get("kind", "G")].look
	var names := ["star_kind", "star_hot", "star_cool", "star_halo", "star_cells", "star_rough", "star_spots", "star_glow", "star_loops"]
	for i in names.size():
		var value: Variant = drawn[i]
		material.set_shader_parameter(names[i], Color(value) if value is String else value)


## The sky of a world, seen from on or near it. `thick` 0 takes it away.
func air(thick: float, up := Vector3.UP, dip := 0.0, low := Color.BLACK, high := Color.BLACK) -> void:
	material.set_shader_parameter("air_thick", thick)
	material.set_shader_parameter("air_up", up)
	material.set_shader_parameter("air_dip", dip)
	material.set_shader_parameter("air_low", low)
	material.set_shader_parameter("air_high", high)


## The nebulae in sight from a place in the galaxy, in their real directions.
func nebulae(at: Vector3) -> void:
	var way := PackedVector4Array()
	var one := PackedVector4Array()
	var two := PackedVector4Array()
	var seen := Nebulae.seen(at)
	for n: Dictionary in seen:
		var toward: Vector3 = n.way
		var first: Color = n.one
		var second: Color = n.two
		way.append(Vector4(toward.x, toward.y, toward.z, n.far))
		one.append(Vector4(first.r, first.g, first.b, n.strength))
		two.append(Vector4(second.r, second.g, second.b, n.shape))
	material.set_shader_parameter("neb_count", seen.size())
	way.resize(Nebulae.MOST)
	one.resize(Nebulae.MOST)
	two.resize(Nebulae.MOST)
	material.set_shader_parameter("neb_at", way)
	material.set_shader_parameter("neb_one", one)
	material.set_shader_parameter("neb_two", two)


## The black hole of this system, if it has one: feeding or quiet, and how its disc lies.
func hole(glows: bool, number: int) -> void:
	material.set_shader_parameter("hole_disc", 1.0 if glows else 0.0)
	material.set_shader_parameter("disc_axis",
		Vector3(0.22 * sin(number * 1.7), 1.0, 0.22 * cos(number * 2.3)).normalized())


## Call each frame with where the camera is. The two worlds that look biggest get a face,
## a planet and a moon; the rest are points of light.
func look_from(at: Vector3, system: StarSystem, under := "") -> void:
	var best := {"planet": "", "moon": ""}
	var size := {"planet": 0.0, "moon": 0.0}
	for body: String in system.bodies():
		# The ground underfoot is built of its own, not painted on the sky.
		if system.places[body].kind == "star" or body == under:
			continue
		var slot: String = "moon" if system.places[body].kind == "moon" else "planet"
		var looks := system.radius(body) / system.local(body).distance_to(at)
		if looks > size[slot]:
			size[slot] = looks
			best[slot] = body
	var far := {}
	for slot: String in best:
		var name: String = best[slot]
		var world: Dictionary = system.places.get(name, {})
		var to: Vector3 = system.local(name) - at if name != "" else Vector3(0, -1.0e12, 0)
		far[slot] = to.length()
		var ratio: float = to.length() / system.radius(name) if name != "" else 1.0e6
		var turn := system.turn(name)
		material.set_shader_parameter(slot + "_dir", to / to.length())
		material.set_shader_parameter(slot + "_far", ratio)
		material.set_shader_parameter(slot + "_turn", turn.inverse())
		material.set_shader_parameter(slot + "_kind",
			world.get("look", Worlds.CRATERED if slot == "moon" else Worlds.EARTHLIKE))
		material.set_shader_parameter(slot + "_hue", world.get("hue", 0.0))
		material.set_shader_parameter(slot + "_rot", world.get("rot", Basis.IDENTITY))
		material.set_shader_parameter(slot + "_style", world.get("style", Vector4.ZERO))
		if world.has("map"):
			material.set_shader_parameter(slot + "_map", load("res://art/worlds/%s.png" % world.map))
		var lights := PackedVector4Array()
		for port: String in system.places:
			if system.on_ground(port) and system.places[port].parent == name and lights.size() < 3:
				var way: Vector3 = system.places[port].ground
				lights.append(Vector4(way.x, way.y, way.z, 3.2 if system.places[port].city else 1.5))
		lights.resize(3)
		material.set_shader_parameter(slot + "_lights", lights)
		if slot == "planet":
			material.set_shader_parameter("ringed", 1.0 if world.has("ring") else 0.0)
			if world.has("ring"):
				material.set_shader_parameter("ring_axis", (turn * Vector3.UP).normalized())
				material.set_shader_parameter("ring_tint", world.ring)
	var sun := system.local("sun") - at
	material.set_shader_parameter("hole_on", 1.0 if system.hole else 0.0)
	if system.hole:
		material.set_shader_parameter("hole_dir", sun.normalized())
		material.set_shader_parameter("hole_far", maxf(sun.length() / system.radius("sun"), 2.5))
	material.set_shader_parameter("sun_dir", sun.normalized())
	material.set_shader_parameter("star_size", asin(minf(system.radius("sun") / sun.length(), 0.999)))
	# The second sun of a pair, at whatever distance it is.
	var mate := 0.0
	if system.places.has("sun2"):
		var to := system.local("sun2") - at
		mate = asin(minf(system.radius("sun2") / to.length(), 0.999))
		var drawn: Array = StarKinds.KINDS[system.places.sun2.star_kind].look
		material.set_shader_parameter("mate_dir", to / to.length())
		material.set_shader_parameter("mate_hot", Color(drawn[1]))
		material.set_shader_parameter("mate_cool", Color(drawn[2]))
		material.set_shader_parameter("mate_halo", Color(drawn[3]))
	material.set_shader_parameter("mate_size", maxf(mate, 0.000001) if system.places.has("sun2") else 0.0)
	material.set_shader_parameter("moon_in_front", far["moon"] < far["planet"])
	var points := PackedVector3Array()
	for body: String in system.bodies():
		if system.places[body].kind != "star" and body != under and points.size() < 40 and (body != best.planet and body != best.moon or size["moon" if system.places[body].kind == "moon" else "planet"] < 0.0005):
			points.append((system.local(body) - at).normalized())
	material.set_shader_parameter("dot_count", points.size())
	points.resize(40)
	material.set_shader_parameter("dots", points)


## A picture of dice for the stars' noise: the green of each dot is the red of the dot
## a step away, so one look gives two layers.
static func _dice() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var roll := PackedByteArray()
	roll.resize(256 * 256)
	for i in roll.size():
		roll[i] = rng.randi() % 256
	var image := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			image.set_pixel(x, y, Color8(roll[y * 256 + x], roll[posmod(y - 17, 256) * 256 + posmod(x - 37, 256)], 0))
	return ImageTexture.create_from_image(image)


static func _noise(type: int, frequency: float, layers := 5) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = type
	noise.fractal_octaves = layers
	if layers == 1:
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = frequency
	noise.seed = 21
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Cell edges, for cracks in ice and seams of lava.
static func _cracks() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 0.04
	noise.seed = 5
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Thousands of faint stars, crowding into the Milky Way, some brighter and a few
## great glowing ones, in the colours stars come in.
static func _stars() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var image := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	var tints := [Color("#ffffff"), Color("#dce4ff"), Color("#9fb8ff"), Color("#fff2c8"), Color("#ffcf8a"), Color("#ff9a78")]
	# The same lean as the Milky Way's picture.
	var pole := Vector3(-0.45, 0.85, 0.27).normalized()
	for i in 17000:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if i % 2 == 0:
			d = (d - pole * d.dot(pole) * 0.82).normalized()
		var tint: Color = tints[rng.randi() % tints.size()]
		var big := i < 36
		var middle := i >= 36 and i < 420
		var bright := 1.0 if big or middle else 0.12 + 0.6 * pow(rng.randf(), 3.0)
		_star(image, d, tint * bright, 3 if big else (2 if middle else 1), rng.randf_range(0.5, 1.0) if big else 0.0)
	return ImageTexture.create_from_image(image)


## One star, kept round near the poles where the picture is stretched thin.
static func _star(image: Image, d: Vector3, color: Color, size: int, halo: float) -> void:
	var x := int((atan2(d.x, d.z) / TAU + 0.5) * 2047.0)
	var y := int(acos(clampf(d.y, -1.0, 1.0)) / PI * 1023.0)
	var stretch := 1.0 / maxf(sqrt(1.0 - d.y * d.y), 0.08)
	var reach := 7 if halo > 0.0 else 0
	for dy in range(-reach, size + reach):
		if y + dy < 0 or y + dy > 1023:
			continue
		for dx in range(int(floor(-reach * stretch)), int(ceil((size + reach) * stretch))):
			var u := (dx + 0.5) / stretch - size / 2.0
			var v := dy + 0.5 - size / 2.0
			var far := sqrt(u * u + v * v)
			var light := 1.0 if absf(u) <= size / 2.0 and absf(v) <= size / 2.0 else 0.0
			if halo > 0.0:
				light = maxf(light, halo * 0.55 * pow(clampf(1.0 - far / 7.0, 0.0, 1.0), 2.0))
				# Four short rays.
				if (absf(u) < 0.6 or absf(v) < 0.6) and far < 8.0:
					light = maxf(light, halo * 0.5 * (1.0 - far / 8.0))
			if light > 0.01:
				var px := posmod(x + dx, 2048)
				image.set_pixel(px, y + dy, image.get_pixel(px, y + dy) + color * light)
