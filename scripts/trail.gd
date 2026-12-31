## The glowing wake of a drive: two crossed strips that taper away astern (+Z).
class_name Trail
extends RefCounted

static var _meshes := {}
static var _material: StandardMaterial3D


static func add(parent: Node3D, color: Color, width: float, length: float) -> MeshInstance3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.vertex_color_use_as_albedo = true
	var key := [color, width, length]
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
			var a := side * width / 2.0
			var tail := Vector3(0, 0, length)
			for v: Array in [[-a, 0.0], [Vector3.ZERO, 0.85], [tail, 0.0], [a, 0.0], [tail, 0.0], [Vector3.ZERO, 0.85]]:
				st.set_color(Color(color, v[1]))
				st.add_vertex(v[0])
		_meshes[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.material_override = _material
	parent.add_child(mi)
	return mi
