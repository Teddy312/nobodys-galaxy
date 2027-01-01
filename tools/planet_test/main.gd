## Planet Test: fly over one world in the game's cockpit, and measure how fast the
## phone draws it. A test app of its own; none of this is in the game.
extends Node

const World := preload("res://world.gd")
const ART := Vector2(360, 780)
const FOV := 74.0
const SPEEDS := [60.0, 120.0, 240.0, 480.0, 900.0]
const TEST_SECONDS := 60.0
## The course the speed test flies: across the sea and hills, low through the city,
## past the wreck and the outpost, then high up.
const COURSE := [
	Vector3(0, 650, 0), Vector3(200, 420, -2500), Vector3(40, 430, -4700), Vector3(0, 300, -5600),
	Vector3(300, 320, -6800), Vector3(-1800, 450, -6600), Vector3(-4400, 260, -3900), Vector3(-4600, 300, -2600),
	Vector3(-1500, 500, -1200), Vector3(2500, 420, -800), Vector3(5000, 330, -2100), Vector3(5600, 400, -3600),
	Vector3(2800, 1900, -4200), Vector3(0, 2600, -2000), Vector3(-600, 900, 600),
]
const BUTTONS := [
	["SLOWER", Rect2(10, 636, 82, 34)], ["FASTER", Rect2(268, 636, 82, 34)],
	["SPEED TEST", Rect2(112, 728, 136, 40)], ["NEXT PLACE", Rect2(112, 684, 136, 34)],
]

var view := SubViewport.new()
var world := World.new()
var cam := Camera3D.new()
var hud := Control.new()

var at := Vector3(0, 450, -4300)
var heading := 0.0          ## radians, 0 flies towards -Z
var pitch := -0.05
var bank := 0.0
var speed := 2
var testing := -1.0         ## seconds into the speed test, or less than 0
var frames := PackedFloat32Array()
var result := []
var next_place := 0
var ready_to_fly := false
var steered := false

var _finger := -1
var _from := Vector2.ZERO
var _stick := Vector2.ZERO
var _fps := 0
var _slowest := 0.0
var _window := 0.0
var _worst := 0.0
var _count := 0
var _tris := 0
var _draws := 0
var _most_tris := 0
var _most_draws := 0
var _last := 0


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	view.size = Vector2i(ART)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	var screen := TextureRect.new()
	screen.texture = view.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	var flat := CanvasLayer.new()
	view.add_child(flat)
	var frame := TextureRect.new()
	frame.texture = load("res://art/cockpit.png")
	frame.size = ART
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flat.add_child(frame)
	hud.size = ART
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	flat.add_child(hud)
	await get_tree().process_frame
	await get_tree().process_frame
	_stage()
	world.follow(at, true)
	ready_to_fly = true
	_last = Time.get_ticks_usec()


func _stage() -> void:
	view.add_child(world)
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#2a5ea8")
	sky.sky_horizon_color = World.HORIZON
	sky.ground_horizon_color = World.HORIZON
	sky.ground_bottom_color = World.HORIZON
	sky.sun_angle_max = 20.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.7)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 1800.0
	env.fog_depth_end = 12000.0
	env.fog_depth_curve = 0.8
	env.fog_light_color = World.HORIZON
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)
	var light := DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.95, 0.85)
	view.add_child(light)
	light.look_at_from_position(Vector3.ZERO, -Vector3(0.55, 0.55, 0.35).normalized(), Vector3.UP)
	var near := 2.0
	var size := 2.0 * near * tan(deg_to_rad(FOV / 2.0))
	cam.set_frustum(size, Vector2(0, -(60.0 / ART.y) * size), near, 60000.0)
	view.add_child(cam)
	cam.current = true
	world.build()


func _process(delta: float) -> void:
	hud.queue_redraw()
	if not ready_to_fly:
		return
	var now := Time.get_ticks_usec()
	var real := (now - _last) / 1000000.0   # the true time the frame took
	_last = now
	_measure(real)
	if testing >= 0.0:
		_fly_course(delta)
	else:
		_fly(minf(delta, 0.1))
	world.follow(at)
	cam.position = at
	cam.rotation = Vector3(pitch, heading, bank)


