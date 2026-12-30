## The 3D world seen through the window: stars, dust, asteroids and the stations.
class_name Space
extends Node3D

const SEEN := 300000.0     ## stations and gates further off than this are not drawn
const FIELD := 700.0        ## asteroids wrap around the ship inside a cube this far each way
const DUST := 90.0
const ROCKS := 140
const DUST_COUNT := 350

var camera := Camera3D.new()
var rocks: Array[MeshInstance3D] = []
var docking: Docking
var cruise := Cruise.new()
var station := StationView.new()
var bulk: Array[Node3D] = []    ## the station as something that stops shots and pirates
var ships: Array[Node3D] = []   ## the same for each of the station's ships
var sky := Sky3D.new()
var _picket := Node3D.new()      ## everything that is Picket Rock
var _picket_sign := Label3D.new()
var _named := ""                  ## the two names now painted up
var _owner := ""
var gate := Node3D.new()         ## the ring you fly through to another system
var _sun := DirectionalLight3D.new()
var _dust_view := MultiMeshInstance3D.new()

var _dust := MultiMesh.new()
var _dust_pos := PackedVector3Array()
var _spins: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	# Same width of view on every phone, so turning feels the same.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 68.0
	camera.far = 12000.0
	# Far walls and the lamps on them stay apart with the near plane this far out.
	camera.near = 0.5
	add_child(camera)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#46507a")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun.rotation = Vector3(-0.6, 0.8, 0.0)
	_sun.light_color = Color("#ffe3b8")
	_sun.light_energy = 1.3
	add_child(_sun)
	env.sky = sky.build(Basis.from_euler(_sun.rotation).z)
	if docking == null:
		docking = Docking.new()
	add_child(_picket)

	_build_dust()
	_build_rocks()
	_build_station()
	_build_picket()
	_build_gate()


## A great ring with lamps round it and a pale film across the middle.
func _build_gate() -> void:
	add_child(gate)
	var ring := TorusMesh.new()
	ring.inner_radius = 80.0
	ring.outer_radius = 100.0
	ring.rings = 24
	ring.ring_segments = 6
	_instance(ring, _rock_material(Color("#8c93a8"), 32), gate).rotation.x = PI / 2.0
	for i in 16:
		var lamp := BoxMesh.new()
		lamp.size = Vector3(9, 9, 24)
		var spot := Vector3(cos(TAU * i / 16.0), sin(TAU * i / 16.0), 0) * 92.0
		_instance(lamp, _flat(Color("#58d6ff") if i % 2 else Color("#ffb340")), gate).position = spot
		if i % 4 == 0:
			Glow.add(gate, Color(0.3, 0.8, 1.0, 0.8), 60.0, spot)
	var film := CylinderMesh.new()
	film.top_radius = 79.0
	film.bottom_radius = 79.0
	film.height = 0.5
	film.radial_segments = 24
	var glass := _flat(Color(0.35, 0.7, 1.0, 0.22))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instance(film, glass, gate).rotation.x = PI / 2.0


## Makes the view that of another system.
func dress(look: Dictionary, owner: String) -> void:
	sky.dress(look)
	_sun.light_color = (look.sun as Color).lerp(Color.WHITE, 0.2)
	_picket_sign.text = look.outpost
	_named = ""
	_owner = owner
	station.rename("%s STATION" % look.station, owner)


