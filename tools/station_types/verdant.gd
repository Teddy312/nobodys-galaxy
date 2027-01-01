extends "res://scripts/models/verdant.gd"

func big_ship() -> String: return "mantis"
func medium_ship() -> String: return "thornback"
func small_ship() -> String: return "seedling"
func freighter() -> String: return "gourd"

func hauler() -> String: return "orchard"

func capital_ship() -> String: return "seedfall"

func ship(name: String, cut := AABB()) -> Node3D:
	var b = get_script().new()
	b.rng.seed = 11
	if cut.size != Vector3.ZERO:
		b.cuts = [cut]
	return b.call(name)

func fire_colours() -> Array:
	return [Color("#7a4fb0"), Color("#a8ffd0")]

func core(z0: float, z1: float, r: float, y: float) -> void:
	var l := z1 - z0
	body([[z0, r * 0.4, r * 0.4, r * 0.4], [z0 + l * 0.25, r, r * 0.8, r * 0.85], [z0 + l * 0.55, r * 0.85, r * 0.7, r * 0.75],
		[z0 + l * 0.75, r, r * 0.8, r * 0.85], [z1 + r * 0.4, r * 0.12, r * 0.12, r * 0.12]], y)
	for i in int(l / 60.0) + 1:
		for s in [-1.0, 1.0]:
			sac(Vector3(s * r * 0.92, y, z0 + l * 0.18 + i * 55.0), r * 0.09, GLOWV, i % 2 == 0)

func gate(z: float, w: float, h: float, y := 0.0) -> void:
	var r := w * 1.5
	var rings := []
	for s: Array in [[0.0, r * 1.06], [36.0, r * 1.15], [130.0, r * 0.7]]:
		rings.append(ring(Vector3(0, y, z + s[0]), s[1], s[1] * 0.62, s[1] * 0.62, 14))
	loft(rings, func(_i: int, k: int) -> Color: return BARK if k % 2 == 0 else ROOT)
	for k in 10:
		var a := TAU * (k + 0.5) / 10.0
		var out := Vector3(cos(a), sin(a) * 0.62, 0)
		leaf(out * r + Vector3(0, y, z + 30), out * r * 1.55 + Vector3(0, y, z - 30), w * 0.66, Vector3.FORWARD, PETAL if k % 2 else PLUM, false)
	door(Vector3(0, y, z - 1), w, h, PALE, GLOWV)

## A column is a tall seed pod on end.
func column(base: Vector3, r: float, h: float) -> void:
	var rings := []
	for s: Array in [[0.0, 0.5], [0.12, 0.95], [0.35, 1.1], [0.6, 0.85], [0.8, 1.0], [0.94, 0.7], [1.06, 0.08]]:
		var pts := []
		for k in 12:
			var a := TAU * k / 12.0
			pts.append(base + Vector3(cos(a) * r * s[1], h * s[0], sin(a) * r * s[1]))
		rings.append(pts)
	loft(rings, func(_i: int, k: int) -> Color: return LEAF if k % 3 == 0 else MOSS)
	for i in 3:
		sac(base + Vector3(0, h * (0.28 + i * 0.22), -r * 1.02), r * 0.14, GLOWV, i == 1)

func trim(at: Vector3, r: float) -> void:
	for k in 5:
		var a := TAU * k / 5.0 + at.y * 0.01
		var b := a + 1.5
		vine(at + Vector3(cos(a), 0, sin(a)) * r * 0.9, at + Vector3(cos(a + 0.5), 0.1, sin(a + 0.5)) * r * 1.1,
			at + Vector3(cos(b - 0.5), -0.1, sin(b - 0.5)) * r * 1.1, at + Vector3(cos(b), 0, sin(b)) * r * 0.9, r * 0.07, r * 0.07, ROOT, 8)

func store(at: Vector3, r: float, i: int) -> void:
	body([[at.z - r * 1.1, 4, 4, 4], [at.z - r * 0.6, r * 0.85, r * 0.85, r * 0.85], [at.z + r * 0.6, r * 0.85, r * 0.85, r * 0.85], [at.z + r * 1.1, 4, 4, 4]],
		at.y, at.x, [PLUM, MOSS, BARK][i % 3], LEAF)
	sac(at + Vector3(0, r * 0.85, 0), r * 0.18, SAP)

