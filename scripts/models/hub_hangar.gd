## The hangar of the hub station: a drum that turns slowly inside the still hull,
## with landing pads all the way round. The spin holds you to whichever side you
## land on. Built about the Z axis in station coordinates.
extends "res://scripts/models/ship_kit.gd"

const Starter := preload("res://scripts/models/starter_fighter.gd")
const Heavy := preload("res://scripts/models/heavy_fighter.gd")
const WARM := Color("#ffd58a")
const COOL := Color("#aee4ff")

const RADIUS := 320.0           ## axis to the middle of a floor strip
const FRONT := -1995.0
const BACK := -750.0
const FACES := 12
const HOLE := 222.0             ## the round opening in the front cap
const PAD_Z := [-1840.0, -1570.0, -1300.0, -1030.0]

const FINE := 48.0               ## longest side of a floor face, to hold its light
const COARSE := 140.0            ## and of anything else

static var _built := {}          ## drums already put together, by which pads are empty

var _rng := RandomNumberGenerator.new()


## Lit by the hangar's lamps, each face cut small enough to hold their pools.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3, kind := "panel") -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.00001:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
	var st := _tool(kind)
	var axis := n.abs().max_axis_index()
	if kind == "glow":
		for v: Vector3 in [a, b, c]:
			_corner_of(st, v, color, axis)
		return
	var mid := (a + b + c) / 3.0
	var floorish := Vector2(mid.x, mid.y).length() > RADIUS - 12.0
	_cut(st, a, b, c, n, color, axis, FINE if floorish else COARSE)


func _corner_of(st: SurfaceTool, v: Vector3, color: Color, axis: int) -> void:
	var uv := Vector2(v.x, v.z) if axis == 1 else (Vector2(v.z, v.y) if axis == 0 else Vector2(v.x, v.y))
	st.set_color(color)
	st.set_uv(uv / uv_scale)
	st.add_vertex(v)


## Halves the longest side until all are short, then lights the corners.
func _cut(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color, axis: int, limit: float) -> void:
	var ab := a.distance_squared_to(b)
	var bc := b.distance_squared_to(c)
	var ca := c.distance_squared_to(a)
	if maxf(ab, maxf(bc, ca)) <= limit * limit:
		for v: Vector3 in [a, b, c]:
			var light := HangarLight.drum(v, n)
			_corner_of(st, v, Color(color.r * light.r, color.g * light.g, color.b * light.b).clamp(), axis)
	elif ab >= bc and ab >= ca:
		var m := (a + b) / 2.0
		_cut(st, a, m, c, n, color, axis, limit)
		_cut(st, m, b, c, n, color, axis, limit)
	elif bc >= ca:
		var m := (b + c) / 2.0
		_cut(st, a, b, m, n, color, axis, limit)
		_cut(st, a, m, c, n, color, axis, limit)
	else:
		var m := (c + a) / 2.0
		_cut(st, a, b, m, n, color, axis, limit)
		_cut(st, m, b, c, n, color, axis, limit)


## A spot on floor strip k: u across it, height above it, z along the drum.
func _at(k: int, u: float, height: float, z: float) -> Vector3:
	var a := -PI / 2.0 + TAU * k / FACES
	var out := Vector3(cos(a), sin(a), 0)
	return out * (RADIUS - height) + Vector3(-out.y, out.x, 0) * u + Vector3(0, 0, z)


## A box standing on floor strip k.
func _block(k: int, u: float, z: float, size: Vector3, color: Color, base := 0.0, kind := "panel") -> void:
	var rings := []
	for dz in [-size.z / 2.0, size.z / 2.0]:
		var w := size.x / 2.0
		rings.append([_at(k, u - w, base, z + dz), _at(k, u + w, base, z + dz),
			_at(k, u + w, base + size.y, z + dz), _at(k, u - w, base + size.y, z + dz)])
	loft(rings, flat_colour(color), kind)


