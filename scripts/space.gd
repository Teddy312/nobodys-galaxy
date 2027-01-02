## The 3D world seen through the window: stars, dust, asteroids and the stations.
class_name Space
extends Node3D

const SEEN := 300000.0     ## stations and gates further off than this are not drawn
const GROUND_AT := 25000.0  ## below this the ground is built; above, the sky paints the world
const FIELD := 700.0        ## asteroids wrap around the ship inside a cube this far each way
const DUST := 90.0
const ROCKS := 140
const DUST_COUNT := 350

var camera := Camera3D.new()
var rocks: Array[MeshInstance3D] = []
var docking: Docking
var cruise := Cruise.new()
var station := StationView.new()
var landfall := Landfall.new()
var ground := Ground.new()
var eye := Vector3.ZERO         ## where the camera is, in the ship's measurements
var into := Basis.IDENTITY      ## from the system's directions into the scene's
var bulk: Array[Node3D] = []    ## the station as something that stops shots and pirates
var ships: Array[Node3D] = []   ## the same for each of the station's ships
var sky := Sky3D.new()
var pulse := 0.0               ## how full on a pulsar's beam is lighting the ship, 0 to 1
var _belt := Belt.new()
var _ring := RingRocks.new()
var mining := Mining.new()
var _picket := Node3D.new()      ## everything that is Picket Rock
var _picket_sign := Label3D.new()
var _outpost_view: Node3D
var _outpost_design: Port
var _named := ""                  ## the two names now painted up
var _owner := ""
var gate := Node3D.new()         ## the ring you fly through to another system
var _sun := DirectionalLight3D.new()
var _env := Environment.new()
var _underfoot := ""            ## the world whose ground is built
var _dust_view := MultiMeshInstance3D.new()

var _dust := MultiMesh.new()
var _dust_pos := PackedVector3Array()
var _spins: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


var _pods := {}               ## site name -> its model


func _ready() -> void:
	_rng.seed = 7
	# Same width of view on every phone, so turning feels the same.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 68.0
	camera.far = 12000.0
	# Far walls and the lamps on them stay apart with the near plane this far out.
	camera.near = 0.5
	add_child(camera)

	var env := _env
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#2a3152")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun.rotation = Vector3(-0.6, 0.8, 0.0)
	_sun.light_color = Color("#ffe3b8")
	_sun.light_energy = 1.9
	add_child(_sun)
	env.sky = sky.build(Basis.from_euler(_sun.rotation).z)
	if docking == null:
		docking = Docking.new()
	docking.land = landfall
	add_child(_picket)
	ground.visible = false
	add_child(ground)

	add_child(_belt)
	add_child(mining)
	add_child(_ring)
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


## How strong the light is where no sun shines.
func glow(energy: float) -> void:
	_sun.light_energy = energy


## Where a point of the ship's measurements is in the scene. They differ only over
## ground, which is drawn in a frame of its own.
func to_scene(at: Vector3) -> Vector3:
	return camera.position + into * (at - eye)


## The land is about to be worked out anew.
func forget_ground() -> void:
	ground.forget()
	ground.visible = false
	_underfoot = ""


## Whether the world's own ground is what you see.
func on_ground() -> bool:
	return ground.visible


## Makes the view that of another system.
func dress(look: Dictionary, owner: String) -> void:
	sky.dress(look)
	_underfoot = ""
	_sun.light_color = (look.sun as Color).lerp(Color.WHITE, 0.2)
	_sun.light_energy = 0.5 if look.get("kind", "") == "BROWN_DWARF" else 1.9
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
	var sign := _picket_sign
	sign.text = "PICKET ROCK"
	sign.font_size = 64
	sign.pixel_size = 0.06
	sign.modulate = Color("#aae1ff")
	sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign.position = at + Vector3(0, 24, -48)
	_picket.add_child(sign)
	for x in [-14.0, 14.0]:
		for z in [-18.0, 0.0, 18.0]:
			block.call(Vector3(1.4, 1.4, 1.4), Vector3(x, -0.5, z), _flat(Color("#58d6ff")))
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
	# A big round stand-in: cheap for shots and pirates to test against.
	var hull := Node3D.new()
	add_child(hull)
	bulk.append(hull)
	_stand_in()
	for ship in docking.traffic.ships:
		var ball := Node3D.new()
		add_child(ball)
		ball.scale = Vector3.ONE * Traffic.RADIUS[ship.kind]
		ships.append(ball)


## Sizes the stand-in to the body of the station that is here.
func _stand_in() -> void:
	var box := docking.shape().bounds
	var half := box.size / 2.0
	bulk[0].position = docking.mouth() + Vector3(0, 0, box.get_center().z)
	bulk[0].scale = Vector3.ONE * minf(half.x, minf(half.y, half.z)) * 0.8


