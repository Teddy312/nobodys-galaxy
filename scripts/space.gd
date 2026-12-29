## The 3D world seen through the window: stars, dust, asteroids, a beacon and a ring course.
class_name Space
extends Node3D

const FIELD := 700.0        ## asteroids wrap around the ship inside a cube this far each way
const DUST := 90.0
const ROCKS := 140
const DUST_COUNT := 350
const RING_RADIUS := 14.0

var camera := Camera3D.new()
var rocks: Array[MeshInstance3D] = []
var rings: Array[MeshInstance3D] = []
var next_ring := 0
var laps := 0
var beacon := Node3D.new()
var station := Node3D.new()
var guides := Node3D.new()      ## the way in, shown once you are cleared to dock
var bulk := Node3D.new()        ## the station as something that stops shots and pirates
var _ring := Node3D.new()

var _sky := Node3D.new()
var _dust := MultiMesh.new()
var _dust_pos := PackedVector3Array()
var _spins: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	# Same width of view on every phone, so turning feels the same.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 68.0
	camera.far = 4000.0
	add_child(camera)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070916")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#46507a")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.8, 0.0)
	sun.light_color = Color("#ffe3b8")
	sun.light_energy = 1.3
	add_child(sun)

	_build_sky()
	_build_dust()
	_build_rocks()
	_build_beacon()
	_build_rings()
	_build_station()


func _random_dir() -> Vector3:
	var v := Vector3.ZERO
	while v.length_squared() < 0.01 or v.length_squared() > 1.0:
		v = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
	return v.normalized()


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


func _instance(mesh: Mesh, material: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _build_sky() -> void:
	add_child(_sky)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var tints := [Color("#e8ecff"), Color("#9fb4ff"), Color("#ffd9a0"), Color("#8890b0")]
	for tint in tints:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cube
		mm.instance_count = 220
		for i in mm.instance_count:
			# A third of the stars crowd into a band, like the Milky Way.
			var d := _random_dir()
			if i % 3 == 0:
				d = Vector3(d.x, d.y * 0.12 + d.x * 0.3, d.z).normalized()
			var size := _rng.randf_range(3.0, 7.0)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), d * 2500.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _flat(tint)
		_sky.add_child(mmi)
	var planet := SphereMesh.new()
	planet.radius = 260.0
	planet.height = 520.0
	planet.radial_segments = 20
	planet.rings = 12
	var p := _instance(planet, _rock_material(Color("#7a4f9e"), 64), _sky)
	p.position = Vector3(-900, 250, -1900)


