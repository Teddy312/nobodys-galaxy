## The asteroid belt up close: low-poly rocks in the house style, and Mars's two little
## moons, which are lumps rather than balls.
##
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/world_art/belt.gd -- --out=DIR
extends SceneTree


func _initialize() -> void:
	var out := "."
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sky := PanoramaSkyMaterial.new()
	var stars := Sky3D._stars().get_image()
	var back := Image.create(stars.get_width(), stars.get_height(), false, Image.FORMAT_RGB8)
	for y in back.get_height():
		for x in back.get_width():
			back.set_pixel(x, y, stars.get_pixel(x, y) + Color(0.027, 0.035, 0.086))
	sky.panorama = ImageTexture.create_from_image(back)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 55.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	view.add_child(camera)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var rocks: Array[ArrayMesh] = []
	for i in 6:
		rocks.append(_rock(i, Color("#8d7b6a") if i < 4 else Color("#6c6f78")))
	var belt := Node3D.new()
	view.add_child(belt)
	# A few near, then a wide thin stream running off into the distance.
	for at: Vector4 in [Vector4(-6.5, -3.4, -20, 2.4), Vector4(9.0, 2.6, -34, 2.2), Vector4(2.0, -1.2, -55, 1.8)]:
		_drop(belt, rocks, Vector3(at.x, at.y, at.z), at.w, rng)
	for i in 1500:
		var far := rng.randf()
		var z := -45.0 - far * far * 620.0
		var x := rng.randfn() * (26.0 + far * 70.0) - z * 0.18
		var y := rng.randfn() * 3.0 + x * 0.07 + z * 0.015 - 2.0
		_drop(belt, rocks, Vector3(x, y, z), 0.12 + pow(rng.randf(), 5.0) * 1.8, rng)
	await _shoot(view, out + "/belt.png")

	belt.visible = false
	view.size = Vector2i(640, 640)
	camera.fov = 30.0
	for pair: Array in [["sol-phobos", 9, Color("#8a7a6c"), Vector3(1.25, 0.95, 1.0)], ["sol-deimos", 14, Color("#a59484"), Vector3(1.15, 0.85, 1.0)]]:
		var moon := MeshInstance3D.new()
		moon.mesh = _rock(pair[1], pair[2])
		moon.scale = pair[3]
		moon.position = Vector3(0, 0, -8.4)
		moon.rotation = Vector3(0.3, 0.7, 0.15)
		view.add_child(moon)
		await _shoot(view, "%s/%s.png" % [out, pair[0]])
		moon.queue_free()
		await process_frame
	quit()


func _shoot(view: SubViewport, path: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
	print(path)


func _drop(parent: Node3D, rocks: Array[ArrayMesh], at: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = rocks[rng.randi() % rocks.size()]
	rock.position = at
	rock.scale = Vector3.ONE * size
	rock.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	parent.add_child(rock)


## A dented ball with flat faces, its light baked into the vertex colours.
func _rock(seed_value: int, tint: Color) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.9
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 16
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key := Vector3(-0.7, 0.55, 0.45).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var stretch := Vector3(rng.randf_range(0.8, 1.35), rng.randf_range(0.65, 1.0), rng.randf_range(0.8, 1.1))
	for i in range(0, index.size(), 3):
		var tri: Array[Vector3] = []
		for k in 3:
			var p := points[index[i + k]].normalized()
			tri.append(p * stretch * (1.0 + 0.45 * noise.get_noise_3dv(p) + 0.16 * noise.get_noise_3dv(p * 3.0)))
		var normal := (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
		if normal.length() < 0.5:
			continue
		var light := 0.24 + 0.9 * maxf(normal.dot(key), 0.0) + 0.10 * maxf(-normal.x, 0.0)
		var shade := tint * light * rng.randf_range(0.86, 1.1)
		shade.a = 1.0
		for k in 3:
			tool.set_color(shade)
			tool.add_vertex(tri[k])
	var mesh := tool.commit()
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.vertex_color_use_as_albedo = true
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, skin)
	return mesh
