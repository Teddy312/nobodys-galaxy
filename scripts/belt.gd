## The rocks around the ship while it is in an asteroid belt: flat-faced, with their
## light baked in. They wrap round the ship, so the belt never runs out.
class_name Belt
extends Node3D

const REACH := 1800.0       ## rocks wrap around the ship inside a cube this far each way
const EACH := 90            ## of every shape
const SHAPES := 6

var _at: Array[PackedVector3Array] = []
var _sizes: Array[PackedFloat32Array] = []
var _groups: Array[MultiMesh] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for shape in SHAPES:
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = rock(shape, Color("#8d7b6a") if shape < 4 else Color("#6c6f78"))
		group.instance_count = EACH
		var at := PackedVector3Array()
		var sizes := PackedFloat32Array()
		for i in EACH:
			# Thick along the belt's middle, thin above and below.
			at.append(Vector3(rng.randf_range(-REACH, REACH), clampf(rng.randfn() * 320.0, -REACH, REACH),
				rng.randf_range(-REACH, REACH)))
			sizes.append(9.0 + pow(rng.randf(), 5.0) * 110.0)
			group.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
				.scaled(Vector3.ONE * sizes[i]), at[i]))
		var view := MultiMeshInstance3D.new()
		view.multimesh = group
		add_child(view)
		_groups.append(group)
		_at.append(at)
		_sizes.append(sizes)
	visible = false


## Keeps the rocks round the ship while `inside` the belt. Returns the rock the ship has
## run into as [middle, reach], or nothing.
func show_around(ship: Vector3, inside: bool) -> Array:
	visible = inside
	var struck := []
	if not inside:
		return struck
	for g in _groups.size():
		var at := _at[g]
		for i in at.size():
			var off := at[i] - ship
			var wrapped := Vector3(wrapf(off.x, -REACH, REACH), wrapf(off.y, -REACH, REACH), wrapf(off.z, -REACH, REACH))
			if not wrapped.is_equal_approx(off):
				at[i] = ship + wrapped
				var placed := _groups[g].get_instance_transform(i)
				placed.origin = at[i]
				_groups[g].set_instance_transform(i, placed)
			var reach: float = _sizes[g][i] * 0.95 + 2.0
			if wrapped.length_squared() < reach * reach:
				struck = [at[i], reach]
		_at[g] = at
	return struck


## Positions are now measured from somewhere else. Across a great jump there is nothing
## to carry over, and adding so much would round the rocks into heaps.
func shift(by: Vector3) -> void:
	if by.length() > REACH * 8.0:
		return
	for g in _groups.size():
		var at := _at[g]
		for i in at.size():
			at[i] += by
			var placed := _groups[g].get_instance_transform(i)
			placed.origin = at[i]
			_groups[g].set_instance_transform(i, placed)
		_at[g] = at


## A dented ball with flat faces, its light in the vertex colours.
static func rock(shape: int, tint: Color, around := 14, down := 8) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = shape
	noise.frequency = 0.9
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = around
	ball.rings = down
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key := Vector3(-0.7, 0.55, 0.45).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape
	var stretch := Vector3(rng.randf_range(0.8, 1.35), rng.randf_range(0.65, 1.0), rng.randf_range(0.8, 1.1))
	for i in range(0, index.size(), 3):
		var tri: Array[Vector3] = []
		for k in 3:
			var p := points[index[i + k]].normalized()
			tri.append(p * stretch * (1.0 + 0.45 * noise.get_noise_3dv(p) + 0.18 * noise.get_noise_3dv(p * 3.0)))
		var normal := (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
		if normal.length() < 0.5:
			continue
		var light := 0.24 + 0.9 * maxf(normal.dot(key), 0.0) + 0.10 * maxf(-normal.x, 0.0)
		var shade := tint * light * rng.randf_range(0.86, 1.1)
		shade.a = 1.0
		for k in 3:
			tool.set_color(shade)
			tool.add_vertex(tri[k])
	var mesh := tool.commit()
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.vertex_color_use_as_albedo = true
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, skin)
	return mesh