## Where no rock may sit: round the station and its way in, the gates and the outpost.
## Asked for once a frame, because finding where each of them is costs far more than
## the test does, and there are a lot of rocks.
func _keep_out() -> Dictionary:
	var mouth := docking.mouth()
	var gates := PackedVector3Array()
	for name: String in docking.system.gates():
		gates.append(docking.system.local(name))
	return {"mouth": mouth, "station": docking.shape().bounds.grow(130.0),
		"gates": gates, "picket": docking.picket(),
		"front": docking.system.local("front") if docking.system.sites.has("front") else StarSystem.NOWHERE}


## Rocks that would sit in the station or its way in are taken out of the game.
func _near_station(at: Vector3, size: float, keep: Dictionary) -> bool:
	var mouth: Vector3 = keep.mouth
	if (keep.station as AABB).grow(size).has_point(at - mouth):
		return true
	for gate: Vector3 in keep.gates:
		if at.distance_to(gate) < 220.0 + size:
			return true
	if at.distance_to(keep.picket) < 150.0 + size:
		return true
	if at.distance_to(keep.front) < 1000.0 + size:
		return true
	var close := Geometry3D.get_closest_point_to_segment(at, mouth, mouth + Vector3(0, 0, -300))
	return at.distance_to(close) < 100.0 + size


## Only the nearest station and outpost are there to see: they wear their own names.
func _name_stations() -> void:
	var names := docking.host + docking.rock
	if names == _named or not Economy.PORT_NAMES.has(docking.host):
		return
	_named = names
	station.rename(Economy.PORT_NAMES[docking.host], _owner)
	_picket_sign.text = Economy.PORT_NAMES[docking.rock]


## Sets up the outpost that stands by the deck, when another one comes near.
func _outpost() -> void:
	var design := docking.design(docking.rock)
	if design == _outpost_design:
		return
	_outpost_design = design
	if _outpost_view != null:
		_outpost_view.queue_free()
	_outpost_view = design.node()
	_picket.add_child(_outpost_view)


## Puts the stations where they now are.
func place() -> void:
	var system := docking.system
	_picket.position = docking.picket()
	_outpost()
	_name_stations()
	# Only one gate is ever near enough to see: the nearest.
	var nearest := INF
	for name: String in system.gates():
		var at := system.local(name)
		if at.distance_to(camera.position) < nearest:
			nearest = at.distance_to(camera.position)
			gate.position = at
	gate.visible = nearest < SEEN
	_picket.visible = system.places.has(docking.rock) and system.open(docking.rock) and docking.picket().distance_to(camera.position) < SEEN
	station.visible = not system.wild and docking.mouth().distance_to(camera.position) < SEEN
	for ship in ships:
		ship.visible = station.visible
	# The ring turns to face whoever is coming.
	var off := camera.position - gate.position
	if off.length() > 250.0 and absf(off.normalized().y) < 0.99:
		gate.basis = Basis.looking_at(off.normalized())
	station.position = docking.mouth()
	_stand_in()
	for i in mini(ships.size(), docking.traffic.ships.size()):
		ships[i].position = docking.mouth() + docking.traffic.ships[i].position


## Positions are now measured from somewhere else. The loose rocks and dust come along.
func shift(by: Vector3) -> void:
	for rock in rocks:
		rock.position += by
	for i in _dust_pos.size():
		_dust_pos[i] += by
	_belt.shift(by)
	mining.shift(by)
	place()


## The ship has been dragged this far: the dust goes with it, or it would flicker.
func drag(by: Vector3) -> void:
	for i in _dust_pos.size():
		_dust_pos[i] += by


## Everything that stops pirates and shots.
func obstacles() -> Array[Node3D]:
	# The station's ships are not here: shots hit them in Combat, as ships that can be hurt.
	var out: Array[Node3D] = bulk.duplicate()
	for rock in rocks:
		if rock.visible:
			out.append(rock)
	return out


