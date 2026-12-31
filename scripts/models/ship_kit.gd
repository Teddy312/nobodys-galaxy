## Shared mesh helpers for ships in the house style: flat shaded low poly, a small
## pixel panel texture, glowing drives. Nose towards -Z.
extends RefCounted

const HULL := Color("#b9bec9")
const HULL2 := Color("#8d94a3")
const DARK := Color("#4a505e")
const TRIM := Color("#e0782f")
const GLASS := Color("#1d4a66")
const GLASS2 := Color("#3f8fb0")
const FRAME := Color("#2b303a")
const HOT := Color("#9fe8ff")
const LIGHT := Vector3(-0.45, 0.8, -0.4)

var _tools := {}
var uv_scale := 4.0                   ## world units covered by the panel texture
var cuts: Array = []                  ## boxes kept empty: the way in and the hangar
var sunlit := true                    ## lit in the game by the real sun; off for insides


func _tool(kind: String) -> SurfaceTool:
	if not _tools.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[kind] = st
	return _tools[kind]


## One flat triangle, facing away from "inside", shaded by where it points.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3, kind := "panel") -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.00001:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
	var lit := 1.0
	if kind != "glow" and not sunlit:
		lit = 0.36 + 0.74 * maxf(n.dot(LIGHT.normalized()), 0.0) + 0.10 * maxf(n.y, 0.0) + 0.24 * maxf(n.dot(Vector3(0.75, 0.3, 0.6).normalized()), 0.0)
		if kind == "glass":
			lit += 0.9 * pow(maxf(n.dot(Vector3(-0.3, 0.75, -0.6).normalized()), 0.0), 8.0)
	var tint := Color(color.r * lit, color.g * lit, color.b * lit)
	var st := _tool(kind)
	var axis := n.abs().max_axis_index()
	var pieces := [PackedVector3Array([a, b, c])]
	for box: AABB in cuts:
		var left := []
		for piece: PackedVector3Array in pieces:
			left.append_array(_outside(piece, box))
		pieces = left
	for piece: PackedVector3Array in pieces:
		for i in range(1, piece.size() - 1):
			for v: Vector3 in [piece[0], piece[i], piece[i + 1]]:
				var uv := Vector2(v.x, v.z) if axis == 1 else (Vector2(v.z, v.y) if axis == 0 else Vector2(v.x, v.y))
				st.set_color(tint)
				st.set_uv(uv / uv_scale)
				st.add_vertex(v)


## The parts of a flat piece that lie outside a box.
static func _outside(piece: PackedVector3Array, box: AABB) -> Array:
	var near := AABB(piece[0], Vector3.ZERO)
	for p in piece:
		near = near.expand(p)
	if not near.intersects(box):
		return [piece]
	var out := []
	var rest := piece
	for axis in 3:
		for side in [-1.0, 1.0]:
			var edge: float = box.position[axis] if side < 0.0 else box.end[axis]
			var past := PackedVector3Array()
			var within := PackedVector3Array()
			for i in rest.size():
				var p := rest[i]
				var q := rest[(i + 1) % rest.size()]
				var dp: float = (p[axis] - edge) * side
				var dq: float = (q[axis] - edge) * side
				if dp >= 0.0:
					past.append(p)
				if dp <= 0.0:
					within.append(p)
				if dp * dq < 0.0:
					var cross := p.lerp(q, dp / (dp - dq))
					past.append(cross)
					within.append(cross)
			if past.size() > 2:
				out.append(past)
			if within.size() < 3:
				return out
			rest = within
	return out


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, inside: Vector3, kind := "panel") -> void:
	tri(a, b, c, color, inside, kind)
	tri(a, c, d, color, inside, kind)


## Joins rings of equal length into a closed skin with capped ends.
## paint(section, side) picks each face's colour.
func loft(rings: Array, paint: Callable, kind := "panel") -> void:
	var centres := []
	for r: Array in rings:
		var sum := Vector3.ZERO
		for p: Vector3 in r:
			sum += p
		centres.append(sum / r.size())
	var n: int = rings[0].size()
	for i in rings.size() - 1:
		var inside: Vector3 = (centres[i] + centres[i + 1]) / 2.0
		for k in n:
			var j := (k + 1) % n
			quad(rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k], paint.call(i, k), inside, kind)
	for end in [0, rings.size() - 1]:
		var next: int = 1 if end == 0 else rings.size() - 2
		for k in n:
			tri(centres[end], rings[end][k], rings[end][(k + 1) % n], paint.call(mini(end, rings.size() - 2), k),
				centres[next], kind)


