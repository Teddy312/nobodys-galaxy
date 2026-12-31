## One world to fly over: ground that is rebuilt around the ship, trees, clouds,
## a city, an outpost and a wreck.
extends Node3D

const Mandate := preload("res://scripts/models/mandate.gd")
const Clans := preload("res://scripts/models/clans.gd")

const BASE := 24.0          ## metres between points of the finest ring
const LEVELS := 6           ## each ring twice as coarse as the one inside it
const CURVE := 1.0 / 600000.0
const HORIZON := Color("#c9d3da")
const CITY := Vector3(0, 40, -6000)
const OUTPOST := Vector3(5200, 90, -2600)
const WRECK := Vector3(-4600, 60, -3400)
const TILE := 800.0         ## trees come and go in squares of this size

const TERRAIN := """
shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform vec3 sun_way;
uniform float curve = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 d = at.xz - CAMERA_POSITION_WORLD.xz;
	VERTEX.y -= dot(d, d) * curve;
}

float hash(vec2 p) { return fract(sin(dot(mod(p, 289.0), vec2(41.3, 289.1))) * 43758.5453); }

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (wn.y < 0.0) { wn = -wn; }
	vec3 light = vec3(0.66, 0.70, 0.84) + vec3(0.62, 0.57, 0.46) * max(dot(wn, normalize(sun_way)), 0.0);
	float side = max(6.0, exp2(floor(log2(max(length(VERTEX) * 0.008, 0.01)))));
	float speck = 0.93 + 0.14 * floor(hash(floor(at.xz / side)) * 4.0) / 3.0;
	vec3 c = floor(COLOR.rgb * light * speck * 24.0 + 0.5) / 24.0;
	ALBEDO = linear(clamp(c, 0.0, 1.0));
}
"""

var noise := FastNoiseLite.new()
var ridge := FastNoiseLite.new()
var rebuild_ms := 0.0       ## the longest the ground has taken to rebuild

var _rings: Array[MeshInstance3D] = []
var _keys := []
var _task := -1
var _done := []
var _tiles := {}
var _tree: ArrayMesh
var _plant: StandardMaterial3D


func _init() -> void:
	noise.seed = 7
	noise.frequency = 1.0
	noise.fractal_octaves = 4
	ridge.seed = 21
	ridge.frequency = 1.0
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 3


func build() -> void:
	var sh := Shader.new()
	sh.code = TERRAIN
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("curve", CURVE)
	for level in LEVELS:
		var mi := MeshInstance3D.new()
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-1e6, -1e4, -1e6), Vector3(2e6, 2e4, 2e6))
		add_child(mi)
		_rings.append(mi)
		_keys.append(null)
	_plant = _flat()
	_tree = _spike(5, 9.0, 0.0, 26.0)
	_clouds()
	_city()
	_outpost()
	_wreck()


# ------------------------------------------------------------- shape of the land

func _n2(x: float, z: float, scale: float) -> float:
	return noise.get_noise_2d(x / scale, z / scale)


func _wild(x: float, z: float) -> float:
	var h := _n2(x, z, 2600.0) * 520.0 + 30.0
	h += maxf(0.0, ridge.get_noise_2d(x / 3800.0 + 4.0, z / 3800.0)) * 900.0 * smoothstep(-0.05, 0.3, _n2(x + 9000.0, z, 5000.0))
	return h + _n2(x, z, 260.0) * 22.0


func _level(h: float, x: float, z: float, mid: Vector3, radius: float) -> float:
	var d := Vector2(x - mid.x, z - mid.z).length()
	if d >= radius * 1.6:
		return h
	return lerpf(mid.y, h, smoothstep(radius, radius * 1.6, d))


func height(x: float, z: float) -> float:
	var h := _wild(x, z)
	h = _level(h, x, z, CITY, 1100.0)
	h = _level(h, x, z, OUTPOST, 380.0)
	return _level(h, x, z, WRECK, 300.0)


func _colour(p: Vector3, slope: float) -> Color:
	if p.y <= 5.0:
		return Color("#2d6aa0") if _n2(p.x, p.z, 500.0) < 0.12 else Color("#3476ad")
	if Vector2(p.x - WRECK.x, p.z - WRECK.z).length() < 190.0:
		return Color("#4a3a30")
	if p.y < 16.0:
		return Color("#cdbb86")
	if slope > 0.45:
		return Color("#7c6f63")
	if p.y > 620.0:
		return Color("#e8eef4")
	if p.y > 390.0:
		return Color("#817565")
	if _n2(p.x + 500.0, p.z, 700.0) > 0.12:
		return Color("#35703c")
	return Color("#6da34a") if _n2(p.x, p.z - 800.0, 420.0) < 0.05 else Color("#8cab4e")


