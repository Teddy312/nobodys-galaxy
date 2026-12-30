## The starter fighter/explorer, from Jessie's first ship sketch. Flat shaded low
## poly with a small pixel panel texture. Nose towards -Z, about 24 units long.
## Not used by the game yet.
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
	if kind != "glow":
		lit = 0.36 + 0.74 * maxf(n.dot(LIGHT.normalized()), 0.0) + 0.10 * maxf(n.y, 0.0) + 0.24 * maxf(n.dot(Vector3(0.75, 0.3, 0.6).normalized()), 0.0)
		if kind == "glass":
			lit += 0.9 * pow(maxf(n.dot(Vector3(-0.3, 0.75, -0.6).normalized()), 0.0), 8.0)
	var tint := Color(color.r * lit, color.g * lit, color.b * lit)
	var st := _tool(kind)
	var axis := n.abs().max_axis_index()
	for v: Vector3 in [a, b, c]:
		var uv := Vector2(v.x, v.z) if axis == 1 else (Vector2(v.z, v.y) if axis == 0 else Vector2(v.x, v.y))
		st.set_color(tint)
		st.set_uv(uv / 4.0)
		st.add_vertex(v)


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


func _engine(x: float, y: float, front: float, back: float, r: float, flames: Array) -> void:
	tube(x, y, [[front, r * 0.62], [front + 0.5, r], [front + 1.6, r], [front + 2.0, r * 0.9],
		[back - 1.4, r * 0.9], [back - 1.0, r * 1.06], [back, r * 0.94]],
		func(i: int, _k: int) -> Color: return [DARK, HULL, TRIM, HULL2, DARK, DARK][i])
	# Dark intake ahead, hot core behind.
	tube(x, y, [[front - 0.04, r * 0.45], [front + 0.02, r * 0.45]], flat_colour(FRAME))
	tube(x, y, [[back, r * 0.68], [back + 0.06, r * 0.68]], flat_colour(Color("#3fbfff")), 8, "glow")
	tube(x, y, [[back + 0.06, r * 0.4], [back + 0.12, r * 0.4]], flat_colour(Color("#e8fbff")), 8, "glow")
	flames.append([Vector3(x, y, back + 0.5), r])