static func ring(at: Vector3, rx: float, up: float, down: float, sides := 8) -> Array:
	var out := []
	for k in sides:
		var a := TAU * (k + 0.5) / sides
		var s := sin(a)
		out.append(at + Vector3(cos(a) * rx, s * (up if s > 0.0 else down), 0))
	return out


static func flat_colour(color: Color) -> Callable:
	return func(_i: int, _k: int) -> Color: return color


## A tube along Z through (z, radius) stations.
func tube(x: float, y: float, stations: Array, paint: Callable, sides := 8, kind := "panel") -> void:
	var rings := []
	for s: Array in stations:
		rings.append(ring(Vector3(x, y, s[0]), s[1], s[1], s[1], sides))
	loft(rings, paint, kind)


## A flat plate: an outline and the offset that gives it thickness.
func plate(outline: Array, thick: Vector3, color: Color, edge: Color) -> void:
	var a := []
	var b := []
	var mid := Vector3.ZERO
	for p: Vector3 in outline:
		a.append(p + thick / 2.0)
		b.append(p - thick / 2.0)
		mid += p / outline.size()
	for k in range(1, outline.size() - 1):
		tri(a[0], a[k], a[k + 1], color, mid)
		tri(b[0], b[k], b[k + 1], color, mid)
	for k in outline.size():
		var j := (k + 1) % outline.size()
		quad(a[k], a[j], b[j], b[k], edge, mid)


## Turns everything added so far into a node, with glows at the drives.
## Each flame is [position, nozzle radius].
func assemble(flames: Array) -> Node3D:
	var ship := Node3D.new()
	var panel := _panel_texture()
	for kind: String in _tools:
		if sunlit and kind != "glow":
			var hull := ShaderMaterial.new()
			hull.shader = preload("res://scripts/hull.gdshader")
			hull.set_shader_parameter("panel", panel if kind == "panel" else null)
			hull.set_shader_parameter("glint", 1.0 if kind == "glass" else 0.0)
			var part := MeshInstance3D.new()
			part.mesh = _tools[kind].commit()
			part.material_override = hull
			ship.add_child(part)
			continue
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if kind == "panel":
			mat.albedo_texture = panel
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		var mi := MeshInstance3D.new()
		mi.mesh = _tools[kind].commit()
		mi.material_override = mat
		ship.add_child(mi)
	for f: Array in flames:
		var at: Vector3 = f[0]
		var r: float = f[1]
		Glow.add(ship, Color(0.25, 0.65, 1.0, 0.55), r * 4.2, at)
		for i in 4:
			Glow.add(ship, Color(0.45, 0.8, 1.0, 0.5 - i * 0.1), r * (1.8 - i * 0.3), at + Vector3(0, 0, i * 0.55))
	return ship


## A square bar between two points.
func _beam(a: Vector3, b: Vector3, width: float, color: Color, kind := "panel") -> void:
	var along := (b - a).normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() * width / 2.0
	var v := along.cross(u).normalized() * width / 2.0
	loft([[a + u + v, a - u + v, a - u - v, a + u - v], [b + u + v, b - u + v, b - u - v, b + u - v]],
		flat_colour(color), kind)


## Plate seams, rivets and a little grime, like a late 90s hull texture.
static func _panel_texture() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var v := 0.95 + rng.randf_range(-0.045, 0.045)
			img.set_pixel(x, y, Color(v, v, v))
	var plates := [[0, 0, 40, 24], [40, 0, 24, 40], [0, 24, 18, 40], [18, 24, 22, 22], [18, 46, 46, 18], [40, 40, 24, 6]]
	for p: Array in plates:
		var tone := rng.randf_range(0.88, 1.0)
		for y in range(p[1], p[1] + p[3]):
			for x in range(p[0], p[0] + p[2]):
				var c := img.get_pixel(x, y) * tone
				if x == p[0] or y == p[1]:
					c = c * 0.66
				elif x == p[0] + 1 or y == p[1] + 1:
					c = c * 1.1
				elif (x in [p[0] + 3, p[0] + p[2] - 3]) and (y in [p[1] + 3, p[1] + p[3] - 3]):
					c = c * 0.7
				c.a = 1.0
				img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
