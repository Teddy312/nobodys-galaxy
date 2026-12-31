## One square picture of each planet and moon look.
##
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/world_art/render.gd -- --out=DIR
extends SceneTree

const SIZE := 640
## name, kind, extra: map, ring, chunky, sun (from the camera's right, up, towards it)
const SHOTS := [
	["barren", 0], ["desert", 1], ["ocean", 2], ["earthlike", 3], ["ice", 4], ["lava", 5, {"sun": Vector3(-0.85, 0.25, 0.1)}],
	["toxic", 6], ["gas", 7], ["icegiant", 8], ["ringed", 9, {"ring": true}],
	["moon-ice", 10], ["moon-volcanic", 11], ["moon-cratered", 12],
	["shattered", 13], ["nightglow", 14, {"sun": Vector3(-0.9, 0.2, 0.12)}], ["eye", 15, {"sun": Vector3(0.25, 0.1, 1.0)}],
	["barren-pixel", 0, {"chunky": true}], ["earthlike-pixel", 3, {"chunky": true}], ["gas-pixel", 7, {"chunky": true}],
	["sol-mercury", 100, {"map": "mercury"}], ["sol-venus", 103, {"map": "venus"}],
	["sol-earth", 101, {"map": "earth", "lon": 10.0, "lat": 22.0}], ["sol-mars", 102, {"map": "mars", "lon": -65.0, "lat": 5.0}],
	["sol-jupiter", 104, {"map": "jupiter", "lon": 5.0, "lat": -8.0}], ["sol-saturn", 104, {"map": "saturn", "ring": true}],
	["sol-uranus", 105, {"map": "uranus", "ring": true, "faint": true}], ["sol-neptune", 106, {"map": "neptune", "lat": -12.0}],
	["sol-luna", 100, {"map": "luna", "lat": 5.0}], ["sol-io", 100, {"map": "io", "lon": -75.0}],
	["sol-europa", 100, {"map": "europa"}], ["sol-ganymede", 100, {"map": "ganymede", "lon": -110.0}],
	["sol-callisto", 100, {"map": "callisto", "lon": -40.0, "lat": 10.0}], ["sol-titan", 107, {"map": "titan"}],
	["sol-enceladus", 100, {"map": "enceladus", "lat": -50.0}], ["sol-rhea", 100, {"map": "rhea", "lon": 90.0}],
	["sol-titania", 100, {"map": "titania", "lon": -20.0}], ["sol-oberon", 100, {"map": "oberon"}],
	["sol-triton", 100, {"map": "triton", "lat": -20.0}],
]


func _initialize() -> void:
	var out := "."
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var here := (get_script() as Script).resource_path.get_base_dir()
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var material := ShaderMaterial.new()
	material.shader = load(here + "/worlds.gdshader")
	material.set_shader_parameter("stars", Sky3D._stars())
	material.set_shader_parameter("grain", _grain())
	material.set_shader_parameter("pits", _pits())
	material.set_shader_parameter("cracks", _cracks())
	material.set_shader_parameter("craters", _craters())
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = material
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var camera := Camera3D.new()
	view.add_child(camera)
	for shot: Array in SHOTS:
		if only != "" and not only.split(",").has(shot[0]):
			continue
		var more: Dictionary = shot[2] if shot.size() > 2 else {}
		var ring: bool = more.get("ring", false)
		var far := 6.0
		# How much of the picture the world fills, rings and all.
		var wide := 2.5 if ring else 1.18
		camera.fov = rad_to_deg(2.0 * atan(tan(asin(1.0 / far)) * wide))
		var sun: Vector3 = (more.get("sun", Vector3(-0.62, 0.38, 0.62)) as Vector3).normalized()
		var lon: float = deg_to_rad(more.get("lon", 0.0))
		var lat: float = deg_to_rad(more.get("lat", 12.0))
		# From the camera's directions into the world's own ground.
		var turn := Basis(Vector3.UP, lon) * Basis(Vector3.RIGHT, -lat)
		material.set_shader_parameter("kind", shot[1])
		material.set_shader_parameter("planet_dir", Vector3(0, 0, -1))
		material.set_shader_parameter("planet_far", far)
		material.set_shader_parameter("turn", turn)
		# The eye world works out its belts in its own ground, so it gets the sun there.
		material.set_shader_parameter("sun_dir", sun)
		if shot[1] == 15:
			material.set_shader_parameter("turn", Basis.IDENTITY)
		material.set_shader_parameter("chunky", more.get("chunky", false))
		material.set_shader_parameter("ringed", 1.0 if ring else 0.0)
		material.set_shader_parameter("ring_axis", Vector3(-0.22, 0.93, 0.34).normalized())
		material.set_shader_parameter("ring_tint", Color("#5b6c74") if more.get("faint", false) else Color("#d9c39a"))
		if more.has("map"):
			var image := Image.load_from_file(ProjectSettings.globalize_path("%s/maps/%s.png" % [here, more.map]))
			image.generate_mipmaps()
			material.set_shader_parameter("map", ImageTexture.create_from_image(image))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/%s.png" % [out, shot[0]])
		print(shot[0])
	quit()


# Smoother than the game's: fewer layers, so coasts and patches do not break into speckle.
static func _grain() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.022
	noise.fractal_octaves = 3
	noise.seed = 21
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# Plain cells, one layer: each dip is a round crater or vent.
static func _pits() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 0.05
	noise.seed = 21
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# Craters stamped on a tile: mid grey leaves the ground be, darker is floor, lighter is lip.
static func _craters() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var side := 512
	var shade := PackedFloat32Array()
	shade.resize(side * side)
	shade.fill(0.5)
	var sizes: Array = []
	for i in 260:
		sizes.append(4.0 + 56.0 * pow(rng.randf(), 4.0))
	sizes.sort()
	sizes.reverse()
	for r: float in sizes:
		var at := Vector2(rng.randf() * side, rng.randf() * side)
		var reach := int(r * 1.6) + 1
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var d := Vector2(dx, dy).length() / r
				if d > 1.6:
					continue
				var i := posmod(int(at.y) + dy, side) * side + posmod(int(at.x) + dx, side)
				# Lit from one side inside the bowl, so it reads as a dent.
				var lean := clampf((dx + dy) / (r * 1.4), -1.0, 1.0)
				if d < 0.9:
					shade[i] = 0.36 + 0.17 * lean * d
				else:
					var lip := exp(-pow((d - 1.0) / 0.13, 2.0))
					shade[i] = lerpf(shade[i], 0.5, 0.5 * (1.0 - smoothstep(1.0, 1.6, d))) + 0.24 * lip
	var image := Image.create(side, side, false, Image.FORMAT_L8)
	for y in side:
		for x in side:
			var v := clampf(shade[y * side + x], 0.0, 1.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _cracks() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 0.04
	noise.seed = 5
	var image := noise.get_seamless_image(256, 256, false, false, 0.1, true)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
