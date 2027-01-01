extends SceneTree
## Pictures of the proposed sun looks, from the cockpit. The game is not changed.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 540x1200 -s tools/sun_looks/shot.gd -- out_dir

var out := ""
var main: Node


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _run() -> void:
	# Draw only the frames that are saved: there is no GPU here. Needs --fixed-fps.
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://sun_save.cfg"
	DirAccess.remove_absolute(main.save_path)
	root.add_child(main)
	for i in 10:
		await process_frame
	var glare: Control = main.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Glare)[0]
	var layer := glare.get_parent()
	var sun := _rect("res://tools/sun_looks/sun.gdshader")
	layer.add_child(sun)
	layer.move_child(sun, glare.get_index())
	var light := TextureRect.new()
	light.texture = load("res://art/cockpit.png")
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lm := ShaderMaterial.new()
	lm.shader = load("res://tools/sun_looks/cockpit.gdshader")
	light.material = lm
	layer.add_child(light)
	layer.move_child(light, main.controls.get_index() + 1)

	var sol: int = main.atlas.home()
	var sirius := sol
	for id: int in main.atlas.near(Vector3.ZERO, 40.0):
		if main.atlas.star(id).name == "Sol":
			sol = id
		if main.atlas.star(id).name == "Sirius":
			sirius = id
	var stars := {"sol": sol, "red": main.atlas.home(), "white": sirius}
	for star: String in stars:
		main.debug.teleport(stars[star])
		for far: Array in [["near", 4.2], ["mid", 9.0], ["far", 45.0]]:
			await _place(float(far[1]))
			for look in 4:
				glare.visible = look == 0
				sun.visible = look > 0
				light.visible = look > 1
				_feed(sun, light, look)
				main.combat.message = ""
				main.controls.queue_redraw()
				for i in 2:
					await process_frame
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, star, far[0], look])
				RenderingServer.render_loop_enabled = false
				print("shot ", star, far[0], look, " disc ", (sun.material as ShaderMaterial).get_shader_parameter("disc"), " at ", (sun.material as ShaderMaterial).get_shader_parameter("at"))
			print("saved ", star, " ", far[0])
	quit()


func _rect(path: String) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(path)
	r.material = m
	return r


func _place(radii: float) -> void:
	main.set_physics_process(true)
	main.debug.teleport_to("sun")
	var system: StarSystem = main.docking.system
	var sunward := system.offset_between("planet", "sun").normalized()
	var from: Vector3 = main.cruise.centre("sun") + sunward * system.radius("sun") * radii
	var aim: Vector3 = main.cruise.centre("sun") - from
	main._shift(system.reframe("sun", from))
	main.flight.position = Vector3.ZERO
	var nose := Basis.looking_at(aim, Vector3.UP)
	main.flight.basis = Basis(nose.x, -0.13) * nose
	main.flight.velocity = Vector3.ZERO
	main.space.advance(main.flight, 0.016)
	for i in 3:
		await physics_frame
	main.set_physics_process(false)
	for rock: Node3D in main.space.rocks:
		rock.visible = false
	main.controls.damage.clear()
	main.controls.flash = 0.0
	main.combat.message = ""
	# Long enough for "arrived" to leave the window.
	for i in 300:
		await process_frame


func _feed(sun: ColorRect, light: TextureRect, look: int) -> void:
	var space: Space = main.space
	var screen: Control = main._screen
	var view: SubViewport = main._view
	var camera := space.camera
	var to := space.docking.system.local("sun") - space.eye
	var dir := to.normalized()
	var spot := camera.unproject_position(camera.global_position + space.into * dir * 100.0 * maxf(camera.near, 1.0))
	var scale := screen.size / Vector2(view.size)
	var at := screen.position + spot * scale
	var angle := asin(minf(space.docking.system.radius("sun") / to.length(), 0.999))
	# The edge of the face, found the same way as its middle.
	var side := dir.rotated(dir.cross(Vector3.UP).normalized(), angle)
	var edge := camera.unproject_position(camera.global_position + space.into * side * 100.0 * maxf(camera.near, 1.0))
	var disc := spot.distance_to(edge) * scale.y
	var whole := root.get_visible_rect().size
	sun.position = Vector2.ZERO
	sun.size = whole
	var k: float = main.controls.art_scale()
	light.position = main.controls.art_origin()
	light.size = Cockpit.ART * k
	for r: Control in [sun, light]:
		var m: ShaderMaterial = r.material
		m.set_shader_parameter("at", at - r.position)
		m.set_shader_parameter("size", r.size)
		m.set_shader_parameter("tint", space._sun.light_color)
	(sun.material as ShaderMaterial).set_shader_parameter("look", look)
	(sun.material as ShaderMaterial).set_shader_parameter("disc", disc)
	(light.material as ShaderMaterial).set_shader_parameter("amount", 1.0 if look == 2 else 1.7)
	if look == 1:
		light.visible = false
