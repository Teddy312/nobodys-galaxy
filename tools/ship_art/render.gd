## Pictures of the starter fighter from several sides.
##
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/ship_art/render.gd -- --out=DIR
extends SceneTree

const Ship := preload("res://tools/ship_art/starter_fighter.gd")
const SIZE := Vector2i(1600, 1100)
## name, direction to the camera, width of view in units, up
const VIEWS := [
	["1-front-quarter", Vector3(-0.75, 0.48, -0.72), 31.0, Vector3.UP],
	["2-rear-quarter", Vector3(0.7, 0.45, 0.8), 33.0, Vector3.UP],
	["3-top", Vector3(0, 1, 0), 30.0, Vector3.LEFT],
	["4-side", Vector3(-1, 0, 0), 30.0, Vector3.UP],
	["5-front", Vector3(0, 0.08, -1), 27.0, Vector3.UP],
]


func _initialize() -> void:
	var out := "."
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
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
	camera.fov = 24.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.far = 2000.0
	view.add_child(camera)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var stars := Node3D.new()
	view.add_child(stars)
	for i in 700:
		var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		Glow.add(stars, Color(0.8, 0.85, 1.0, rng.randf_range(0.3, 0.9)), rng.randf_range(0.6, 2.4), dir * 500.0)
	view.add_child(Ship.new().build())
	for v: Array in VIEWS:
		var dir: Vector3 = v[1].normalized()
		var target := Vector3(0, 0.8, -1.4)
		var far: float = v[2] / 2.0 / tan(deg_to_rad(camera.fov / 2.0))
		camera.look_at_from_position(target + dir * far, target, v[3])
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/%s.png" % [out, v[0]])
		print(v[0])
	quit()