func _fly(delta: float) -> void:
	var turn := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if _finger >= 0:
		turn = _stick
	heading -= turn.x * 0.8 * delta
	bank = lerpf(bank, -turn.x * 0.35, 1.0 - exp(-4.0 * delta))
	pitch = clampf(pitch - turn.y * 0.6 * delta, -0.7, 0.6)
	var ahead := Vector3(-sin(heading) * cos(pitch), sin(pitch), -cos(heading) * cos(pitch))
	at += ahead * SPEEDS[speed] * delta
	# The ship lifts itself off the ground and will not leave the air.
	var floor_at := maxf(world.height(at.x, at.z), world.height(at.x + ahead.x * 250.0, at.z + ahead.z * 250.0))
	var least := maxf(floor_at, 0.0) + 60.0
	if at.y < least:
		at.y = lerpf(at.y, least, 1.0 - exp(-5.0 * delta))
	at.y = minf(at.y, 4000.0)


func _course(t: float) -> Vector3:
	var n := COURSE.size()
	var i := int(t) % n
	var f := t - floorf(t)
	return (COURSE[i] as Vector3).cubic_interpolate(COURSE[(i + 1) % n], COURSE[(i + n - 1) % n], COURSE[(i + 2) % n], f)


func _fly_course(delta: float) -> void:
	testing += delta
	var t := minf(testing / TEST_SECONDS, 1.0) * (COURSE.size() - 1)
	var here := _course(t)
	here.y = maxf(here.y, maxf(world.height(here.x, here.z), 0.0) + 80.0)
	var ahead := _course(t + 0.25)
	var way := ahead - here
	var turn := wrapf(atan2(-way.x, -way.z) - heading, -PI, PI)
	heading += turn * minf(delta * 4.0, 1.0)
	bank = lerpf(bank, clampf(turn * 1.2, -0.45, 0.45), 1.0 - exp(-3.0 * delta))
	var dip := clampf(atan2(way.y, Vector2(way.x, way.z).length()) - 0.14, -0.6, 0.3)
	pitch = lerpf(pitch, dip, 1.0 - exp(-3.0 * delta))
	at = here
	if testing >= TEST_SECONDS:
		_finish()


func _start_test() -> void:
	result = []
	frames = PackedFloat32Array()
	_most_tris = 0
	_most_draws = 0
	world.rebuild_ms = 0.0
	at = COURSE[0]
	heading = 0.0
	pitch = -0.15
	world.follow(at, true)
	testing = 0.0
	_last = Time.get_ticks_usec()


func _finish() -> void:
	testing = -1.0
	_level_off()
	var sorted := Array(frames)
	sorted.sort()
	var total := 0.0
	for f: float in sorted:
		total += f
	var slow := sorted.slice(int(sorted.size() * 0.99))
	var slow_total := 0.0
	for f: float in slow:
		slow_total += f
	var stutters := sorted.filter(func(f: float) -> bool: return f > 0.05).size()
	var refresh := DisplayServer.screen_get_refresh_rate()
	result = [
		["SPEED TEST DONE", ""],
		["AVERAGE FPS", str(roundi(sorted.size() / maxf(total, 0.001)))],
		["SLOWEST 1% FPS", str(roundi(slow.size() / maxf(slow_total, 0.001)))],
		["LONGEST FRAME", "%d MS" % roundi(1000.0 * (sorted[-1] if not sorted.is_empty() else 0.0))],
		["STUTTERS", str(stutters)],
		["SCREEN HZ", str(roundi(refresh)) if refresh > 0 else "-"],
		["MOST TRIANGLES", str(_most_tris)],
		["MOST DRAWS", str(_most_draws)],
		["GROUND BUILD", "%d MS" % roundi(world.rebuild_ms)],
		["PHONE", OS.get_model_name().left(18)],
	]
	print(result)


func _measure(real: float) -> void:
	_window += real
	_worst = maxf(_worst, real)
	_count += 1
	var rid := view.get_viewport_rid()
	_tris = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
		RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	_draws = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	if testing >= 0.5:
		frames.append(real)
		_most_tris = maxi(_most_tris, _tris)
		_most_draws = maxi(_most_draws, _draws)
	if _window >= 1.0:
		_fps = roundi(_count / _window)
		_slowest = _worst
		_window = 0.0
		_worst = 0.0
		_count = 0


