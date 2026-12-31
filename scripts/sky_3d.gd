## Everything too far away to build: stars, the sun, the planet and its moon. It is
## painted behind the world by a sky shader, so it is right from any distance.
class_name Sky3D
extends RefCounted

const CODE := """
shader_type sky;

uniform sampler2D stars : filter_nearest, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir;
uniform float sun_far = 50.0;     // distance over radius
uniform vec3 planet_dir;
uniform float planet_far = 3.0;   // distance over radius
uniform vec3 moon_dir;
uniform float moon_far = 20.0;
uniform bool moon_in_front;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.92, 0.75);
uniform int planet_kind = 3;
uniform int moon_kind = 12;
uniform float planet_hue = 0.0;   // turns a world's colours a little, so two differ
uniform float moon_hue = 0.0;
uniform mat3 planet_turn = mat3(1.0);  // into each world's own ground, which spins
uniform mat3 moon_turn = mat3(1.0);
uniform sampler2D planet_map : filter_linear, repeat_enable;  // Sol's own worlds
uniform sampler2D moon_map : filter_linear, repeat_enable;
uniform float ringed = 0.0;       // the planet's rings
uniform vec3 ring_axis = vec3(0.0, 1.0, 0.0);
uniform vec3 ring_tint : source_color = vec3(0.85, 0.76, 0.6);
uniform vec3 dots[40];     // worlds too far off to show a face
uniform int dot_count = 0;

#include "res://scripts/worlds.gdshaderinc"

const float PIXEL = 0.0035;   // how wide a square of a world looks, in radians
const int LUMP = 16;

vec3 turned(vec3 c, float by) {
	vec3 k = vec3(0.57735);
	float a = by * TAU;
	return max(c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)), 0.0);
}

// Square facets on the ground, the same size on the glass from near or far. The size
// steps in doubles, so the squares hold still as you close in.
vec3 squared(vec3 local, float hit) {
	float side = exp2(floor(log2(max(hit * PIXEL, 0.00001))));
	return normalize((floor(local / side) + 0.5) * side);
}

// The sphere is one unit across at `far` units away. Returns the colour over what is
// behind. `turn` takes the world's directions into its own ground.
vec3 body(vec3 ray, vec3 behind, vec3 dir, float far, int kind, mat3 turn, float hue, sampler2D map, float rings) {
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
		Look o = ground(kind, squared(turn * n, hit), light, map);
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
	} else if (b > 0.0 && miss < 1.11) {
		vec3 n = normalize(ray * b - c);
		float light = dot(n, sun_dir);
		Look o = ground(kind, turn * n, light, map);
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

void sky() {
	// Nothing is lit by the sky, so do not paint it a second time for reflections.
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(0.0);
	} else {
		vec3 ray = normalize(EYEDIR);
		vec2 uv = vec2(atan(ray.x, ray.z) / TAU + 0.5, acos(clamp(ray.y, -1.0, 1.0)) / PI);
		vec3 color = vec3(0.027, 0.035, 0.086) + textureLod(stars, uv, 0.0).rgb;
		float sun = dot(ray, sun_dir);
		float wide = asin(min(1.0 / sun_far, 0.99));
		float edge = cos(wide);
		float disc = smoothstep(cos(wide * 1.06), edge, sun);
		// Close up it is a deep, mottled ball with a darker rim, not a flat white wall.
		float near = 1.0 - smoothstep(3.0, 14.0, sun_far);
		float rim = clamp((sun - edge) / (1.0 - edge), 0.0, 1.0);
		float grains = paint(grain, ray, 5.0) * 0.6 + paint(grain, ray, 19.0) * 0.4;
		vec3 ball = mix(sun_tint * vec3(0.85, 0.42, 0.12), sun_tint * vec3(1.05, 0.85, 0.45), smoothstep(0.38, 0.68, grains)) * (0.6 + 0.4 * sqrt(rim));
		color = mix(color, mix(sun_tint, ball, near), disc);
		color += sun_tint * pow(max(sun / max(edge, 0.01) * step(sun, edge), 0.0), 600.0 / (1.0 + 60.0 / sun_far)) * mix(0.5, 0.22, 1.0 - smoothstep(3.0, 14.0, sun_far));
		for (int i = 0; i < dot_count; i++) {
			color += vec3(0.85, 0.8, 0.95) * smoothstep(0.999990, 0.999996, dot(ray, dots[i]));
		}
		if (!moon_in_front) {
			color = body(ray, color, moon_dir, moon_far, moon_kind, moon_turn, moon_hue, moon_map, 0.0);
		}
		color = body(ray, color, planet_dir, planet_far, planet_kind, planet_turn, planet_hue, planet_map, ringed);
		if (moon_in_front) {
			color = body(ray, color, moon_dir, moon_far, moon_kind, moon_turn, moon_hue, moon_map, 0.0);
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
	material.set_shader_parameter("stars", _stars())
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


## Another system: the colour of its sun.
func dress(look: Dictionary) -> void:
	material.set_shader_parameter("sun_tint", look.sun)


## Call each frame with where the camera is. The two worlds that look biggest get a face,
## a planet and a moon; the rest are points of light.
func look_from(at: Vector3, system: StarSystem) -> void:
	var best := {"planet": "", "moon": ""}
	var size := {"planet": 0.0, "moon": 0.0}
	for body: String in system.bodies():
		if body == "sun":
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
		if world.has("map"):
			material.set_shader_parameter(slot + "_map", load("res://art/worlds/%s.png" % world.map))
		if slot == "planet":
			material.set_shader_parameter("ringed", 1.0 if world.has("ring") else 0.0)
			if world.has("ring"):
				material.set_shader_parameter("ring_axis", (turn * Vector3.UP).normalized())
				material.set_shader_parameter("ring_tint", world.ring)
	var sun := system.local("sun") - at
	material.set_shader_parameter("sun_dir", sun.normalized())
	material.set_shader_parameter("sun_far", sun.length() / system.radius("sun"))
	material.set_shader_parameter("moon_in_front", far["moon"] < far["planet"])
	var points := PackedVector3Array()
	for body: String in system.bodies():
		if body != "sun" and points.size() < 40 and (body != best.planet and body != best.moon or size["moon" if system.places[body].kind == "moon" else "planet"] < 0.0005):
			points.append((system.local(body) - at).normalized())
	material.set_shader_parameter("dot_count", points.size())
	points.resize(40)
	material.set_shader_parameter("dots", points)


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


## A third of the stars crowd into a band, like the Milky Way.
static func _stars() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var image := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	var tints := [Color("#e8ecff"), Color("#9fb4ff"), Color("#ffd9a0"), Color("#8890b0")]
	for i in 2600:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if i % 3 == 0:
			d = Vector3(d.x, d.y * 0.12 + d.x * 0.3, d.z).normalized()
		var x := int((atan2(d.x, d.z) / TAU + 0.5) * 2047.0)
		var y := int(acos(clampf(d.y, -1.0, 1.0)) / PI * 1023.0)
		var size := 2 if i % 9 == 0 else 1
		image.fill_rect(Rect2i(x, y, size, size), tints[i % tints.size()])
	return ImageTexture.create_from_image(image)