func strut(a: Vector3, b: Vector3, w: float) -> void:
	var d := b - a
	var side := d.cross(Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	var bow := side * minf(d.length() * 0.05, 30.0) * (1.0 if w > 20 else -1.0)
	vine(a, a + d * 0.33 + bow, a + d * 0.66 - bow, b, w * 0.6, w * 0.45, BARK if w > 12 else ROOT, 12)

func rib(a: Vector3, b: Vector3, w: float) -> void:
	vine(a, a.lerp(b, 0.33), a.lerp(b, 0.66), b, w * 0.55, w * 0.55, ROOT, 2)

## A deck is a great lily pad.
func deck(at: Vector3, size: Vector3) -> void:
	var rings := []
	for s: Array in [[-size.y * 0.5, 0.8], [0.0, 1.0], [size.y * 0.5, 0.96]]:
		var pts := []
		for k in 14:
			var a := TAU * k / 14.0
			pts.append(at + Vector3(cos(a) * size.x * 0.58 * s[1], s[0], sin(a) * size.z * 0.58 * s[1]))
		rings.append(pts)
	loft(rings, func(_i: int, k: int) -> Color: return MOSS if k % 2 == 0 else MOSS.darkened(0.12))
	for k in 7:
		var a := TAU * k / 7.0
		_beam(at + Vector3(0, size.y * 0.55, 0), at + Vector3(cos(a) * size.x * 0.52, size.y * 0.55, sin(a) * size.z * 0.52), maxf(size.y * 0.15, 1.5), LEAF)

## Goods travel as sealed fruit.
func crate(at: Vector3, size: Vector3, i: int) -> void:
	var r := minf(size.x, size.z) * 0.52
	var cols := [MOSS, PLUM, LEAF, PALE, BARK, PETAL, MOSS, PLUM]
	var rings := []
	for s: Array in [[-0.55, 0.3], [-0.3, 0.9], [0.1, 1.0], [0.4, 0.75], [0.62, 0.1]]:
		var pts := []
		for k in 8:
			var a := TAU * k / 8.0
			pts.append(at + Vector3(cos(a) * r * s[1], size.y * s[0], sin(a) * r * s[1]))
		rings.append(pts)
	var c: Color = cols[i % cols.size()]
	loft(rings, func(_j: int, k: int) -> Color: return c if k % 2 == 0 else c.darkened(0.18))
	_beam(at + Vector3(0, size.y * 0.6, 0), at + Vector3(size.x * 0.12, size.y * 0.78, 0), r * 0.12, ROOT)

## The Accord's guns are thorns on a pod.
func mount(at: Vector3, s: float, up := 1.0, dir := Vector3.FORWARD) -> void:
	var mid := at + Vector3(0, s * 0.7 * up, 0)
	var rings := []
	for p: Array in [[-0.9, 0.3], [-0.5, 0.85], [0.2, 0.9], [0.8, 0.45]]:
		var pts := []
		for k in 8:
			var a := TAU * k / 8.0
			pts.append(mid + Vector3(cos(a) * s * p[1], p[0] * s * up, sin(a) * s * p[1]))
		rings.append(pts)
	loft(rings, func(i: int, _k: int) -> Color: return [BARK, MOSS, LEAF][i])
	for k in [-0.35, 0.35]:
		var from: Vector3 = mid + dir.cross(Vector3.UP) * k * s
		vine(from, from + dir * s, from + dir * s * 2.0 + Vector3(0, s * 0.4 * up, 0), from + dir * s * 2.9, s * 0.24, s * 0.03, ROOT, 8)
	sac(mid + Vector3(0, s * 0.8 * up, 0), s * 0.2, GLOWV, false)

func light(at: Vector3, size: float) -> void:
	sac(at, size * 0.45)

func flame(at: Vector3, r: float) -> void:
	lamp(at, SAP, r)
	lamp(at + Vector3(0, r * 0.6, 0), GLOWV, r * 0.65)
	lamp(at + Vector3(0, r * 1.2, 0), SAP, r * 0.45)

func smoke(at: Vector3, r: float) -> void:
	for i in 5:
		sac(at + Vector3(rng.randf_range(-r, r), rng.randf_range(0, r * 1.6), rng.randf_range(-r, r)), r * 0.13, SAP, i == 0)

func spark(at: Vector3, r: float) -> void:
	lamp(at, SAP, r)

func mouth(at: Vector3, w: float, h: float, out: Vector3) -> void:
	var at2 := at + out * 6
	var u := out.cross(Vector3.UP).normalized()
	var pts := []
	for k in 10:
		var a := TAU * k / 10.0
		pts.append(at2 + u * cos(a) * w * 0.9 + Vector3(0, sin(a) * h, 0))
	for k in 10:
		var j := (k + 1) % 10
		tri(at2, pts[k], pts[j], GLOWV if k % 2 else SOFT, at2 - out * 10, "glow")
		_beam(pts[k], pts[j], h * 0.28, ROOT)
	lamps.append([at + out * 24, GLOWV, w * 0.7])

func emitter(at: Vector3, s: float) -> void:
	sac(at, s * 0.45)
	for k in 5:
		var a := TAU * k / 5.0
		leaf(at, at + Vector3(cos(a) * s * 1.5, s * 0.6, sin(a) * s * 1.5), s * 0.8, Vector3.UP, PETAL if k % 2 else PLUM, false)

func flourish(at: Vector3, s: float) -> void:
	dome(at + Vector3(0, s * 0.3, 0), s * 0.8, s, s * 0.8)
	for x in [-1.0, 1.0]:
		leaf(at + Vector3(x * s * 0.6, 0, 0), at + Vector3(x * s * 2.4, s * 1.3, 0), s * 1.1, Vector3.FORWARD, PETAL, true, 0.25)