func _build_dust() -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.12, 0.12, 1.0)
	_dust.transform_format = MultiMesh.TRANSFORM_3D
	_dust.mesh = streak
	_dust.instance_count = DUST_COUNT
	for i in DUST_COUNT:
		_dust_pos.append(Vector3(_rng.randf_range(-DUST, DUST), _rng.randf_range(-DUST, DUST), _rng.randf_range(-DUST, DUST)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _dust
	mmi.material_override = _flat(Color("#7f8bc0"))
	mmi.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	add_child(mmi)


func _rock_material(tint: Color, size: int) -> StandardMaterial3D:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, tint * _rng.randf_range(0.55, 1.1))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.5
	return m


## A lumpy low-poly rock with flat faces, radius about 1.
func _rock_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lumps := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in index:
		var v := verts[i]
		var key := Vector3i((v * 100.0).round())
		if not lumps.has(key):
			lumps[key] = _rng.randf_range(0.7, 1.25)
		st.add_vertex(v * lumps[key])
	st.generate_normals()
	return st.commit()


func _build_rocks() -> void:
	var meshes: Array[ArrayMesh] = []
	for i in 5:
		meshes.append(_rock_mesh())
	var mats := [_rock_material(Color("#8d7a68"), 32), _rock_material(Color("#6e7287"), 32)]
	for i in ROCKS:
		var rock := _instance(meshes[i % meshes.size()], mats[i % mats.size()], self)
		var size := _rng.randf_range(3.0, 14.0) if i % 12 else _rng.randf_range(25.0, 45.0)
		rock.scale = Vector3.ONE * size
		# Keep the start area and the ring course clear.
		while true:
			rock.position = Vector3(_rng.randf_range(-FIELD, FIELD), _rng.randf_range(-FIELD, FIELD), _rng.randf_range(-FIELD, FIELD))
			if rock.position.length() > 120.0 + size:
				break
		rocks.append(rock)
		_spins.append(_random_dir() * _rng.randf_range(0.02, 0.2))


func _build_beacon() -> void:
	add_child(beacon)
	beacon.position = Vector3(60, 25, -420)
	var core := CylinderMesh.new()
	core.top_radius = 7.0
	core.bottom_radius = 7.0
	core.height = 40.0
	core.radial_segments = 6
	_instance(core, _rock_material(Color("#b9bfd0"), 32), beacon)
	var arm := BoxMesh.new()
	arm.size = Vector3(60, 3, 3)
	_instance(arm, _rock_material(Color("#8088a0"), 32), beacon)
	var lamp := BoxMesh.new()
	lamp.size = Vector3(5, 5, 5)
	for x in [-30.0, 30.0]:
		_instance(lamp, _flat(Color("#ffb340")), beacon).position.x = x
		Glow.add(beacon, Color(1.0, 0.65, 0.2, 0.8), 26.0, Vector3(x, 0, 0))
	_instance(lamp, _flat(Color("#58d6ff")), beacon).position.y = 23.0
	Glow.add(beacon, Color(0.3, 0.8, 1.0, 0.8), 26.0, Vector3(0, 23, 0))


func _build_rings() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = RING_RADIUS
	torus.outer_radius = RING_RADIUS + 1.6
	torus.rings = 16
	torus.ring_segments = 6
	var points := [
		Vector3(0, 0, -140), Vector3(40, 10, -290), Vector3(170, 30, -370), Vector3(290, 0, -260),
		Vector3(270, -50, -80), Vector3(150, -30, 40), Vector3(20, 40, 110), Vector3(-90, 10, 20),
	]
	for i in points.size():
		var ring := _instance(torus, _flat(Color.WHITE), self)
		ring.position = points[i]
		var through: Vector3 = (points[(i + 1) % points.size()] - points[(i - 1 + points.size()) % points.size()]).normalized()
		ring.basis = Basis(Quaternion(Vector3.UP, through))
		rings.append(ring)
	_color_rings()


func _color_rings() -> void:
	for i in rings.size():
		var color := Color("#343b63")
		if i == next_ring:
			color = Color("#ffb340")
		elif i == (next_ring + 1) % rings.size():
			color = Color("#3f8fb0")
		(rings[i].material_override as StandardMaterial3D).albedo_color = color


func _build_station() -> void:
	add_child(station)
	station.position = Docking.POSITION
	add_child(bulk)
	bulk.position = Docking.POSITION
	bulk.scale = Vector3.ONE * 70.0
	var skin := _rock_material(Color("#9aa3b8"), 32)
	var trim := _rock_material(Color("#3f6fb0"), 32)
	var dark := _flat(Color("#05070f"))
	var half := Docking.HALF_LENGTH
	var door := Docking.MOUTH

	var drum := CylinderMesh.new()
	drum.top_radius = Docking.RADIUS
	drum.bottom_radius = Docking.RADIUS
	drum.height = half * 2.0
	drum.radial_segments = 8
	drum.rings = 1
	var body := _instance(drum, skin, station)
	body.rotation = Vector3(PI / 2.0, 0, 0)
	for z in [-half + 5.0, half - 5.0]:
		var band := CylinderMesh.new()
		band.top_radius = Docking.RADIUS + 1.5
		band.bottom_radius = Docking.RADIUS + 1.5
		band.height = 5.0
		band.radial_segments = 8
		band.cap_top = false
		band.cap_bottom = false
		var b := _instance(band, trim, station)
		b.rotation = Vector3(PI / 2.0, 0, 0)
		b.position.z = z
	# Lit windows round the drum, on the middle of each flat side.
	var pane := BoxMesh.new()
	pane.size = Vector3(3.0, 1.0, 2.0)
	var warm := _flat(Color("#ffd58a"))
	for side in 8:
		var angle := TAU * (side + 0.5) / 8.0
		var out := Vector3(cos(angle), sin(angle), 0)
		for i in 9:
			if _rng.randf() < 0.35:
				continue
			var w := _instance(pane, warm, station)
			w.position = out * (Docking.RADIUS * cos(PI / 8.0) + 0.2) + Vector3(0, 0, -20 + i * 5.0)
			w.basis = Basis(out.cross(Vector3.BACK), out, Vector3.BACK)

	# The bay door: a black opening in a bright frame.
	var front := -half - 0.4
	var opening := BoxMesh.new()
	opening.size = Vector3(door.x * 2.0, door.y * 2.0, 0.4)
	_instance(opening, dark, station).position.z = front
	var back := BoxMesh.new()
	back.size = Vector3(16, 1.0, 0.2)
	for y in [-6.0, 0.0, 6.0]:
		_instance(back, _flat(Color("#2a4a80")), station).position = Vector3(0, y, front - 0.3)
	var lintel := BoxMesh.new()
	lintel.size = Vector3(door.x * 2.0 + 8.0, 4.0, 4.0)
	var jamb := BoxMesh.new()
	jamb.size = Vector3(4.0, door.y * 2.0, 4.0)
	for s in [-1.0, 1.0]:
		_instance(lintel, trim, station).position = Vector3(0, s * (door.y + 2.0), front - 1.5)
		_instance(jamb, trim, station).position = Vector3(s * (door.x + 2.0), 0, front - 1.5)
	var lamp := BoxMesh.new()
	lamp.size = Vector3(1.6, 1.6, 0.8)
	for i in 8:
		var x := -door.x + 2.5 + i * (door.x * 2.0 - 5.0) / 7.0
		for s in [-1.0, 1.0]:
			var at := Vector3(x, s * (door.y + 2.0), front - 3.8)
			_instance(lamp, _flat(Color("#ffb340")), station).position = at
			Glow.add(station, Color(1.0, 0.65, 0.2, 0.55), 6.0, at + Vector3(0, 0, -1))
	# A sign over the door.
	var letters := _lettering(Docking.NAME, Color("#60d6ff"))
	var sign := QuadMesh.new()
	sign.size = Vector2(letters.get_width(), letters.get_height()) * 0.75
	var painted := _flat(Color.WHITE)
	painted.albedo_texture = ImageTexture.create_from_image(letters)
	painted.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	painted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var board := _instance(sign, painted, station)
	board.position = Vector3(0, door.y + 12.0, front - 1.0)
	board.rotation.y = PI
	# A floodlight, so the side you arrive at is never in the dark.
	var flood := OmniLight3D.new()
	flood.position = Vector3(-30, 40, front - 90.0)
	flood.omni_range = 260.0
	flood.omni_attenuation = 0.5
	flood.light_color = Color("#cfe0ff")
	flood.light_energy = 1.4
	station.add_child(flood)
	var mast := BoxMesh.new()
	mast.size = Vector3(2, 44, 2)
	_instance(mast, skin, station).position = Vector3(0, Docking.RADIUS + 20.0, 16)
	var tip := BoxMesh.new()
	tip.size = Vector3(5, 5, 5)
	_instance(tip, _flat(Color("#ff484c")), station).position = Vector3(0, Docking.RADIUS + 43.0, 16)
	Glow.add(station, Color(1.0, 0.25, 0.25, 0.8), 28.0, Vector3(0, Docking.RADIUS + 43.0, 16))

	# The turning ring and its spokes.
	station.add_child(_ring)
	_ring.position.z = Docking.RING_AT
	var torus := TorusMesh.new()
	torus.inner_radius = Docking.RING_RADIUS - Docking.RING_TUBE
	torus.outer_radius = Docking.RING_RADIUS + Docking.RING_TUBE
	torus.rings = 24
	torus.ring_segments = 6
	var hoop := _instance(torus, skin, _ring)
	hoop.rotation.x = PI / 2.0
	var spoke := BoxMesh.new()
	spoke.size = Vector3(Docking.RING_RADIUS - Docking.RADIUS + 6.0, 3.0, 3.0)
	for i in Docking.SPOKES:
		var angle := TAU * i / Docking.SPOKES
		var arm := _instance(spoke, trim, _ring)
		arm.position = Vector3(cos(angle), sin(angle), 0) * (Docking.RADIUS + Docking.RING_RADIUS) / 2.0
		arm.rotation.z = angle
		for k in 5:
			var light := _instance(lamp, warm, _ring)
			var a := angle + TAU * (k + 0.5) / (Docking.SPOKES * 5.0)
			light.position = Vector3(cos(a), sin(a), 0) * Docking.RING_RADIUS + Vector3(0, 0, -Docking.RING_TUBE)

	# Frames to fly through on the way in.
	station.add_child(guides)
	guides.visible = false
	var across := BoxMesh.new()
	across.size = Vector3(door.x * 1.6, 0.6, 0.6)
	var upright := BoxMesh.new()
	upright.size = Vector3(0.6, door.y * 1.6, 0.6)
	var green := _flat(Color("#6eeb5a"))
	for i in 4:
		var z := -half - 35.0 - i * 40.0
		for s in [-1.0, 1.0]:
			_instance(across, green, guides).position = Vector3(0, s * door.y * 0.8, z)
			_instance(upright, green, guides).position = Vector3(s * door.x * 0.8, 0, z)


## Words in the game's own pixel font, for painting on things.
func _lettering(words: String, color: Color) -> Image:
	var img := Image.create(int(Pixel.width(words, 1)), 7, false, Image.FORMAT_RGBA8)
	for i in words.length():
		var rows: Array = Pixel.GLYPHS.get(words[i], [])
		for y in rows.size():
			for x in 5:
				if rows[y] & (16 >> x):
					img.set_pixel(i * 6 + x, y, color)
	return img


## Rocks that would sit in the station or its way in are taken out of the game.
func _near_station(at: Vector3, size: float) -> bool:
	var close := Geometry3D.get_closest_point_to_segment(at, Docking.POSITION, Docking.POSITION + Vector3(0, 0, -250))
	return at.distance_to(close) < Docking.RING_RADIUS + 20.0 + size


## Everything that stops pirates and shots.
func obstacles() -> Array[Node3D]:
	var out: Array[Node3D] = [bulk]
	for rock in rocks:
		if rock.visible:
			out.append(rock)
	return out


func turn_station(docking: Docking) -> void:
	_ring.rotation.z = docking.spin
	guides.visible = docking.cleared


## Moves the camera with the ship and returns true if the ship hit a rock.
func advance(flight: Flight, previous: Vector3, delta: float) -> bool:
	var bank := Basis(flight.forward(), flight.stick.x * 0.12)
	camera.transform = Transform3D(bank * flight.basis, flight.position)
	_sky.position = flight.position
	_update_dust(flight)
	_check_ring(previous, flight.position)

	var hit := false
	for i in rocks.size():
		var rock := rocks[i]
		rock.rotate(_spins[i].normalized(), _spins[i].length() * delta)
		var size := rock.scale.x
		var offset := rock.position - flight.position
		var wrapped := Vector3(wrapf(offset.x, -FIELD, FIELD), wrapf(offset.y, -FIELD, FIELD), wrapf(offset.z, -FIELD, FIELD))
		if not wrapped.is_equal_approx(offset):
			rock.position = flight.position + wrapped
		rock.visible = not _near_station(rock.position, size)
		if not rock.visible:
			continue
		var reach := size * 0.95 + 2.0
		if wrapped.length_squared() < reach * reach:
			var normal := -wrapped.normalized()
			flight.position = rock.position + normal * reach
			flight.bounce(normal)
			hit = true
	return hit


func _check_ring(from: Vector3, to: Vector3) -> void:
	var ring := rings[next_ring]
	var axis := ring.basis.y.normalized()
	var a := (from - ring.position).dot(axis)
	var b := (to - ring.position).dot(axis)
	if a == b or signf(a) == signf(b):
		return
	var crossing := from.lerp(to, a / (a - b))
	if crossing.distance_to(ring.position) <= RING_RADIUS:
		next_ring += 1
		if next_ring == rings.size():
			next_ring = 0
			laps += 1
		_color_rings()


func _update_dust(flight: Flight) -> void:
	var speed := flight.velocity.length()
	var dir := flight.velocity / speed if speed > 0.5 else flight.forward()
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var look := Basis.looking_at(dir, up)
	var stretch := look * Basis.from_scale(Vector3(1.0, 1.0, 0.3 + speed * 0.035))
	for i in _dust_pos.size():
		var o := _dust_pos[i] - flight.position
		o = Vector3(wrapf(o.x, -DUST, DUST), wrapf(o.y, -DUST, DUST), wrapf(o.z, -DUST, DUST))
		_dust_pos[i] = flight.position + o
		_dust.set_instance_transform(i, Transform3D(stretch, _dust_pos[i]))
