## Everything too far away to build: stars, the sun, the planet and its moon. It is
## painted behind the world by a sky shader, so it is right from any distance.
class_name Sky3D
extends RefCounted

const CODE := """
shader_type sky;

uniform sampler2D stars : filter_nearest, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D pits : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir;
uniform float sun_far = 50.0;     // distance over radius
uniform vec3 planet_dir;
uniform float planet_far = 3.0;   // distance over radius
uniform vec3 moon_dir;
uniform float moon_far = 20.0;
uniform bool moon_in_front;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.92, 0.75);
uniform float hue = 0.0;       // turns the planet's colours round
uniform float moon_hue = 0.0;
uniform mat3 planet_turn = mat3(1.0);  // into each world's own ground, which spins
uniform mat3 moon_turn = mat3(1.0);
uniform vec3 dots[40];     // worlds too far off to show a face
uniform int dot_count = 0;

vec3 turned(vec3 c, float by) {
	vec3 k = vec3(0.57735);
	float a = by * TAU;
	return max(c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)), 0.0);
}

float paint(sampler2D tex, vec3 n, float scale) {
	vec3 w = n * n;
	return texture(tex, n.yz * scale).r * w.x + texture(tex, n.zx * scale + 0.37).r * w.y
		+ texture(tex, n.xy * scale + 0.71).r * w.z;
}

// Detail at every size, so the ground holds up from far off and from close over it.
float land(vec3 n) {
	return paint(grain, n, 0.55) * 0.5 + paint(grain, n, 2.3) * 0.25 + paint(grain, n, 9.0) * 0.15
		+ paint(grain, n, 41.0) * 0.1;
}

vec3 planet_ground(vec3 n) {
	float h = land(n);
	float band = paint(grain, vec3(n.x * 0.2, n.y, n.z * 0.2), 1.7);
	vec3 sea = mix(vec3(0.14, 0.11, 0.30), vec3(0.24, 0.17, 0.42), band);
	vec3 earth = mix(vec3(0.46, 0.30, 0.55), vec3(0.72, 0.52, 0.55), smoothstep(0.52, 0.72, h));
	vec3 color = mix(sea, earth, smoothstep(0.47, 0.50, h));
	float cloud = smoothstep(0.56, 0.78, paint(grain, n + vec3(h * 0.3), 1.4) * 0.6 + paint(grain, n, 6.0) * 0.4);
	color = mix(color, vec3(0.86, 0.82, 0.94), cloud * 0.7);
	return color * (0.8 + 0.4 * paint(grain, n, 170.0));
}

vec3 moon_ground(vec3 n) {
	float h = land(n);
	float crater = paint(pits, n, 1.3) * 0.6 + paint(pits, n, 6.0) * 0.4;
	vec3 color = mix(vec3(0.30, 0.27, 0.26), vec3(0.66, 0.60, 0.52), smoothstep(0.38, 0.66, h));
	color *= 0.35 + 1.05 * smoothstep(0.12, 0.42, crater);
	return color * (0.75 + 0.5 * paint(grain, n, 130.0));
}

// The sphere is one unit across at `far` units away. Returns the colour over what is behind.
vec3 body(vec3 ray, vec3 behind, vec3 dir, float far, bool is_moon) {
	vec3 c = dir * far;
	float b = dot(ray, c);
	if (b <= 0.0 || far > 2000.0) {
		return behind;
	}
	float miss = length(c - ray * b);
	if (miss < 1.0) {
		vec3 n = normalize(ray * (b - sqrt(1.0 - miss * miss)) - c);
		vec3 color = is_moon ? turned(moon_ground(moon_turn * n), moon_hue) : turned(planet_ground(planet_turn * n), hue);
		float day = smoothstep(-0.12, 0.45, dot(n, sun_dir));
		color *= 0.16 + 1.0 * day;
		if (!is_moon) {
			color += vec3(0.30, 0.45, 0.95) * pow(miss, 6.0) * 0.55 * (0.1 + day);
		}
		return color;
	}
	if (!is_moon && miss < 1.05) {
		vec3 n = normalize(ray * b - c);
		float air = 1.0 - (miss - 1.0) / 0.05;
		behind += vec3(0.30, 0.45, 0.95) * air * air * 0.6 * (0.1 + smoothstep(-0.2, 0.5, dot(n, sun_dir)));
	}
	return behind;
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
		if (moon_in_front) {
			color = body(ray, color, planet_dir, planet_far, false);
			color = body(ray, color, moon_dir, moon_far, true);
		} else {
			color = body(ray, color, moon_dir, moon_far, true);
			color = body(ray, color, planet_dir, planet_far, false);
		}
		COLOR = color;
	}
}
"""

var material := ShaderMaterial.new()
var _hue := 0.0
var _moon_hue := 0.0


func build(sun_dir: Vector3) -> Sky:
	var shader := Shader.new()
	shader.code = CODE
	material.shader = shader
	material.set_shader_parameter("sun_dir", sun_dir)
	material.set_shader_parameter("stars", _stars())
	material.set_shader_parameter("grain", _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.022))
	material.set_shader_parameter("pits", _noise(FastNoiseLite.TYPE_CELLULAR, 0.05))
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	return sky


## Another system: its sun and the colours of its worlds.
func dress(look: Dictionary) -> void:
	material.set_shader_parameter("sun_tint", look.sun)
	_hue = look.hue
	_moon_hue = look.moon_hue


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
		var to: Vector3 = system.local(best[slot]) - at if best[slot] != "" else Vector3(0, -1.0e12, 0)
		far[slot] = to.length()
		var ratio: float = to.length() / system.radius(best[slot]) if best[slot] != "" else 1.0e6
		material.set_shader_parameter(slot + "_dir", to / to.length())
		material.set_shader_parameter(slot + "_far", ratio)
		material.set_shader_parameter(slot + "_turn", system.turn(best[slot]).inverse())
		# Each world its own colour; the two the game is about keep the system's.
		var tint: float = _hue if slot == "planet" else _moon_hue
		if best[slot] != slot and best[slot] != "":
			tint += (hash(best[slot]) % 100) / 100.0
		material.set_shader_parameter("hue" if slot == "planet" else "moon_hue", fposmod(tint, 1.0))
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


static func _noise(type: int, frequency: float) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = type
	noise.frequency = frequency
	noise.seed = 21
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