## A rough little mining outpost: a rock with a landing deck, huts and lamps.
func _build_picket() -> void:
	var at := Vector3.ZERO
	var rock := _instance(_rock_mesh(), _rock_material(Color("#8a6a55"), 32), _picket)
	rock.position = at + Vector3(0, -Docking.PICKET_ROCK - 8.0, 0)
	rock.scale = Vector3.ONE * Docking.PICKET_ROCK
	var metal := _rock_material(Color("#8c93a8"), 32)
	var dark := _rock_material(Color("#4a5068"), 32)
	var block := func(size: Vector3, pos: Vector3, material: Material) -> void:
		var mesh := BoxMesh.new()
		mesh.size = size
		_instance(mesh, material, _picket).position = at + pos
	block.call(Vector3(44, 14, 56), Vector3(0, -9, 0), dark)
	block.call(Vector3(30, 1, 40), Vector3(0, -1.5, 0), metal)
	# Huts, a gantry and a drill tower, tall enough to see over the console from the pad.
	block.call(Vector3(30, 40, 20), Vector3(-44, 14, -80), metal)
	block.call(Vector3(40, 28, 22), Vector3(30, 8, -95), dark)
	for x in [-26.0, 26.0]:
		block.call(Vector3(4, 58, 4), Vector3(x, 22, -55), metal)
	block.call(Vector3(58, 6, 4), Vector3(0, 48, -55), dark)
	block.call(Vector3(6, 84, 6), Vector3(52, 30, -70), metal)
	for y in [4.0, 16.0, 28.0]:
		for x in [-52.0, -44.0, -36.0]:
			block.call(Vector3(4, 4, 1), Vector3(x, y, -69.5), _flat(Color("#ffd27a")))
	for x in [18.0, 30.0, 42.0]:
		block.call(Vector3(6, 3, 1), Vector3(x, 14, -83.5), _flat(Color("#ffd27a")))
	for x in [-26.0, -13.0, 0.0, 13.0, 26.0]:
		block.call(Vector3(2, 2, 1), Vector3(x, 44, -52.5), _flat(Color("#ffb340")))
	var sign := _picket_sign
	sign.text = "PICKET ROCK"
	sign.font_size = 64
	sign.pixel_size = 0.1
	sign.modulate = Color("#aae1ff")
	sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign.position = at + Vector3(0, 48, -52)
	_picket.add_child(sign)
	block.call(Vector3(4, 4, 4), Vector3(52, 74, -70), _flat(Color("#ffb340")))
	Glow.add(_picket, Color(1.0, 0.65, 0.2, 0.9), 70.0, at + Vector3(52, 74, -70))
	for x in [-14.0, 14.0]:
		for z in [-18.0, 0.0, 18.0]:
			block.call(Vector3(1.4, 1.4, 1.4), Vector3(x, -0.5, z), _flat(Color("#58d6ff")))
	for spot in [Vector3(-30, 6, -40.5), Vector3(14, 1, -51.5), Vector3(26, 1, -51.5)]:
		block.call(Vector3(5, 3, 1), spot, _flat(Color("#ffd27a")))
	Glow.add(_picket, Color(0.3, 0.8, 1.0, 0.5), 34.0, at + Vector3(0, -2, 0))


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


func _build_dust() -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.12, 0.12, 1.0)
	_dust.transform_format = MultiMesh.TRANSFORM_3D
	_dust.mesh = streak
	_dust.instance_count = DUST_COUNT
	for i in DUST_COUNT:
		_dust_pos.append(Vector3(_rng.randf_range(-DUST, DUST), _rng.randf_range(-DUST, DUST), _rng.randf_range(-DUST, DUST)))
	_dust_view.multimesh = _dust
	_dust_view.material_override = _flat(Color("#7f8bc0"))
	_dust_view.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	add_child(_dust_view)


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
		# Keep the start area clear.
		while true:
			rock.position = Vector3(_rng.randf_range(-FIELD, FIELD), _rng.randf_range(-FIELD, FIELD), _rng.randf_range(-FIELD, FIELD))
			if rock.position.length() > 120.0 + size:
				break
		rocks.append(rock)
		_spins.append(_random_dir() * _rng.randf_range(0.02, 0.2))


func _build_station() -> void:
	add_child(station)
	station.setup(docking)
	# Big round stand-ins: cheap for shots and pirates to test against.
	for part in [[Docking.HULL_AT, Docking.HULL_RADIUS], [Docking.POD_AT, Docking.POD]]:
		var ball := Node3D.new()
		add_child(ball)
		ball.position = docking.mouth() + part[0]
		ball.scale = Vector3.ONE * part[1]
		bulk.append(ball)
	for ship in docking.traffic.ships:
		var ball := Node3D.new()
		add_child(ball)
		ball.scale = Vector3.ONE * Traffic.RADIUS[ship.kind]
		ships.append(ball)


## Rocks that would sit in the station or its way in are taken out of the game.
func _near_station(at: Vector3, size: float) -> bool:
	var local := at - docking.mouth()
	if local.distance_to(Docking.HULL_AT) < Docking.HULL_RADIUS + 130.0 + size:
		return true
	# Nor among the shaft, the ring and the vanes behind.
	if local.z > Docking.HALL_END and local.z < 1600.0 + size and Vector2(local.x, local.y).length() < Docking.RING_RADIUS + 90.0 + size:
		return true
	for name: String in docking.system.gates():
		if at.distance_to(docking.system.local(name)) < 220.0 + size:
			return true
	if at.distance_to(docking.picket()) < 150.0 + size:
		return true
	var close := Geometry3D.get_closest_point_to_segment(at, docking.mouth(), docking.mouth() + Vector3(0, 0, -300))
	return at.distance_to(close) < 100.0 + size


