## Pictures of the spinning hangar, and the frames of a clip of it turning.
##
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/station_art/render_hangar.gd -- --out=DIR [--clip]
extends SceneTree

const Hub := preload("res://tools/station_art/hub_station.gd")
const Starter := preload("res://tools/ship_art/starter_fighter.gd")


func _initialize() -> void:
	var out := "."
	var clip := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--clip":
			clip = true
	var view := SubViewport.new()
	view.size = Vector2i(800, 550) if clip else Vector2i(1600, 1100)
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
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.near = 1.0
	camera.far = 200000.0
	view.add_child(camera)
	var hub := Hub.new().build([[0, 0], [0, 1]])
	view.add_child(hub)
	var drum: Node3D = hub.get_node("Hangar")
	if clip:
		# From just outside the door: the frame is still, the inside turns.
		camera.fov = 58.0
		camera.look_at_from_position(Vector3(0, 0, -2560), Vector3(0, 0, -1000))
		for i in 90:
			drum.rotation.z = TAU / 4.0 * i / 90.0
			await _shot(view, "%s/clip%02d.png" % [out, i])
		quit()
		return
	camera.fov = 82.0
	camera.look_at_from_position(Vector3(0, 6, -2060), Vector3(0, -12, -1000))
	await _shot(view, "%s/1-coming-through-the-door.png" % out)
	camera.look_at_from_position(Vector3(0, -140, -1955), Vector3(0, -150, -1000))
	await _shot(view, "%s/2-inside.png" % out)
	var mine := Starter.new().build()
	mine.position = Vector3(0, -312, -1570)
	drum.add_child(mine)
	camera.fov = 84.0
	camera.look_at_from_position(Vector3(30, -268, -1470), Vector3(0, -185, -1900))
	await _shot(view, "%s/3-landed-looking-to-the-exit.png" % out)
	camera.look_at_from_position(Vector3(0, -296, -1700), Vector3(0, -200, -1000))
	await _shot(view, "%s/4-from-the-pad.png" % out)
	# Cut open along the middle: the near plane slices the station in half.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2400.0
	camera.near = 3000.0
	camera.look_at_from_position(Vector3(3000, 0, -1350), Vector3(0, 0, -1350))
	await _shot(view, "%s/5-cut-open.png" % out)
	quit()


func _shot(view: SubViewport, path: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
