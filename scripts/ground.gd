## The land seen from close by: rings of ground round the ship, each twice as coarse
## as the one inside it, cut from the world's own round, with trees, boulders and
## clouds. Drawn in a frame of its own with "up" along +Y.
class_name Ground
extends Node3D

const LEVELS := 8
const BASE := 24.0          ## metres between points of the finest ring, low down
const CLOUDS_AT := 4200.0
const TILE := 900.0         ## trees and boulders come and go in squares of this size

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://scripts/worlds.gdshaderinc"

uniform mat3 frame = mat3(1.0);   // from this patch into the world's own ground
uniform float radius = 6.0e6;
uniform vec3 sun_body = vec3(0.0, 1.0, 0.0);
uniform int kind = 3;
uniform float hue = 0.0;
uniform mat3 rot = mat3(1.0);
uniform vec4 style;
uniform sampler2D map : filter_linear, repeat_enable;
uniform vec3 haze = vec3(0.7, 0.8, 0.9);
uniform float thick = 0.0;
uniform float haze_far = 40000.0;
varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(mod(p, 289.0), vec2(41.3, 289.1))) * 43758.5453); }

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 n = normalize(frame * (at + vec3(0.0, radius, 0.0)));
	vec3 facet = normalize(frame * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (dot(facet, n) < 0.0) { facet = -facet; }
	float light = dot(n, sun_body);
	Look o = ground(kind, n, light, map, rot, style);
	vec3 face = turned(o.color, hue);
	// Patches and fields, too small to see from space.
	float wide = paint(soil, n, 300.0) - 0.5;
	float fine = paint(soil, n, 2400.0) - 0.5;
	face *= 1.0 + wide * 0.55 + fine * 0.35;
	// Squares that stay the same size on the glass from near or far.
	float side = max(5.0, exp2(floor(log2(max(length(VERTEX) * 0.01, 0.01)))));
	face *= 0.9 + 0.2 * floor(hash(floor(at.xz / side)) * 4.0) / 3.0;
	// Steep ground shows bare rock.
	float steep = 1.0 - dot(facet, n);
	if (o.glow == vec3(0.0)) {
		face = mix(face, vec3(dot(face, vec3(0.33))) * vec3(0.9, 0.82, 0.74), smoothstep(0.18, 0.4, steep));
	}
	float day = smoothstep(-0.12, 0.55, dot(facet, sun_body));
	// Slopes turned away from the sun read darker even at noon.
	face = face * (0.13 + 0.89 * day * (0.45 + 0.62 * clamp(dot(facet, sun_body), 0.0, 1.0))) + o.glow;
	float far = 1.0 - exp(-length(VERTEX) / haze_far);
	face = mix(face, haze * smoothstep(-0.1, 0.35, light), clamp(far * thick, 0.0, 0.92));
	ALBEDO = floor(face * 18.0 + 0.5) / 18.0;
}
"""

var surface: Surface
var material := ShaderMaterial.new()
var frame := Basis.IDENTITY          ## the patch's own axes in the world's ground
var ready_to_show := false
var rebuild_ms := 0.0

var _rings: Array[MeshInstance3D] = []
var _keys := []
var _task := -1
var _done := {}
var _want := Basis.IDENTITY
var _tiles := {}
var _clouds: MultiMeshInstance3D
var _tree: ArrayMesh
var _rock: ArrayMesh
var _lit: StandardMaterial3D
var _white := StandardMaterial3D.new()


func _init() -> void:
	var shader := Shader.new()
	shader.code = CODE
	material.shader = shader
	for level in LEVELS:
		var ring := MeshInstance3D.new()
		ring.material_override = material
		ring.custom_aabb = AABB(Vector3(-2.0e6, -2.0e6, -2.0e6), Vector3(4.0e6, 4.0e6, 4.0e6))
		add_child(ring)
		_rings.append(ring)
		_keys.append(null)
	_lit = StandardMaterial3D.new()
	_lit.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_lit.vertex_color_use_as_albedo = true
	_lit.vertex_color_is_srgb = true
	_lit.roughness = 1.0
	_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_white.vertex_color_use_as_albedo = true
	_white.vertex_color_is_srgb = true
	_tree = _spike(5, 8.0, 0.0, 24.0)
	_rock = _spike(5, 1.0, 0.45, 1.0)


## Takes the towns out again, which belong to the world's own record.
func _drop_towns() -> void:
	if surface == null:
		return
	for town: Dictionary in surface.towns:
		if (town.node as Node).get_parent() == self:
			remove_child(town.node)


func forget() -> void:
	_finish_task()
	_drop_towns()
	surface = null
	ready_to_show = false
	_clear()


## Stands the towns on the patch as it now lies.
func _stand_towns() -> void:
	for town: Dictionary in surface.towns:
		var node: Node3D = town.node
		if node.get_parent() == null:
			add_child(node)
		var up: Vector3 = town.dir
		var far: float = surface.radius + town.height
		node.transform = Transform3D(frame.inverse() * (town.frame as Basis),
			within(PackedFloat64Array([up.x * far, up.y * far, up.z * far])))


## A new world underfoot. `look` carries the sky shader's pictures and the world's
## own colours.
func begin(land: Surface, look: Dictionary) -> void:
	_finish_task()
	_drop_towns()
	surface = land
	for key: String in look:
		material.set_shader_parameter(key, look[key])
	material.set_shader_parameter("cloudless", 1.0)
	material.set_shader_parameter("radius", land.radius)
	var air := land.air()
	var low: Color = air.low
	material.set_shader_parameter("haze", Vector3(low.r, low.g, low.b))
	material.set_shader_parameter("thick", air.thick)
	ready_to_show = false
	rebuild_ms = 0.0
	# Each world grows its own sort of tree.
	var sort := absi(hash(land.rot)) % 3 if land.style != Vector4.ZERO else 0
	_tree = [_spike(5, 8.0, 0.0, 24.0), _spike(6, 13.0, 4.0, 15.0), _spike(4, 4.5, 1.0, 40.0)][sort]
	_clear()


func _clear() -> void:
	for level in LEVELS:
		_rings[level].mesh = null
		_keys[level] = null
	for key: Vector2i in _tiles:
		for node: Node in _tiles[key]:
			node.queue_free()
	_tiles = {}
	if _clouds != null:
		_clouds.queue_free()
		_clouds = null


## A patch frame whose +Y is straight up over `n`.
static func frame_at(n: Vector3) -> Basis:
	var east := Vector3.UP.cross(n)
	if east.length() < 0.01:
		east = Vector3.RIGHT.cross(n)
	east = east.normalized()
	return Basis(east, n, east.cross(n).normalized())


## Where a point of the world's ground, `up` from its middle, lies in the patch.
func within(fixed: PackedFloat64Array) -> Vector3:
	var x := frame.x
	var y := frame.y
	var z := frame.z
	return Vector3(fixed[0] * x.x + fixed[1] * x.y + fixed[2] * x.z,
		fixed[0] * y.x + fixed[1] * y.y + fixed[2] * y.z - surface.radius,
		fixed[0] * z.x + fixed[1] * z.y + fixed[2] * z.z)


## The spacing of the finest ring for a ship this high.
static func spacing(height: float) -> float:
	return BASE * pow(2.0, clampi(floori(log(maxf(height, 1.0) / 300.0) / log(2.0)), 0, 6))


## Keeps the ground under a ship at `fixed`, `height` above it. The rings are cut off
## the main thread and all that changed are swapped in together, so no gap shows.
func follow(fixed: PackedFloat64Array, height: float, now := false) -> void:
	if _task >= 0:
		if not now and not WorkerThreadPool.is_task_completed(_task):
			return
		_swap()
	var n := Vector3(fixed[0], fixed[1], fixed[2]).normalized()
	var base := spacing(height)
	var reach := maxf(40000.0, base * 12.0)
	# Too far from the middle of the patch, it is laid out afresh round the ship.
	var fresh := _keys[0] == null or _want.y.angle_to(n) * surface.radius > reach
	if fresh:
		_want = frame_at(n)
	var here := Vector2(n.dot(_want.x), n.dot(_want.z)) / maxf(n.dot(_want.y), 0.5) * surface.radius
	var snaps := []
	for level in LEVELS:
		var c := base * pow(2.0, level)
		snaps.append(Vector2(snappedf(here.x, c * 2.0), snappedf(here.y, c * 2.0)))
	var jobs := []
	for level in LEVELS:
		var key := [_want, base, snaps[level], snaps[level - 1] if level > 0 else Vector2.INF]
		if fresh or _keys[level] != key:
			_keys[level] = key
			jobs.append([level, key])
	if not jobs.is_empty():
		_task = WorkerThreadPool.add_task(_work.bind(jobs))
		if now:
			_swap()


func _work(jobs: Array) -> void:
	var start := Time.get_ticks_usec()
	var meshes := []
	var of: Basis = jobs[0][1][0]
	for job: Array in jobs:
		var key: Array = job[1]
		meshes.append([job[0], _ring(job[0], key[0], key[1], key[2], key[3])])
	_done = {"frame": of, "meshes": meshes}
	if ready_to_show:
		rebuild_ms = maxf(rebuild_ms, (Time.get_ticks_usec() - start) / 1000.0)


func _swap() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _done.frame != frame or not ready_to_show:
		frame = _done.frame
		material.set_shader_parameter("frame", frame)
		for key: Vector2i in _tiles:
			for node: Node in _tiles[key]:
				node.queue_free()
		_tiles = {}
		_cloud_over()
		_stand_towns()
	for d: Array in _done.meshes:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d[1])
		_rings[d[0]].mesh = mesh
	_done = {}
	ready_to_show = true


func _finish_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_done = {}


func _exit_tree() -> void:
	_finish_task()


## A point of the patch: `x` and `z` along the ground from its middle, at its height.
func _point(of: Basis, x: float, z: float, lift := NAN) -> Vector3:
	var R := surface.radius
	var a := x / R
	var b := z / R
	var length := sqrt(1.0 + a * a + b * b)
	var up := R + (surface.height((of.x * a + of.y + of.z * b) / length) if is_nan(lift) else lift)
	return Vector3(a / length * up, up / length - R, b / length * up)


func _ring(level: int, of: Basis, base: float, snap: Vector2, inner: Vector2) -> Array:
	var c := base * pow(2.0, level)
	var points := PackedVector3Array()
	points.resize(33 * 33)
	for iz in 33:
		for ix in 33:
			points[iz * 33 + ix] = _point(of, snap.x + (ix - 16) * c, snap.y + (iz - 16) * c)
	# The outside edge has twice as many points as the next ring's squares, so the
	# ones in between are put on the straight line, and the two rings meet exactly.
	if level < LEVELS - 1:
		for i in range(1, 32, 2):
			for edge: Array in [[i, 1], [32 * 33 + i, 1], [i * 33, 33], [i * 33 + 32, 33]]:
				var k: int = edge[0]
				var step: int = edge[1]
				points[k] = (points[k - step] + points[k + step]) / 2.0
	# The squares the ring inside already covers: 16 by 16 of this ring's.
	var hole_x := 1000
	var hole_z := 1000
	if level > 0:
		hole_x = roundi((inner.x - snap.x) / c) + 8
		hole_z = roundi((inner.y - snap.y) / c) + 8
	var v := PackedVector3Array()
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
				for w: Vector3 in [p, q, r]:
					v.append(w)
					norms.append(n)
	# A skirt round the outside, so no gap shows against the next ring.
	var drop := Vector3(0, c * 2.0, 0)
	for i in 32:
		for edge: Array in [[i, i + 1], [32 * 33 + i, 32 * 33 + i + 1], [i * 33, (i + 1) * 33], [i * 33 + 32, (i + 1) * 33 + 32]]:
			var a := points[edge[0]]
			var b := points[edge[1]]
			for w: Vector3 in [a, b, b - drop, a, b - drop, a - drop]:
				v.append(w)
				norms.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = norms
	return arrays


## A flat-sided cone or post.
static func _spike(sides: int, bottom: float, top: float, tall: float) -> ArrayMesh:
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


func _many(mesh: Mesh, places: Array, colours: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		mm.set_instance_color(i, colours[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _lit
	add_child(node)
	return node


func _cloud_over() -> void:
	if _clouds != null:
		_clouds.queue_free()
		_clouds = null
	if not surface.cloudy():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(frame.y.snapped(Vector3.ONE * 0.01))
	var places := []
	var colours := []
	var style := surface.style
	for i in int(180 * clampf(1.0 + style.y, 0.15, 1.7)):
		var mid := Vector2(rng.randf_range(-90000, 90000), rng.randf_range(-90000, 90000))
		for k in 6:
			var s := rng.randf_range(250.0, 650.0)
			var p := mid + Vector2(rng.randf_range(-900, 900), rng.randf_range(-700, 700))
			places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * (0.2 + absf(style.x) * 5.0), s)),
				_point(frame, p.x, p.y, CLOUDS_AT * (1.0 + style.x * 7.0))))
			colours.append(Color("#f4f7fb").darkened(rng.randf() * 0.12))
	_clouds = _many(_spike(6, 1.0, 0.4, 1.0), places, colours)
	_clouds.material_override = _white


## The haze thins as you climb out of it, and the clouds darken with the evening.
func weather(altitude: float, sun_height: float) -> void:
	var air: float = surface.air().thick
	material.set_shader_parameter("thick", air * exp(-maxf(altitude - 3000.0, 0.0) / 9000.0))
	material.set_shader_parameter("haze_far", 45000.0 + maxf(altitude, 0.0) * 3.0)
	var day := 0.12 + 0.88 * smoothstep(-0.15, 0.35, sun_height)
	_white.albedo_color = Color(day, day, day)


## Trees and boulders stand only in the squares near a ship that is low down, one new
## square a time.
func scatter(at: Vector3, height: float) -> void:
	var here := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	var low := height < 2500.0 and ready_to_show
	for key: Vector2i in _tiles.keys():
		if not low or maxi(absi(key.x - here.x), absi(key.y - here.y)) > 3:
			for node: Node in _tiles[key]:
				node.queue_free()
			_tiles.erase(key)
	if not low:
		return
	for ring in 4:
		for i in range(-ring, ring + 1):
			for k in range(-ring, ring + 1):
				var key := here + Vector2i(i, k)
				if not _tiles.has(key):
					_tiles[key] = _tile(key)
					return


func _tile(key: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var trees := []
	var greens := []
	var rocks := []
	var greys := []
	var R := surface.radius
	for i in 120:
		var x := (key.x + rng.randf()) * TILE
		var z := (key.y + rng.randf()) * TILE
		var n := (frame.x * (x / R) + frame.y + frame.z * (z / R)).normalized()
		if surface.shore(n) <= 0.004 or surface.built_up(n):
			continue
		var at := _point(frame, x, z)
		if i < 90 and surface.wooded(n):
			var s := rng.randf_range(0.7, 1.5)
			trees.append(Transform3D(Basis.from_scale(Vector3(s, s, s)), at - Vector3(0, 2, 0)))
			var leaf := Color("#24552e").lerp(Color("#3f7436"), rng.randf())
			leaf.h = fposmod(leaf.h + surface.style.z, 1.0)
			greens.append(leaf)
		elif i >= 90:
			var s := rng.randf_range(2.0, 7.0) * (3.5 if rng.randf() < 0.07 else 1.0)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.5, 1.2), s))
			rocks.append(Transform3D(basis, at - Vector3(0, s * 0.25, 0)))
			greys.append(_boulder().darkened(rng.randf() * 0.35))
	var out := []
	if not trees.is_empty():
		out.append(_many(_tree, trees, greens))
	if not rocks.is_empty():
		out.append(_many(_rock, rocks, greys))
	return out


func _boulder() -> Color:
	var stone := _bare()
	stone.h = fposmod(stone.h + surface.style.z * 0.15, 1.0)
	return stone


func _bare() -> Color:
	match surface.kind:
		Worlds.DESERT, 102: return Color("#b05a36")
		Worlds.ICE, Worlds.ICE_MOON: return Color("#c4ddf0")
		Worlds.LAVA, Worlds.SHATTERED: return Color("#4a3a38")
		Worlds.VOLCANIC: return Color("#b09a48")
		Worlds.TOXIC, 103, 107: return Color("#8a8440")
		Worlds.NIGHTGLOW: return Color("#39405e")
	return Color("#8c8884")