## Builds and shows the ground when a world is close underneath, and puts the camera
## in it.
func _over_ground(flight: Flight, view: Basis) -> void:
	# Docked, jumped or teleported away: the world is let go of at once.
	if landfall.active() and landfall.stale(docking.system, flight):
		landfall.leave(flight)
	var near := landfall.active() and not cruise.cruising()
	var low := near and landfall.altitude() < (GROUND_AT * 1.1 if ground.visible else GROUND_AT)
	if low and _underfoot != landfall.body:
		_underfoot = landfall.body
		var world: Dictionary = docking.system.places[landfall.body]
		var looks := {"rot": world.get("rot", Basis.IDENTITY), "style": world.get("style", Vector4.ZERO),
			"kind": world.get("look", Worlds.CRATERED), "hue": world.get("hue", 0.0)}
		for name: String in ["soil", "pits", "cracks", "craters"]:
			looks[name] = sky.material.get_shader_parameter(name)
		if world.has("map"):
			looks.map = load("res://art/worlds/%s.png" % world.map)
		ground.begin(landfall.surface, looks)
	ground.visible = low
	var sun := docking.system.local("sun") - flight.position
	if low:
		ground.follow(landfall.fixed, landfall.above_ground(), not ground.ready_to_show)
		var from := landfall.turn * ground.frame
		into = from.inverse()
		var at := ground.within(landfall.fixed)
		camera.transform = Transform3D(into * view, at)
		ground.scatter(at, landfall.above_ground())
		ground.weather(landfall.altitude(), sun.normalized().dot(landfall.up()))
		ground.material.set_shader_parameter("sun_body", (landfall.turn.inverse() * sun).normalized())
		var height := maxf(landfall.above_ground(), 1.0)
		camera.near = clampf(height * 0.15, 0.5, 200.0)
		var horizon := sqrt(2.0 * landfall.surface.radius * (maxf(landfall.altitude(), height) + 100.0))
		camera.far = clampf(horizon * 1.5 + 60000.0, 100000.0, 2.5e6)
	else:
		into = Basis.IDENTITY
		camera.transform = Transform3D(view, flight.position)
		camera.near = 0.5
		camera.far = 12000.0
	eye = flight.position
	sky.material.set_shader_parameter("sky_turn", into.inverse())
	_env.ambient_light_color = Color("#8891b8") if low else Color("#2a3152")
	# Under a sky: thinner the higher you are.
	if near:
		var air := landfall.surface.air()
		var height := maxf(landfall.altitude(), 0.0)
		var thick: float = air.thick * exp(-height / 25000.0)
		sky.air(thick if thick > 0.01 else 0.0, landfall.up(),
			sqrt(maxf(1.0 - pow(landfall.surface.radius / (landfall.surface.radius + height), 2.0), 0.0)),
			air.low, air.high)
	else:
		sky.air(0.0)


## Moves the camera with the ship and returns true if the ship hit a rock.
func advance(flight: Flight, delta: float) -> bool:
	var bank := Basis(flight.forward(), flight.stick.x * 0.12)
	_over_ground(flight, bank * flight.basis)
	place()
	sky.look_from(flight.position, docking.system, landfall.body if ground.visible else "")
	_pulse(flight.position, delta)
	_show_pods(delta)
	# The light comes from where the sun really is.
	var sunward := into * (docking.system.local("sun") - flight.position)
	if absf(sunward.normalized().y) < 0.99:
		_sun.basis = Basis.looking_at(-sunward.normalized())
	# Indoors the light is the hangar's own, from overhead.
	var indoors := docking.shape().within(flight.position - docking.mouth())
	var key := Vector3(-0.45, 0.8, -0.4).normalized() if indoors else sunward.normalized()
	RenderingServer.global_shader_parameter_set("sun_way", key)
	RenderingServer.global_shader_parameter_set("indoors", 1.0 if indoors else 0.0)
	# No space dust indoors.
	_dust_view.visible = not docking.shape().within(flight.position - docking.mouth())
	# Down by a world there is no dust, and no loose rocks.
	if landfall.active():
		_dust_view.visible = false
		_belt.show_around(flight.position, false)
		mining.visible = false
		_ring.show_around(flight.position, {}, 0.0, Color.WHITE)
		for rock in rocks:
			rock.visible = false
		if ground.visible:
			station.visible = false
			_picket.visible = false
			gate.visible = false
			for ship in ships:
				ship.visible = false
			for pod: Node3D in _pods.values():
				pod.visible = false
		return false
	_update_dust(flight, delta)

	var hit := false
	var cruising := cruise.cruising()
	var struck := _belt.show_around(flight.position, not cruising and docking.system.in_belt(flight.position))
	if not struck.is_empty():
		var normal: Vector3 = (flight.position - (struck[0] as Vector3)).normalized()
		flight.position = (struck[0] as Vector3) + normal * (struck[1] as float)
		flight.bounce(normal)
		hit = true
	var ring := {} if cruising else docking.system.ring_at(flight.position)
	var tint := Color.WHITE
	var thick := 0.0
	flight.level_up = Vector3.UP
	if not ring.is_empty():
		var world: Dictionary = docking.system.places[ring.world]
		thick = sky.ring_density(ring.out)
		# Level with the rocks, not with the sky.
		var up: Vector3 = ring.up
		flight.level_up = up if up.y >= 0.0 else -up
		# Brighter than the paint, and dim in the planet's shadow.
		tint = (world.ring as Color).lightened(0.15)
		var sun: Vector3 = docking.system.offset_between("sun", ring.world).normalized()
		var rel: Vector3 = ring.a * ring.u + ring.b * ring.v
		if rel.dot(sun) < 0.0 and (rel - sun * rel.dot(sun)).length() < world.radius:
			tint = tint.darkened(0.8)
	var rock_hit := _ring.show_around(flight.position, ring, thick, tint)
	if not rock_hit.is_empty():
		var normal: Vector3 = (flight.position - (rock_hit[0] as Vector3)).normalized()
		flight.position = (rock_hit[0] as Vector3) + normal * (rock_hit[1] as float)
		flight.bounce(normal)
		hit = true
	var keep := {} if cruising else _keep_out()
	for i in rocks.size():
		var rock := rocks[i]
		rock.rotate(_spins[i].normalized(), _spins[i].length() * delta)
		var size := rock.scale.x
		var offset := rock.position - flight.position
		var wrapped := Vector3(wrapf(offset.x, -FIELD, FIELD), wrapf(offset.y, -FIELD, FIELD), wrapf(offset.z, -FIELD, FIELD))
		if not wrapped.is_equal_approx(offset):
			rock.position = flight.position + wrapped
		# At cruise speed the rocks would only flicker past.
		# Nor round a black hole, whose pull would fling the ship into them.
		rock.visible = not cruising and not docking.system.hole and not _near_station(rock.position, size, keep)
		if not rock.visible:
			continue
		var reach := size * 0.95 + 2.0
		if wrapped.length_squared() < reach * reach:
			var normal := -wrapped.normalized()
			flight.position = rock.position + normal * reach
			flight.bounce(normal)
			hit = true
	return hit