func _level_off() -> void:
	at = Vector3(0, 450, -4300)
	heading = 0.0
	pitch = -0.05
	bank = 0.0
	speed = 2
	world.follow(at, true)
	_last = Time.get_ticks_usec()


func _go_to() -> void:
	var places := [World.CITY, World.WRECK, World.OUTPOST]
	var place: Vector3 = places[next_place % places.size()]
	next_place += 1
	at = place + Vector3(0, 380, 1500)
	heading = 0.0
	pitch = -0.2
	world.follow(at, true)
	_last = Time.get_ticks_usec()


func _press(name: String) -> void:
	match name:
		"SLOWER":
			speed = maxi(speed - 1, 0)
		"FASTER":
			speed = mini(speed + 1, SPEEDS.size() - 1)
		"NEXT PLACE":
			_go_to()
		"SPEED TEST":
			_start_test()


func _input(event: InputEvent) -> void:
	if not ready_to_fly:
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position / get_viewport().get_visible_rect().size * ART
		if event.pressed:
			if not result.is_empty():
				result = []
				return
			for b: Array in BUTTONS:
				if (b[1] as Rect2).has_point(p):
					if testing < 0.0:
						_press(b[0])
					elif b[0] == "SPEED TEST":
						testing = -1.0
						_level_off()
					return
			_finger = event.index
			_from = p
			_stick = Vector2.ZERO
		elif event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		var p: Vector2 = event.position / get_viewport().get_visible_rect().size * ART
		_stick = ((p - _from) / 70.0).limit_length(1.0)
		steered = true


func _words(x: float, y: float, s: String, scale: int, colour: Color) -> void:
	hud.draw_rect(Rect2(x - 3, y - 3, Pixel.width(s, scale) + 6, 7 * scale + 6), Color(0, 0.02, 0.08, 0.7))
	Pixel.text(hud, Vector2(x, y), s, scale, colour)


func _draw_hud() -> void:
	var blue := Color("#8fd8ff")
	if not ready_to_fly:
		_words(180 - Pixel.width("BUILDING THE WORLD", 1) / 2.0, 320, "BUILDING THE WORLD", 1, blue)
		return
	_words(76, 98, "FPS %d" % _fps, 2, Color.WHITE)
	_words(206, 98, "WORST %d MS" % roundi(_slowest * 1000.0), 1, blue)
	_words(76, 118, "%d TRIANGLES  %d DRAWS" % [_tris, _draws], 1, blue)
	_words(74, 438, "M/S %d" % int(SPEEDS[speed]), 1, blue)
	_words(232, 438, "ALT %d" % roundi(at.y), 1, blue)
	for b: Array in BUTTONS:
		var r: Rect2 = b[1]
		var name: String = b[0]
		if testing >= 0.0:
			if name != "SPEED TEST":
				continue
			name = "STOP  %d" % ceili(TEST_SECONDS - testing)
		hud.draw_rect(r, Color(0.02, 0.06, 0.16, 0.92))
		hud.draw_rect(r, blue, false, 1.0)
		Pixel.text(hud, r.get_center() - Vector2(Pixel.width(name, 1) / 2.0, 3), name, 1, Color.WHITE)
	if testing < 0.0 and result.is_empty() and not steered:
		Pixel.text(hud, Vector2(180 - Pixel.width("DRAG TO STEER", 1) / 2.0, 412), "DRAG TO STEER", 1, Color(1, 1, 1, 0.7))
	if not result.is_empty():
		hud.draw_rect(Rect2(40, 150, 280, 270), Color(0, 0.02, 0.08, 0.95))
		hud.draw_rect(Rect2(40, 150, 280, 270), blue, false, 1.0)
		for i in result.size():
			var y := 164.0 + i * 23.0
			if i == 0:
				Pixel.text(hud, Vector2(180 - Pixel.width(result[i][0], 2) / 2.0, y), result[i][0], 2, Color("#ffe6a8"))
				continue
			Pixel.text(hud, Vector2(54, y + 6), result[i][0], 1, blue)
			Pixel.text(hud, Vector2(306 - Pixel.width(result[i][1], 1), y + 6), result[i][1], 1, Color.WHITE)
		Pixel.text(hud, Vector2(180 - Pixel.width("SCREENSHOT THIS. TAP TO CLOSE.", 1) / 2.0, 402), "SCREENSHOT THIS. TAP TO CLOSE.", 1, Color("#ffe6a8"))
