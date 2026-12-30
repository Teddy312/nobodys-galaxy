## Pictures of the hub station, the last two with the fighters for size.
##
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/station_art/render.gd -- --out=DIR
extends SceneTree

const Hub := preload("res://tools/station_art/hub_station.gd")
const Starter := preload("res://tools/ship_art/starter_fighter.gd")
const Heavy := preload("res://tools/ship_art/heavy_fighter.gd")
const SIZE := Vector2i(1600, 1100)
## name, direction to the camera, width of view in metres, target
const VIEWS := [
	["1-like-your-sketch", Vector3(0.74, 0.27, -0.62), 5300.0, Vector3(0, -30, -350)],
	["2-from-behind", Vector3(-0.62, 0.36, 0.72), 5200.0, Vector3(0, -30, 0)],
	["3-side", Vector3(1, 0, 0), 5000.0, Vector3(0, 0, -250)],
	["4-front", Vector3(0, 0, -1), 5500.0, Vector3(0, 0, 0)],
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
	camera.fov = 26.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.near = 4.0
	camera.far = 200000.0
	view.add_child(camera)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var stars := Node3D.new()
	view.add_child(stars)
	for i in 700:
		var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		Glow.add(stars, Color(0.8, 0.85, 1.0, rng.randf_range(0.3, 0.9)), rng.randf_range(60, 220), dir * 50000.0)
	view.add_child(Hub.new().build())
	for v: Array in VIEWS:
		var dir: Vector3 = v[1].normalized()
		var far: float = v[2] / 2.0 / tan(deg_to_rad(camera.fov / 2.0))
		camera.look_at_from_position(v[3] + dir * far, v[3])
		await _shot(view, "%s/%s.png" % [out, v[0]])
	# At the door, with the two fighters.
	var door := Vector3(0, 0, -2300)
	var small := Starter.new().build()
	small.position = door + Vector3(75, -28, -130)
	small.rotation.y = PI
	view.add_child(small)
	var big := Heavy.new().build()
	big.position = door + Vector3(-60, 0, -150)
	big.rotation.y = PI
	view.add_child(big)
	camera.fov = 45.0
	camera.look_at_from_position(door + Vector3(250, 140, -720), door + Vector3(-10, -5, -60))
	await _shot(view, "%s/5-at-the-entrance.png" % out)
	camera.look_at_from_position(door + Vector3(40, 30, -1400), door + Vector3(0, 60, 0))
	await _shot(view, "%s/6-coming-in.png" % out)
	quit()


func _shot(view: SubViewport, path: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
	print(path)