## A pulsar spins, and its beam lights the ship each time it comes round, unless a world
## or the station's walls are in the way.
func _pulse(at: Vector3, delta: float) -> void:
	var beam := sky.spin(delta)
	var system := docking.system
	pulse = 0.0
	if beam <= 0.0 or system.places.get("sun", {}).get("star_kind", "") != "PULSAR" \
			or docking.shape().within(at - docking.mouth()):
		return
	var dir := (system.local("sun") - at).normalized()
	for body: String in system.bodies():
		var to := system.local(body) - at
		var along := to.dot(dir)
		if body != "sun" and along > 0.0 and (to - dir * along).length() < system.radius(body):
			return
	pulse = beam


var queen_dead := false          ## and the nest is cold
var relic_gone := false
var wreck_seed := 0


## The cargo pods adrift, turning slowly, each with a light to find it by.
func _show_pods(delta: float) -> void:
	var sites := docking.system.sites
	for name: String in _pods.keys():
		if not sites.has(name):
			_pods[name].queue_free()
			_pods.erase(name)
	for name: String in sites:
		if WarZone.war_site(name) or name == "belt" or name.begins_with("ring:") or sites[name].has("ground") or name == "tharn":
			continue
		# The queen's heart is part of the nest as drawn.
		if name == "heart":
			continue
		if name == "nest" or name == "silent" or name == "hive":
			_show_tharn(name)
			continue
		if not _pods.has(name):
			var pod := Node3D.new()
			var kit := MeshKit.new()
			kit.box(Vector3.ZERO, Vector3(8, 8, 14), Color("#c8a24a"))
			for end in [-8.0, 8.0]:
				kit.box(Vector3(0, 0, end), Vector3(10, 10, 2), Color("#5a6078"))
			kit.add_to(pod, MeshKit.material())
			Glow.add(pod, Color(1.0, 0.75, 0.25, 0.8), 34.0)
			add_child(pod)
			_pods[name] = pod
		_pods[name].position = docking.system.local(name)
		_pods[name].rotate(Vector3(0.3, 1.0, 0.2).normalized(), delta * 0.6)


## The nest and the wreckage stand still, and are far bigger than any pod.
func _show_tharn(name: String) -> void:
	if not _pods.has(name):
		var node: Node3D = TharnModels.nest() if name == "nest" else \
				(TharnModels.hive() if name == "hive" else TharnModels.wreck(wreck_seed))
		add_child(node)
		_pods[name] = node
	var at := docking.system.local(name)
	if name == "nest":
		at -= Vector3(0, 0, TharnModels.RELIC_OUT)
		for child: Node in _pods[name].get_children():
			# Her lights go out with her.
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is QuadMesh:
				child.visible = not queen_dead
		var relic: Node3D = _pods[name].get_node("Relic")
		relic.visible = not relic_gone
	_pods[name].position = at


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
