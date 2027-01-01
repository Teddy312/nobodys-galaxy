## One picture per faction per station type.
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/station_types/render.gd -- --out=DIR [--factions=a,b] [--types=a,b]
extends SceneTree

const Layouts := preload("res://scripts/models/stations/layouts.gd")
const SIZE := Vector2i(900, 700)


func _initialize() -> void:
	var out := "."
	var factions := ["mandate", "meridian", "clans", "choir", "verdant"]
	var types: Array = Layouts.TYPES
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--factions="):
			factions = Array(a.trim_prefix("--factions=").split(","))
		elif a.begins_with("--types="):
			types = Array(a.trim_prefix("--types=").split(","))
	var view := SubViewport.new()
	view.size = SIZE
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	# Only draw the frames that are saved: there is no GPU here.
	RenderingServer.render_loop_enabled = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070a14")
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 26.0
	view.add_child(camera)
	for faction: String in factions:
		var Kit: GDScript = load("res://scripts/models/stations/%s.gd" % faction)
		if Kit == null or not Kit.can_instantiate():
			push_error("cannot load " + faction)
			quit(1)
			return
		for type: String in types:
			var builder = Kit.new()
			if faction == "meridian":
				builder.kind = type
			var model: Node3D = Layouts.build(builder, type)
			view.add_child(model)
			var points := []
			_points(model, Transform3D.IDENTITY, points)
			var dir := Vector3(-0.72, 0.48, -0.66).normalized()
			var reach := _frame(camera, points, dir)
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			var stars := Node3D.new()
			view.add_child(stars)
			for i in 500:
				var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
				if d.dot(dir) < -0.6:
					Glow.add(stars, Color(0.8, 0.85, 1.0, rng.randf_range(0.3, 0.9)), rng.randf_range(0.0015, 0.005) * reach * 9.0, d * reach * 8.0)
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png("%s/%s_%s.png" % [out, faction, type])
			var box := AABB(points[0], Vector3.ZERO)
			for p: Vector3 in points:
				box = box.expand(p)
			print(faction, " ", type, " ", box.size.round())
			RenderingServer.render_loop_enabled = false
			stars.free()
			model.free()
	quit()


func _points(node: Node3D, xf: Transform3D, into: Array) -> void:
	for c in node.get_children():
		var t: Transform3D = xf * c.transform
		if c is MeshInstance3D and c.mesh is ArrayMesh and c.mesh.get_surface_count() > 0:
			var arrays: Array = c.mesh.surface_get_arrays(0)
			for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				into.append(t * p)
		_points(c, t, into)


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
		far = maxf(far, r.dot(dir) + maxf(absf(r.dot(right)) / tx, absf(r.dot(up)) / ty) * 1.06)
	camera.near = far * 0.02
	camera.far = far * 30.0
	camera.look_at_from_position(target + dir * far, target)
	return far
