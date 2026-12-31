## A blinking lamp that never shrinks to nothing: a station is found by its lights.
class_name Beacon
extends RefCounted

const CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 tint : source_color;
uniform float phase = 0.0;
void vertex() {
	vec4 mid = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float size = max(9.0, length(mid.xyz) * 0.014);
	POSITION = PROJECTION_MATRIX * (mid + vec4(VERTEX.xy * size, 0.0, 0.0));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float on = step(fract(TIME * 0.55 + phase), 0.16);
	ALBEDO = tint;
	ALPHA = (smoothstep(0.35, 0.15, d) + 0.45 * pow(clamp(1.0 - d, 0.0, 1.0), 2.0)) * (0.15 + 0.85 * on);
}
"""

static var _shader: Shader
static var _quad: QuadMesh


static func add(parent: Node3D, color: Color, at: Vector3, phase := 0.0) -> MeshInstance3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("phase", phase)
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = m
	mi.position = at
	mi.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	parent.add_child(mi)
	return mi
