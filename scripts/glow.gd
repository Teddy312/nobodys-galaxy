## Soft additive halos, the modern glow over the low-poly world. Plain textured
## quads, so it looks the same on every phone and costs very little.
class_name Glow
extends RefCounted

static var _texture: Texture2D
static var _materials := {}
static var _quad: QuadMesh


static func _halo_texture() -> Texture2D:
	if _texture == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_texture = ImageTexture.create_from_image(img)
	return _texture


## One shared material per colour.
static func material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = _halo_texture()
		m.albedo_color = color
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_materials[color] = m
	return _materials[color]


## Adds a halo this many units across to the parent.
static func add(parent: Node3D, color: Color, size: float, at := Vector3.ZERO) -> MeshInstance3D:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = material(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.scale = Vector3.ONE * size
	parent.add_child(mi)
	return mi
