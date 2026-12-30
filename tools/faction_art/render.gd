## One picture per model, framed to fit, plus a second angle for the hub.
##
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/faction_art/render.gd -- --faction=mandate --out=DIR [--only=name,name]
extends SceneTree

const SIZE := Vector2i(1200, 900)
const MODELS := ["lancer", "herald", "halberd", "quartermaster", "justiciar", "legion", "sovereign", "exodus",
	"bastion", "tollhouse", "rock_fort", "signal_post", "sunthrone"]


func _initialize() -> void:
	var out := "."
	var faction := "mandate"
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--faction="):
			faction = a.trim_prefix("--faction=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	var Kit: GDScript = load("res://tools/faction_art/%s.gd" % faction)
	if Kit == null or not Kit.can_instantiate():
		quit(1)
		return
	var view := SubViewport.new()
	view.size = SIZE
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070a14")
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 26.0
	view.add_child(camera)
	for name: String in (only if only else MODELS):
		var builder = Kit.new()
		builder.rng.seed = 11
		var model: Node3D = builder.call(name)
		view.add_child(model)
		var points := []
		for c in model.get_children():
			var mesh: Mesh = c.mesh
			if mesh is ArrayMesh:
				points.append_array(Array(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]))
		var views := [["", Vector3(-0.78, 0.42, -0.66)]]
		if name == "sunthrone":
			views = [["", Vector3(-0.66, 0.34, -0.68)], ["_back", Vector3(0.66, 0.3, 0.7)]]
		for v: Array in views:
			var dir: Vector3 = v[1].normalized()
			var reach := _frame(camera, points, dir)
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			var stars := Node3D.new()
			view.add_child(stars)
			for i in 500:
				var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
				if d.dot(dir) < -0.6:
					Glow.add(stars, Color(0.8, 0.85, 1.0, rng.randf_range(0.3, 0.9)), rng.randf_range(0.0015, 0.005) * reach * 9.0, d * reach * 8.0)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png("%s/%s%s.png" % [out, name, v[0]])
			print(name, v[0])
			stars.free()
		model.free()
	quit()


## Puts the camera so that every point is in the picture with a small margin.
func _frame(camera: Camera3D, points: Array, dir: Vector3) -> float:
	var right := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(right).normalized()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p: Vector3 in points:
		var q := Vector3(p.dot(right), p.dot(up), p.dot(dir))
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) / 2.0
	var target := right * mid.x + up * mid.y + dir * mid.z
	var ty := tan(deg_to_rad(camera.fov / 2.0))
	var tx := ty * SIZE.x / SIZE.y
	var far := 0.0
	for p: Vector3 in points:
		var r := p - target
		far = maxf(far, r.dot(dir) + maxf(absf(r.dot(right)) / tx, absf(r.dot(up)) / ty) * 1.08)
	camera.near = far * 0.02
	camera.far = far * 30.0
	camera.look_at_from_position(target + dir * far, target)
	return far