func build() -> Node3D:
	var flames := []

	# Body: a slim neck under the canopy that swells into broad shoulders.
	var body := []
	for s: Array in [[-10.5, 0.25, 0.15, 0.2, -0.3], [-8.6, 1.15, 0.45, 0.8, -0.2], [-4.0, 1.9, 0.7, 1.45, 0.0],
			[-0.5, 2.05, 1.25, 1.55, 0.0], [2.0, 2.8, 1.35, 1.6, 0.0], [5.0, 3.25, 1.2, 1.4, 0.0],
			[8.0, 2.5, 0.95, 1.1, 0.0], [9.4, 1.3, 0.7, 0.7, 0.0]]:
		body.append(ring(Vector3(0, s[4], s[0]), s[1], s[2], s[3]))
	loft(body, func(i: int, k: int) -> Color:
		if k >= 4:
			return DARK if k in [5, 6] else HULL2
		return TRIM if i == 3 and k in [0, 2] else HULL)

	# The long rounded cockpit.
	var glass := []
	for s: Array in [[-10.0, 0.25, 0.15, 0.1], [-9.0, 0.95, 0.75, 0.25], [-7.4, 1.45, 1.35, 0.5],
			[-5.4, 1.65, 1.75, 0.7], [-3.4, 1.55, 1.7, 0.9], [-1.6, 1.15, 1.2, 1.05], [-0.4, 0.55, 0.5, 1.1]]:
		glass.append(ring(Vector3(0, s[3], s[0]), s[1], s[2], 0.3, 10))
	loft(glass, func(i: int, k: int) -> Color:
		if i >= 5:
			return HULL
		return GLASS2 if i >= 1 and i <= 2 and k in [2, 3] else GLASS, "glass")
	# Canopy frames.
	for i in [1, 3, 5]:
		for k in 5:
			_beam(glass[i][k] * 1.0, glass[i][k + 1] * 1.0, 0.11, FRAME)
	for k in [1, 4]:
		for i in range(0, 5):
			_beam(glass[i][k], glass[i + 1][k], 0.11, FRAME)

	# Spine from the cockpit to the tail, with the main drive at its end.
	var spine := []
	for s: Array in [[-0.6, 0.55, 2.1], [1.0, 0.85, 2.2], [7.2, 0.85, 2.0], [9.0, 0.7, 1.5]]:
		spine.append([Vector3(-s[1], 0.8, s[0]), Vector3(s[1], 0.8, s[0]),
			Vector3(s[1] * 0.7, s[2], s[0]), Vector3(-s[1] * 0.7, s[2], s[0])])
	loft(spine, func(i: int, k: int) -> Color: return TRIM if k == 2 and i == 1 else HULL2)
	_engine(0.0, 0.45, 7.6, 10.2, 0.85, flames)

	# Sensor dome under the chin: the explorer's eye.
	var dome := []
	for s: Array in [[0.0, 1.45], [-0.6, 1.35], [-1.15, 1.0], [-1.5, 0.45]]:
		var r := []
		for k in 8:
			var a := TAU * k / 8.0
			r.append(Vector3(cos(a) * s[1], -1.05 + s[0], -5.6 + sin(a) * s[1] * 1.25))
		dome.append(r)
	loft(dome, func(i: int, _k: int) -> Color: return TRIM if i == 0 else Color("#7fe0f0"), "glass")

	for side in [-1.0, 1.0]:
		var m := Vector3(side, 1, 1)
		# Prong under the nose, with a rounded tip.
		tube(side * 1.15, -0.95, [[-14.2, 0.1], [-13.9, 0.32], [-13.2, 0.42], [-7.0, 0.55], [-4.6, 0.55]],
			func(i: int, _k: int) -> Color: return [DARK, DARK, HULL, HULL2][i], 6)
		# Forward strake out to a tip, with the little upright rod.
		plate([Vector3(1.0, -0.55, -9.4) * m, Vector3(6.6, -0.8, -1.2) * m, Vector3(6.6, -0.8, -0.2) * m,
			Vector3(1.6, -0.55, 0.6) * m], Vector3(0, 0.28, 0), HULL, TRIM)
		tube(side * 6.6, -0.8, [[-2.6, 0.08], [-2.0, 0.26], [0.0, 0.26], [0.3, 0.14]], flat_colour(DARK), 6)
		_beam(Vector3(6.6 * side, -1.7, -0.5), Vector3(6.6 * side, 0.55, -0.5), 0.16, HULL2)
		# Engine pylon, then two engines stacked.
		plate([Vector3(2.4, -0.2, 2.6) * m, Vector3(4.6, -0.2, 3.6) * m, Vector3(4.6, -0.2, 8.0) * m,
			Vector3(2.4, -0.2, 7.6) * m], Vector3(0, 0.7, 0), HULL2, DARK)
		_engine(side * 4.7, 0.75, 1.9, 9.4, 0.95, flames)
		_engine(side * 4.7, -1.15, 2.6, 9.8, 0.95, flames)
		# Tall tail fin rising from the engines.
		var fin := [Vector3(4.55, 1.5, 3.6) * m, Vector3(5.9, 6.6, 7.4) * m, Vector3(5.9, 6.6, 9.6) * m,
			Vector3(4.55, 1.5, 8.6) * m]
		plate(fin, Vector3(0.32, -0.08 * side, 0), HULL, DARK)
		plate([fin[0].lerp(fin[1], 0.72), fin[1], fin[2], fin[3].lerp(fin[2], 0.72)],
			Vector3(0.38, -0.1 * side, 0), TRIM, TRIM)
		# Rear wing, angled out and down.
		var wing := [Vector3(5.2, -1.4, 4.6) * m, Vector3(9.4, -3.3, 7.6) * m, Vector3(9.4, -3.3, 9.8) * m,
			Vector3(5.2, -1.4, 8.6) * m]
		plate(wing, Vector3(0, 0.3, 0), HULL, DARK)
		plate([wing[0].lerp(wing[1], 0.78), wing[1], wing[2], wing[3].lerp(wing[2], 0.78)],
			Vector3(0, 0.36, 0), TRIM, TRIM)
		# Running lights: red to port, green to starboard.
		var lamp := Color("#ff4048") if side < 0 else Color("#40ff80")
		_beam(Vector3(9.4 * side, -3.3, 7.7), Vector3(9.4 * side, -3.3, 8.2), 0.34, lamp, "glow")

	var ship := Node3D.new()
	var panel := _panel_texture()
	for kind: String in _tools:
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