# ------------------------------------------------------------- ground rings

## Keeps the ground under the ship. The work is done off the main thread and all
## the rings that changed are swapped in together, so no gap ever shows.
func follow(at: Vector3, now := false) -> void:
	if _task >= 0:
		if not now and not WorkerThreadPool.is_task_completed(_task):
			return
		_swap()
	var snaps := []
	for level in LEVELS:
		var c := BASE * pow(2.0, level)
		snaps.append(Vector2(snappedf(at.x, c * 2.0), snappedf(at.z, c * 2.0)))
	var jobs := []
	for level in LEVELS:
		var key := [snaps[level], snaps[level - 1] if level > 0 else Vector2.INF]
		if _keys[level] != key:
			_keys[level] = key
			jobs.append([level, key[0], key[1]])
	if not jobs.is_empty():
		_task = WorkerThreadPool.add_task(_work.bind(jobs))
		if now:
			_swap()
	_plant_around(at, 100 if now else 1)


func _swap() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for d: Array in _done:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d[1])
		_rings[d[0]].mesh = mesh
	_done = []


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func _work(jobs: Array) -> void:
	var start := Time.get_ticks_usec()
	var out := []
	for j: Array in jobs:
		out.append([j[0], _ring(j[0], j[1], j[2])])
	_done = out
	# The first build, of every ring at once, does not count.
	if jobs.size() < LEVELS:
		rebuild_ms = maxf(rebuild_ms, (Time.get_ticks_usec() - start) / 1000.0)


func _ring(level: int, snap: Vector2, inner: Vector2) -> Array:
	var c := BASE * pow(2.0, level)
	var points := PackedVector3Array()
	points.resize(33 * 33)
	for iz in 33:
		for ix in 33:
			var x := snap.x + (ix - 16) * c
			var z := snap.y + (iz - 16) * c
			points[iz * 33 + ix] = Vector3(x, maxf(height(x, z), 0.0), z)
	# The outside edge has twice as many points as the next ring's squares, so the
	# ones in between are put on the straight line, and the two rings meet exactly.
	if level < LEVELS - 1:
		for i in range(1, 32, 2):
			for edge: Array in [[i, 1], [32 * 33 + i, 1], [i * 33, 33], [i * 33 + 32, 33]]:
				var k: int = edge[0]
				var step: int = edge[1]
				points[k].y = (points[k - step].y + points[k + step].y) / 2.0
	# The squares the ring inside already covers: 16 by 16 of this ring's.
	var hole_x := 1000
	var hole_z := 1000
	if level > 0:
		hole_x = roundi((inner.x - snap.x) / c) + 16 - 8
		hole_z = roundi((inner.y - snap.y) / c) + 16 - 8
	var v := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	for iz in 32:
		for ix in 32:
			if ix >= hole_x and ix < hole_x + 16 and iz >= hole_z and iz < hole_z + 16:
				continue
			var a := points[iz * 33 + ix]
			var b := points[iz * 33 + ix + 1]
			var d := points[(iz + 1) * 33 + ix + 1]
			var e := points[(iz + 1) * 33 + ix]
			var tris := [a, b, d, a, d, e] if (ix + iz) % 2 == 0 else [a, b, e, b, d, e]
			for t in 2:
				var p: Vector3 = tris[t * 3]
				var q: Vector3 = tris[t * 3 + 1]
				var r: Vector3 = tris[t * 3 + 2]
				var n := (q - p).cross(r - p).normalized()
				if n.y < 0.0:
					n = -n
				var col := _colour((p + q + r) / 3.0, 1.0 - n.y)
				for w: Vector3 in [p, q, r]:
					v.append(w)
					cols.append(col)
					norms.append(n)
	# A skirt round the outside, so no gap shows against the next ring.
	var drop := Vector3(0, c * 3.0, 0)
	for i in 32:
		for edge: Array in [[i, i + 1], [32 * 33 + i, 32 * 33 + i + 1], [i * 33, (i + 1) * 33], [i * 33 + 32, (i + 1) * 33 + 32]]:
			var a := points[edge[0]]
			var b := points[edge[1]]
			var col := _colour((a + b) / 2.0, 0.0)
			for w: Vector3 in [a, b, b - drop, a, b - drop, a - drop]:
				v.append(w)
				cols.append(col)
				norms.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_NORMAL] = norms
	return arrays


