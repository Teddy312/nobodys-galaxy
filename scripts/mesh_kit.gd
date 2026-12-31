## Builds many flat coloured shapes into one mesh, so a whole station costs a few
## draw calls. Shading is baked into the colours, which keeps it cheap on a phone.
class_name MeshKit
extends RefCounted

var _st := SurfaceTool.new()
var _tile := 1.0            ## world units covered by one copy of the texture
var count := 0
var _bake := Callable()     ## light at a point of a face, in place of the plain shading
var _step := 0.0            ## how finely faces are cut up to hold that light


func _init(tile := 1.0, bake := Callable(), step := 20.0) -> void:
	_tile = tile
	_bake = bake
	_step = step
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


static func shade(normal: Vector3) -> float:
	return clampf(0.72 + normal.y * 0.24 - normal.z * 0.14 + normal.x * 0.07, 0.35, 1.0)


## A flat four cornered face, corners in order round its edge.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal: Vector3) -> void:
	if _bake.is_valid():
		_lit_quad(a, b, c, d, color, normal)
		return
	var light := shade(normal)
	var tint := Color(color.r * light, color.g * light, color.b * light)
	var axis := normal.abs().max_axis_index()
	for v in [a, b, c, a, c, d]:
		var uv := Vector2(v.x, v.z) if axis == 1 else (Vector2(v.z, -v.y) if axis == 0 else Vector2(v.x, -v.y))
		_st.set_color(tint)
		_st.set_uv(uv / _tile)
		_st.add_vertex(v)
	count += 1


## The face as a grid, each corner with the light that falls on it.
func _lit_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal: Vector3) -> void:
	var wide := maxi(ceili(maxf(a.distance_to(b), d.distance_to(c)) / _step), 1)
	var tall := maxi(ceili(maxf(a.distance_to(d), b.distance_to(c)) / _step), 1)
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	for j in tall + 1:
		var left := a.lerp(d, float(j) / tall)
		var right := b.lerp(c, float(j) / tall)
		for i in wide + 1:
			var v := left.lerp(right, float(i) / wide)
			var light: Color = _bake.call(v, normal)
			points.append(v)
			tints.append(Color(color.r * light.r, color.g * light.g, color.b * light.b).clamp())
	var axis := normal.abs().max_axis_index()
	for j in tall:
		for i in wide:
			var q := j * (wide + 1) + i
			for at: int in [q, q + 1, q + wide + 2, q, q + wide + 2, q + wide + 1]:
				var v := points[at]
				var uv := Vector2(v.x, v.z) if axis == 1 else (Vector2(v.z, -v.y) if axis == 0 else Vector2(v.x, -v.y))
				_st.set_color(tints[at])
				_st.set_uv(uv / _tile)
				_st.add_vertex(v)
	count += 1


func box(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var h := size / 2.0
	for axis in 3:
		for side in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var normal := Vector3.ZERO
			normal[axis] = side
			var corners := []
			for pair in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[axis] = side * h[axis]
				p[u] = pair[0] * h[u]
				p[v] = pair[1] * h[v]
				corners.append(at + basis * p)
			quad(corners[0], corners[1], corners[2], corners[3], color, (basis * normal).normalized())


func mesh() -> ArrayMesh:
	return _st.commit()


static func material(texture: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if texture != null:
		m.albedo_texture = texture
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return m


func add_to(parent: Node3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.material_override = mat
	parent.add_child(mi)
	return mi
