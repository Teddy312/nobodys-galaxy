extends SceneTree
## Pictures of a proposed black hole, seen from the cockpit. It patches the sky shader
## while it runs; the game itself has no black hole.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 540x1200 -s tools/sky_art/black_hole.gd -- out_dir

const UNIFORMS := """
uniform vec3 hole_dir = vec3(0.0, 0.0, -1.0);
uniform float hole_far = 60.0;   // distance in horizon radii
uniform vec3 disc_axis = vec3(0.0, 1.0, 0.0);
uniform float disc_on = 1.0;
uniform float spin_time = 0.0;
"""

const HOLE := """
// The disc where a ray crosses it: colour, and how much of what is behind it hides.
vec4 disc_at(vec3 p, vec3 going) {
	float r = length(p);
	if (r < 2.6 || r > 13.0) {
		return vec4(0.0);
	}
	vec3 a = normalize(cross(disc_axis, vec3(0.31, 0.2, 0.93)));
	vec3 b = cross(disc_axis, a);
	float ang = atan(dot(p, b), dot(p, a)) / TAU;
	float turn = ang - spin_time * 0.9 / pow(r, 1.5);
	float streak = texture(soil, vec2(turn * 3.0, r * 0.23)).r * 0.6 + texture(soil, vec2(turn * 7.0, r * 0.71)).r * 0.4;
	streak = smoothstep(0.3, 0.72, streak);
	float heat = clamp(1.0 - (r - 2.6) / 9.5, 0.0, 1.0);
	vec3 tone = mix(vec3(0.45, 0.07, 0.02), vec3(1.0, 0.45, 0.06), smoothstep(0.0, 0.55, heat));
	tone = mix(tone, vec3(1.0, 0.93, 0.72), smoothstep(0.6, 1.0, heat));
	// The side coming toward you is the brighter one.
	float beta = sqrt(0.5 / (r - 1.0));
	vec3 flow = normalize(cross(disc_axis, p));
	float boost = pow(1.0 / (1.0 - beta * dot(flow, -normalize(going))), 2.0);
	float edge = smoothstep(2.6, 3.1, r) * (1.0 - smoothstep(9.0, 13.0, r));
	float cover = clamp(edge * (0.35 + 0.85 * streak), 0.0, 1.0);
	return vec4(tone * (0.45 + 0.95 * streak) * (0.35 + 0.9 * heat) * boost, cover);
}

// Follows one sight line past the hole. Returns where it ends up looking.
vec3 past_hole(vec3 ray, out vec3 light, out float through) {
	light = vec3(0.0);
	through = 1.0;
	float angle = acos(clamp(dot(ray, hole_dir), -1.0, 1.0));
	if (hole_far * sin(min(angle, 1.5)) > 16.0 || angle > 1.5) {
		// Far from the hole the bend is small and has a plain formula.
		float bend = 1.0 / max(hole_far * tan(angle * 0.5), 0.001);
		vec3 side = normalize(ray - hole_dir * dot(ray, hole_dir));
		float to = angle - bend;
		return hole_dir * cos(to) + side * sin(to);
	}
	vec3 p = -hole_dir * hole_far;
	vec3 v = ray;
	vec3 h = cross(p, v);
	float h2 = dot(h, h);
	for (int i = 0; i < 360; i++) {
		float r2 = dot(p, p);
		float r = sqrt(r2);
		if (r < 1.02) {
			through = 0.0;
			break;
		}
		float dt = clamp(0.07 * (r - 0.8), 0.02, 6.0);
		if (r < 16.0) {
			dt = min(dt, 0.45);
		}
		vec3 before = p;
		v += -1.5 * h2 * p / (r2 * r2 * r) * dt;
		p += v * dt;
		float s0 = dot(before, disc_axis);
		float s1 = dot(p, disc_axis);
		if (disc_on > 0.5 && s0 * s1 < 0.0) {
			vec4 d = disc_at(mix(before, p, s0 / (s0 - s1)), v);
			light += d.rgb * d.a * through;
			through *= 1.0 - d.a;
		}
		if (dot(p, v) > 0.0 && r > hole_far && r > 30.0) {
			break;
		}
		if (i == 359) {
			through = 0.0;   // still circling: it never gets out
		}
	}
	return normalize(v);
}
"""