# ------------------------------------------------------------- things on it

func _flat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	return m


func _spike(sides: int, bottom: float, top: float, tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in sides:
		var a := TAU * k / sides
		var b := TAU * (k + 1) / sides
		var p := [Vector3(cos(a) * bottom, 0, sin(a) * bottom), Vector3(cos(b) * bottom, 0, sin(b) * bottom),
			Vector3(cos(b) * top, tall, sin(b) * top), Vector3(cos(a) * top, tall, sin(a) * top)]
		var n := Vector3(cos((a + b) / 2.0), bottom / tall * 0.5, sin((a + b) / 2.0)).normalized()
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.add_vertex(p[i])
		if top > 0.0:
			for q: Vector3 in [p[3], p[2], Vector3(0, tall, 0)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(q)
	return st.commit()


func _many(mesh: Mesh, places: Array, colours: Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colours.is_empty()
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		if mm.use_colors:
			mm.set_instance_color(i, colours[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mi


## Trees exist only in the squares near the ship, at most `most` new ones a time.
func _plant_around(at: Vector3, most: int) -> void:
	var here := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	for key: Vector2i in _tiles.keys():
		if maxi(absi(key.x - here.x), absi(key.y - here.y)) > 3:
			if _tiles[key] != null:
				_tiles[key].queue_free()
			_tiles.erase(key)
	var made := 0
	for ring in 4:
		for i in range(-ring, ring + 1):
			for k in range(-ring, ring + 1):
				var key := here + Vector2i(i, k)
				if made >= most or _tiles.has(key):
					continue
				_tiles[key] = _grove(key)
				made += 1


func _grove(key: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var places := []
	var cols := []
	for i in 110:
		var x := (key.x + rng.randf()) * TILE
		var z := (key.y + rng.randf()) * TILE
		if _n2(x + 500.0, z, 700.0) < 0.1:
			continue
		if Vector2(x - CITY.x, z - CITY.z).length() < 1150.0 or Vector2(x - OUTPOST.x, z - OUTPOST.z).length() < 400.0 \
				or Vector2(x - WRECK.x, z - WRECK.z).length() < 250.0:
			continue
		var y := height(x, z)
		if y < 24.0 or y > 370.0:
			continue
		var s := rng.randf_range(0.7, 1.5)
		places.append(Transform3D(Basis.from_scale(Vector3(s, s, s)), Vector3(x, y - 2.0, z)))
		cols.append(Color("#2f6b39").lerp(Color("#4f8f42"), rng.randf()))
	if places.is_empty():
		return null
	return _many(_tree, places, cols, _plant)


func _clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var places := []
	var cols := []
	for i in 90:
		var mid := Vector2(rng.randf_range(-20000, 20000), rng.randf_range(-24000, 16000))
		for k in 7:
			var s := rng.randf_range(90.0, 260.0)
			var p := mid + Vector2(rng.randf_range(-350, 350), rng.randf_range(-250, 250))
			places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.22, s)), Vector3(p.x, 1500.0, p.y)))
			cols.append(Color("#f2f6fb"))
	_many(_spike(6, 1.0, 0.4, 1.0), places, cols, _plant)


## Puts copies of finished models down as one mesh for each kind of surface and one
## batch for each colour of glow, so a whole city costs a handful of draws.
func _merge(stamps: Array) -> void:
	var surfaces := {}
	var mats := {}
	var glows := {}
	for s: Array in stamps:
		_gather(s[0], s[1], surfaces, mats, glows)
	for key: String in surfaces:
		var mi := MeshInstance3D.new()
		mi.mesh = surfaces[key].commit()
		mi.material_override = mats[key]
		add_child(mi)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for mat: Material in glows:
		_many(quad, glows[mat], [], mat)


func _gather(node: Node, xform: Transform3D, surfaces: Dictionary, mats: Dictionary, glows: Dictionary) -> void:
	if node is Node3D:
		xform = xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is QuadMesh:
			if not glows.has(mi.material_override):
				glows[mi.material_override] = []
			glows[mi.material_override].append(xform)
		else:
			var mat := mi.material_override
			var key: String
			if mat is ShaderMaterial:
				key = "hull %s %s" % [mat.get_shader_parameter("panel") != null, mat.get_shader_parameter("glint")]
			else:
				key = "flat %s" % [mat.albedo_texture != null]
			if not surfaces.has(key):
				surfaces[key] = SurfaceTool.new()
				mats[key] = mat
			surfaces[key].append_from(mi.mesh, 0, xform)
	for child in node.get_children():
		_gather(child, xform, surfaces, mats, glows)


func _stamp(model: Node3D, at: Vector3, yaw := 0.0, s := 1.0, tilt := Vector3.ZERO) -> Array:
	var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)).scaled(Vector3(s, s, s))
	return [model, Transform3D(basis, at)]