## Only the nearest station and outpost are there to see: they wear their own names.
func _name_stations() -> void:
	var names := docking.host + docking.rock
	if names == _named or not Economy.PORT_NAMES.has(docking.host):
		return
	_named = names
	station.rename(Economy.PORT_NAMES[docking.host], _owner)
	_picket_sign.text = Economy.PORT_NAMES[docking.rock]


## Puts the stations where they now are.
func place() -> void:
	var system := docking.system
	_picket.position = docking.picket()
	_name_stations()
	# Only one gate is ever near enough to see: the nearest.
	var nearest := INF
	for name: String in system.gates():
		var at := system.local(name)
		if at.distance_to(camera.position) < nearest:
			nearest = at.distance_to(camera.position)
			gate.position = at
	gate.visible = nearest < SEEN
	_picket.visible = not system.wild and docking.picket().distance_to(camera.position) < SEEN
	station.visible = not system.wild and docking.mouth().distance_to(camera.position) < SEEN
	for ship in ships:
		ship.visible = station.visible
	# The ring turns to face whoever is coming.
	var off := camera.position - gate.position
	if off.length() > 250.0 and absf(off.normalized().y) < 0.99:
		gate.basis = Basis.looking_at(off.normalized())
	station.position = docking.mouth()
	var parts := [Docking.HULL_AT, Docking.POD_AT]
	for i in bulk.size():
		bulk[i].position = docking.mouth() + parts[i]
	for i in mini(ships.size(), docking.traffic.ships.size()):
		ships[i].position = docking.mouth() + docking.traffic.ships[i].position


## Positions are now measured from somewhere else. The loose rocks and dust come along.
func shift(by: Vector3) -> void:
	for rock in rocks:
		rock.position += by
	for i in _dust_pos.size():
		_dust_pos[i] += by
	place()


## Everything that stops pirates and shots.
func obstacles() -> Array[Node3D]:
	# The station's ships are not here: shots hit them in Combat, as ships that can be hurt.
	var out: Array[Node3D] = bulk.duplicate()
	for rock in rocks:
		if rock.visible:
			out.append(rock)
	return out


## Moves the camera with the ship and returns true if the ship hit a rock.
func advance(flight: Flight, delta: float) -> bool:
	var bank := Basis(flight.forward(), flight.stick.x * 0.12)
	camera.transform = Transform3D(bank * flight.basis, flight.position)
	place()
	sky.look_from(flight.position, docking.system)
	# The light comes from where the sun really is.
	var sunward := docking.system.local("sun") - flight.position
	if absf(sunward.normalized().y) < 0.99:
		_sun.basis = Basis.looking_at(-sunward.normalized())
	# No space dust indoors.
	_dust_view.visible = not Docking.within_hangar(flight.position - docking.mouth())
	_update_dust(flight, delta)

	var hit := false
	for i in rocks.size():
		var rock := rocks[i]
		rock.rotate(_spins[i].normalized(), _spins[i].length() * delta)
		var size := rock.scale.x
		var offset := rock.position - flight.position
		var wrapped := Vector3(wrapf(offset.x, -FIELD, FIELD), wrapf(offset.y, -FIELD, FIELD), wrapf(offset.z, -FIELD, FIELD))
		if not wrapped.is_equal_approx(offset):
			rock.position = flight.position + wrapped
		# At cruise speed the rocks would only flicker past.
		rock.visible = not cruise.cruising() and not _near_station(rock.position, size)
		if not rock.visible:
			continue
		var reach := size * 0.95 + 2.0
		if wrapped.length_squared() < reach * reach:
			var normal := -wrapped.normalized()
			flight.position = rock.position + normal * reach
			flight.bounce(normal)
			hit = true
	return hit


func _update_dust(flight: Flight, delta: float) -> void:
	var speed := flight.velocity.length()
	var dir := flight.velocity / speed if speed > 0.5 else flight.forward()
	# In cruise the dust streams past no faster than the eye can follow.
	var carried := dir * maxf(speed - 320.0, 0.0) * delta if cruise.cruising() else Vector3.ZERO
	speed = minf(speed, 300.0)
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var look := Basis.looking_at(dir, up)
	var stretch := look * Basis.from_scale(Vector3(1.0, 1.0, 0.3 + speed * 0.035))
	for i in _dust_pos.size():
		var o := _dust_pos[i] + carried - flight.position
		o = Vector3(wrapf(o.x, -DUST, DUST), wrapf(o.y, -DUST, DUST), wrapf(o.z, -DUST, DUST))
		_dust_pos[i] = flight.position + o
		_dust.set_instance_transform(i, Transform3D(stretch, _dust_pos[i]))