## A flat glowing mark on floor strip k.
func _mark(k: int, u: float, z: float, width: float, length: float, color: Color, height := 0.6) -> void:
	var w := width / 2.0
	var l := length / 2.0
	quad(_at(k, u - w, height, z - l), _at(k, u + w, height, z - l), _at(k, u + w, height, z + l),
		_at(k, u - w, height, z + l), color, _at(k, u, -10, z), "glow")


func _pad(k: int, z: float, number: int) -> void:
	var half := Vector2(58, 90)
	_block(k, 0, z, Vector3(half.x * 2, 2.0, half.y * 2), DARK)
	var edge: Color = [Color("#e0a04a"), Color("#5cd0ff"), Color("#6fe08a")][number % 3]
	for s in [-1.0, 1.0]:
		_mark(k, s * half.x, z, 3.0, half.y * 2, edge, 2.4)
		_mark(k, 0, z + s * half.y, half.x * 2, 3.0, edge, 2.4)
		for t in [-1.0, 1.0]:
			_mark(k, s * (half.x - 10), z + t * (half.y - 10), 7.0, 7.0, WARM, 2.6)
	# An H-shaped touchdown mark.
	for s in [-1.0, 1.0]:
		_mark(k, s * 14, z, 4.0, 46.0, HULL, 2.5)
	_mark(k, 0, z, 28.0, 4.0, HULL, 2.5)
	# Lamp masts at two corners, for the pool of light the pad stands in.
	for s in [-1.0, 1.0]:
		_block(k, s * (half.x + 2), z - s * (half.y - 4), Vector3(2.5, 30, 2.5), DARK)
		_block(k, s * (half.x - 1), z - s * (half.y - 4), Vector3(10, 4, 7), WARM, 30.0, "glow")


func _shell() -> void:
	var edge := RADIUS * tan(PI / FACES)
	for k in FACES:
		var steps := 10
		for i in steps:
			var z0 := lerpf(FRONT, BACK, float(i) / steps)
			var z1 := lerpf(FRONT, BACK, float(i + 1) / steps)
			quad(_at(k, -edge, 0, z0), _at(k, edge, 0, z0), _at(k, edge, 0, z1), _at(k, -edge, 0, z1),
				HULL2 if (i + k) % 2 == 0 else Color("#7d8494"), _at(k, 0, -50, (z0 + z1) / 2.0))
		# A rib and a light line along each seam.
		_block(k, edge - 5, (FRONT + BACK) / 2.0, Vector3(9, 8, BACK - FRONT), DARK)
		var z := FRONT + 25.0
		while z < BACK - 20:
			_mark(k, edge - 12, z, 3.0, 22.0, WARM if k % 2 == 0 else COOL, 2.0)
			z += 48.0
		# Hoops round the drum, between the pads.
		for hz in [FRONT + 14, -1705.0, -1435.0, -1165.0, -895.0, BACK - 10]:
			_block(k, 0, hz, Vector3(edge * 2, 6, 12), TRIM if hz in [FRONT + 14, BACK - 10] else DARK)
		# Sheds with lit windows along the sides of the strip.
		for i in PAD_Z.size():
			var z_at: float = PAD_Z[i]
			for s in [-1.0, 1.0]:
				if (k + i * 2 + int(s)) % 4 == 0:
					continue
				var h := 14.0 + 8.0 * ((k + i) % 4)
				_block(k, s * 72, z_at + 20 * s, Vector3(16, h, 90), HULL if (k + i) % 4 < 2 else HULL2)
				for w in 6:
					var wz: float = z_at + 20 * s - 36 + w * 14.0
					var x: float = s * 63.6
					quad(_at(k, x, h - 8, wz), _at(k, x, h - 8, wz + 6), _at(k, x, h - 4, wz + 6), _at(k, x, h - 4, wz),
						WARM if w % 3 else COOL, _at(k, s * 72, h - 6, wz), "glow")