func _block(kind: int) -> Node3D:
	var m := Mandate.new()
	m.uv_scale = 30.0
	if kind == 0:
		m.tower(Vector3.ZERO, 30, 150, 4)
	elif kind == 1:
		m.tower(Vector3.ZERO, 24, 90, 3)
	elif kind == 2:
		m.hull([[-70, 24, 34, 0], [-55, 34, 44, 0], [70, 34, 44, 0]], [1])
		m.decks(34.5, [14.0, 28.0], -50, 65, 16, 3, 5)
		m.box(Vector3(0, 46, 0), Vector3(30, 5, 100), Mandate.BRASS)
	elif kind == 3:
		m.hull([[-30, 26, 26, 0], [30, 26, 26, 0]], [0])
		m.windows(Vector3(-18, 14, -30), Vector3(18, 14, -30), 8, 2.6, 6, Vector3.FORWARD, Mandate.AMBER)
		m.decks(26.5, [14.0], -25, 25, 7, 2.6, 6)
	else:
		m.tower(Vector3.ZERO, 95, 430, 6)
		m.sun(Vector3(0, 40, -118), 42, Vector3.FORWARD)
		for s in [-1.0, 1.0]:
			m.tower(Vector3(s * 150, 0, 40), 36, 210, 4)
			m.box(Vector3(s * 90, 24, 40), Vector3(90, 48, 70), Mandate.IVORY)
	return m.finish()


func _city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kinds := []
	for k in 5:
		kinds.append(_block(k))
	var stamps := [_stamp(kinds[4], CITY, PI)]
	var gap := 140.0
	var blocks := 5
	for i in range(-blocks, blocks + 1):
		for k in range(-blocks, blocks + 1):
			var far := Vector2(i, k).length() / blocks
			if far > 1.05 or i == 0 or (absi(i) <= 1 and absi(k) <= 1):
				continue
			var kind := 3 if far > 0.7 else (2 if rng.randf() < 0.3 else (0 if rng.randf() < 1.0 - far * 1.4 else 1))
			stamps.append(_stamp(kinds[kind], CITY + Vector3(i * gap, 0, k * gap), 0.0 if rng.randf() < 0.7 else PI / 2.0, rng.randf_range(0.8, 1.15)))
	_merge(stamps)
	for node: Node3D in kinds:
		node.free()
	var road := MeshKit.new()
	var span := blocks * gap + 100.0
	var avenue := Color("#8d877a")
	for i in range(-blocks, blocks + 1):
		road.box(CITY + Vector3((i + 0.5) * gap, 1.0, 0), Vector3(14, 2, span * 2), avenue.darkened(0.2))
		road.box(CITY + Vector3(0, 1.4, (i + 0.5) * gap), Vector3(span * 2, 2, 14), avenue.darkened(0.2))
	road.box(CITY + Vector3(0, 2.5, 0), Vector3(46, 3, span * 2.4), avenue)
	road.add_to(self, MeshKit.material())
	var lamps := []
	for i in range(-12, 13):
		for s in [-27.0, 27.0]:
			lamps.append(Transform3D(Basis.from_scale(Vector3.ONE * 22.0), CITY + Vector3(s, 8, i * gap * 0.5)))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_many(quad, lamps, [], Glow.material(Color(1.0, 0.75, 0.35, 0.7)))


func _outpost() -> void:
	var camp := Clans.new().moon_camp()
	_merge([_stamp(camp, OUTPOST + Vector3(0, 118, 0), 0.6)])
	camp.free()


func _wreck() -> void:
	var ship := Mandate.new().halberd()
	_merge([_stamp(ship, WRECK + Vector3(0, 20, 0), 2.3, 2.1, Vector3(-0.16, 0, 0.5))])
	ship.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bits := MeshKit.new()
	for i in 70:
		var at := WRECK + Vector3(rng.randf_range(-190, 190), 0, rng.randf_range(-170, 170))
		var s := rng.randf_range(3, 13)
		bits.box(Vector3(at.x, height(at.x, at.z) + s * 0.2, at.z), Vector3(s, s * 0.45, s * 1.7),
			[Color("#c6bfae"), Color("#55535a"), Color("#97283a"), Color("#3a3438")][i % 4],
			Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf() * TAU))
	bits.add_to(self, MeshKit.material())