var out := ""
var main: Node


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _patched() -> String:
	var code: String = Sky3D.CODE
	code = code.replace("#include \"res://scripts/worlds.gdshaderinc\"",
		"#include \"res://scripts/worlds.gdshaderinc\"" + UNIFORMS + HOLE)
	code = code.replace("""		vec3 ray = normalize(EYEDIR);
		vec2 uv = globe(ray);""", """		// Square pixels, like the planets.
		vec3 eye = normalize(EYEDIR);
		vec3 sx = normalize(cross(hole_dir, vec3(0.0, 1.0, 0.0)));
		vec3 sy = cross(sx, hole_dir);
		vec3 sharp = eye;
		if (dot(eye, hole_dir) > 0.3) {
			vec2 at = vec2(dot(eye, sx), dot(eye, sy)) / dot(eye, hole_dir);
			at = (floor(at / 0.0042) + 0.5) * 0.0042;
			sharp = normalize(hole_dir + sx * at.x + sy * at.y);
		}
		vec3 light;
		float through;
		vec3 ray = past_hole(sharp, light, through);
		vec2 uv = globe(ray);""")
	assert("\t\tCOLOR = color;" in code)
	code = code.replace("""		COLOR = color;""", """			// Bright rings come out banded, as the rest of the game's art does.
			light = light / (1.0 + light * 0.35) * 1.3;
			COLOR = color * through + floor(min(light, vec3(1.0)) * 10.0 + 0.5) / 10.0;""")
	return code


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://hole_save.cfg"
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
	# Looking into the Milky Way, so there is plenty behind the hole to bend.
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

	# The system's own sun is not part of the scene.
	for node: Node in main.find_children("*", "", true, false):
		if node is Glare:
			node.visible = false
	var shader := Shader.new()
	shader.code = _patched()
	var m: ShaderMaterial = main.space.sky.material
	m.shader = shader
	m.set_shader_parameter("neb_a", Color("#3c58c8"))
	m.set_shader_parameter("neb_b", Color("#1a5a76"))
	for slot: String in ["planet", "moon"]:
		m.set_shader_parameter(slot + "_far", 1.0e7)
	m.set_shader_parameter("dot_count", 0)
	var fwd: Vector3 = main.flight.forward()
	var up: Vector3 = main.flight.basis.y
	var right: Vector3 = main.flight.basis.x
	m.set_shader_parameter("sun_dir", -fwd)
	m.set_shader_parameter("sun_far", 4000.0)
	# A little above the nose, so the crosshair does not sit on it.
	var toward := (fwd + up * 0.12).normalized()
	m.set_shader_parameter("hole_dir", toward)

	# name, distance, disc, lean toward you, roll
	var shots := [
		["1-quiet-far", 130.0, 0.0, 0.0, 0.0],
		["2-quiet-close", 22.0, 0.0, 0.0, 0.0],
		["3-disc-far", 110.0, 1.0, 0.14, 0.18],
		["4-disc", 48.0, 1.0, 0.12, 0.16],
		["5-disc-from-above", 55.0, 1.0, 0.75, 0.3],
		["6-disc-close", 24.0, 1.0, 0.17, 0.12],
		["7-disc-very-close", 14.0, 1.0, 0.2, 0.2],
	]
	for s: Array in shots:
		_place(m, toward, up, right, s[1], s[2], s[3], s[4])
		m.set_shader_parameter("spin_time", 3.0)
		await _save(s[0])
	# Flying up to it while the disc turns.
	for i in 48:
		var k := i / 47.0
		_place(m, toward, up, right, 110.0 * pow(24.0 / 110.0, k), 1.0, 0.1 + 0.07 * k, 0.16)
		m.set_shader_parameter("spin_time", i * 0.25)
		await _save("gif_%02d" % i)
	quit()


func _place(m: ShaderMaterial, fwd: Vector3, up: Vector3, right: Vector3, far: float, disc: float, lean: float, roll: float) -> void:
	m.set_shader_parameter("hole_far", far)
	m.set_shader_parameter("disc_on", disc)
	var axis := (up * cos(roll) + right * sin(roll)).normalized()
	axis = (axis * cos(lean) - fwd * sin(lean)).normalized()
	m.set_shader_parameter("disc_axis", axis)


func _save(name: String) -> void:
	# The start of the run leaves a red hit flash on the glass.
	main.controls.flash = 0.0
	main.controls.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