## The two end walls. The front one has a round opening on the axis.
func _ends() -> void:
	var rim := RADIUS / cos(PI / FACES)
	for k in FACES:
		var a0 := -PI / 2.0 + TAU * (k - 0.5) / FACES
		var a1 := -PI / 2.0 + TAU * (k + 0.5) / FACES
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		var z := Vector3(0, 0, FRONT)
		quad(d0 * HOLE + z, d1 * HOLE + z, d1 * rim + z, d0 * rim + z, HULL2 if k % 2 == 0 else HULL, z - Vector3(0, 0, 60))
		_beam(d0 * HOLE + z, d1 * HOLE + z, 12.0, TRIM)
		_beam(d0 * HOLE + z, d0 * rim + z, 8.0, DARK)
		var b := Vector3(0, 0, BACK)
		quad(d0 * 70 + b, d1 * 70 + b, d1 * rim + b, d0 * rim + b, DARK if k % 2 == 0 else Color("#596072"), b + Vector3(0, 0, 60))
		tri(b, d0 * 70 + b, d1 * 70 + b, Color("#1d3f5a"), b + Vector3(0, 0, 60), "glow")
		# The traffic tower's windows, on the axis.
		for r: float in [30.0, 54.0]:
			var mid := (d0 + d1) * 0.5 * r + Vector3(0, 0, BACK - 2.5)
			var side := (d1 - d0).normalized() * r * 0.18
			var up := (d0 + d1).normalized() * 5.0
			quad(mid - side - up, mid + side - up, mid + side + up, mid - side + up,
				COOL if r > 40.0 else WARM, mid + Vector3(0, 0, 10), "glow")
		_beam(d0 * 74 + b - Vector3(0, 0, 3), d1 * 74 + b - Vector3(0, 0, 3), 10.0, TRIM)
		# Rows of control room windows on the far wall.
		for r: float in [110.0, 170.0, 240.0]:
			for i in 5:
				var at := (d0 * r).lerp(d1 * r, (i + 1.0) / 6.0) + Vector3(0, 0, BACK - 1.5)
				var side := (d1 - d0).normalized() * 7.0
				var up := at.normalized() * 4.0
				up.z = 0
				quad(at - side - up, at + side - up, at + side + up, at - side + up,
					WARM if (i + k) % 3 else COOL, at + Vector3(0, 0, 10), "glow")


## The whole drum. "empty" pads are left free, as [strip, row].
func build(empty := []) -> Node3D:
	var key := str(empty)
	if _built.has(key):
		return _built[key].duplicate()
	_rng.seed = 5
	sunlit = false
	uv_scale = 90.0
	_shell()
	_ends()
	for k in FACES:
		for i in PAD_Z.size():
			_pad(k, PAD_Z[i], k + i)
	var drum := assemble([])
	drum.name = "Hangar"
	var small := Starter.new().build()
	var big := Heavy.new().build()
	var shadows: Array[Transform3D] = []
	for k in FACES:
		for i in PAD_Z.size():
			# The same pattern every quarter turn.
			var pick := (k % 3 + i * 2) % 5
			if pick > 2 or [k, i] in empty:
				continue
			var heavy := pick == 0
			var ship: Node3D = (big if heavy else small).duplicate()
			var up := -_at(k, 0, 0, 0).normalized()
			var nose := Vector3(0, 0, -1 if (k + i) % 2 == 0 else 1)
			var basis := Basis(up.cross(-nose), up, -nose)
			ship.transform = Transform3D(basis, _at(k, 0, 24.0 if heavy else 6.0, PAD_Z[i]))
			drum.add_child(ship)
			var size := Vector3(58, 1, 70) if heavy else Vector3(34, 1, 44)
			shadows.append(Transform3D(Basis(up.cross(Vector3.BACK), up, Vector3.BACK).scaled_local(size),
				_at(k, 0, 2.8, PAD_Z[i])))
	small.free()
	big.free()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = HangarLight.shadow_mesh()
	many.instance_count = shadows.size()
	for i in shadows.size():
		many.set_instance_transform(i, shadows[i])
	var under := MultiMeshInstance3D.new()
	under.multimesh = many
	under.material_override = HangarLight.shadow_material()
	drum.add_child(under)
	_built[key] = drum
	return drum.duplicate()
