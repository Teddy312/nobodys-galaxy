extends "res://scripts/models/choir.gd"

func big_ship() -> String: return "dirge"
func medium_ship() -> String: return "tenor"
func small_ship() -> String: return "cantor"
func freighter() -> String: return "psalm"

func hauler() -> String: return "litany"

func capital_ship() -> String: return "refrain"

func ship(name: String, cut := AABB()) -> Node3D:
	var b = get_script().new()
	b.rng.seed = 11
	if cut.size != Vector3.ZERO:
		b.cuts = [cut]
	return b.call(name)

func fire_colours() -> Array:
	return [Color("#b51f33"), Color("#ffb0a8")]

func core(z0: float, z1: float, r: float, y: float) -> void:
	shard(Vector3(0, y, z0 - r * 0.4), Vector3(0, y, z1 + r * 0.6), r * 1.05, 0.5, 6, HIDE, PI / 6.0)
	halo(Vector3(0, y, (z0 + z1) / 2.0), r * 1.2, r * 0.045, Vector3.BACK, 6, PI / 6.0)
	for s in [-1.0, 1.0]:
		eye(Vector3(s * r * 1.02, y, (z0 + z1) / 2.0), r * 0.22, Vector3(s, 0, 0))

func gate(z: float, w: float, h: float, y := 0.0) -> void:
	var rings := []
	var r := w * 1.7
	for s: Array in [[0.0, r], [60.0, r * 1.12], [120.0, r * 0.6]]:
		var pts := []
		for k in 6:
			var a := TAU * k / 6.0
			pts.append(Vector3(cos(a) * s[1], y + sin(a) * s[1] * 0.75, z + s[0]))
		rings.append(pts)
	loft(rings, func(_i: int, k: int) -> Color: return HIDE if k % 2 == 0 else DEEP)
	for k in 6:
		_beam(rings[0][k], rings[0][(k + 1) % 6], h * 0.14, EDGE)
		seam(rings[0][k] + Vector3(0, 0, -2), rings[1][k] + Vector3(0, 0, -2), h * 0.08)
	door(Vector3(0, y, z - 1), w, h, EDGE, RED)

## A column here is a standing crystal, pointed at both ends.
func column(base: Vector3, r: float, h: float) -> void:
	shard(base + Vector3(0, -h * 0.04, 0), base + Vector3(0, h * 1.06, 0), r * 1.1, 0.45, 6, HIDE, PI / 6.0)
	eye(base + Vector3(0, h * 0.45, -r * 1.02), r * 0.24, Vector3.FORWARD, false)

func trim(at: Vector3, r: float) -> void:
	halo(at, r * 1.08, r * 0.04, Vector3.UP, 6, PI / 6.0)

func store(at: Vector3, r: float, _i: int) -> void:
	shard(at + Vector3(0, -r * 1.15, 0), at + Vector3(0, r * 1.15, 0), r * 0.9, 0.5, 6, MID, 0.0)
	halo(at, r * 0.98, r * 0.05, Vector3.UP, 6)

## No beams touch anything: a strut is a hovering sliver and a thread of light.
func strut(a: Vector3, b: Vector3, w: float) -> void:
	if w < 12:
		seam(a, b, w * 0.4)
		return
	var d := b - a
	shard(a + d * 0.04, a + d * 0.96, w * 0.55, 0.5, 4, DEEP, PI / 4.0, w > 20)
	seam(a, a + d * 0.07, w * 0.14)
	seam(a + d * 0.93, b, w * 0.14)

func rib(a: Vector3, b: Vector3, w: float) -> void:
	seam(a, b, w * 0.35)

func deck(at: Vector3, size: Vector3) -> void:
	var half := size.z / 2.0
	loft([[at + Vector3(0, 0, -half * 1.15), at + Vector3(0, -0.1, -half * 1.15), at + Vector3(0, -0.1, -half * 1.15), at + Vector3(0, 0, -half * 1.15)],
		[at + Vector3(size.x / 2, size.y / 2, 0), at + Vector3(-size.x / 2, size.y / 2, 0), at + Vector3(-size.x / 2, -size.y / 2, 0), at + Vector3(size.x / 2, -size.y / 2, 0)],
		[at + Vector3(0, 0, half * 1.15), at + Vector3(0, -0.1, half * 1.15), at + Vector3(0, -0.1, half * 1.15), at + Vector3(0, 0, half * 1.15)]], flat_colour(DEEP))
	seam(at + Vector3(-size.x / 2, size.y / 2, 0), at + Vector3(0, size.y / 2, -half * 1.15), 2.0)
	seam(at + Vector3(size.x / 2, size.y / 2, 0), at + Vector3(0, size.y / 2, -half * 1.15), 2.0)

## Goods travel as identical sealed crystals.
func crate(at: Vector3, size: Vector3, i: int) -> void:
	var h := Vector3(0, size.y * 0.62, 0)
	shard(at - h, at + h, minf(size.x, size.z) * 0.5, 0.5, 6, HIDE if i % 3 else MID)
	if i % 3 == 0:
		pane(at + Vector3(0, 0, -minf(size.x, size.z) * 0.52), Vector3(size.x * 0.12, 0, 0), Vector3(0, size.y * 0.08, 0), Vector3.FORWARD, RED)

func mount(at: Vector3, s: float, up := 1.0, dir := Vector3.FORWARD) -> void:
	var from := at + Vector3(0, s * 0.9 * up, 0)
	shard(from - dir * s * 1.2, from + dir * s * 2.9, s * 0.75, 0.3, 4, HIDE, PI / 4.0)
	seam(from + dir * s * 3.1, from + dir * s * 3.7, s * 0.14)
	eye(at + Vector3(0, s * 0.2 * up, 0) - dir * s * 0.2, s * 0.45, Vector3(0, up, 0), false)

func light(at: Vector3, size: float) -> void:
	lamp(at, RED, size)

func flame(at: Vector3, r: float) -> void:
	lamp(at, RED, r)
	lamp(at + Vector3(0, r * 0.6, 0), CORE, r * 0.65)
	lamp(at + Vector3(0, r * 1.2, 0), RED, r * 0.45)

func smoke(at: Vector3, r: float) -> void:
	halo(at, r * 0.9, r * 0.08, Vector3.UP)
	lamp(at, RED, r * 0.8)

func spark(at: Vector3, r: float) -> void:
	lamp(at, CORE, r)

func mouth(at: Vector3, w: float, h: float, out: Vector3) -> void:
	var at2 := at + out * 8
	var pts := _around(at2, out, h * 1.15, 6, 0.0)
	for k in 6:
		_beam(pts[k], pts[(k + 1) % 6], h * 0.16, EDGE)
		tri(at2, pts[k], pts[(k + 1) % 6], RED if k % 2 else BLOOD, at2 - out * 10, "glow")
	lamps.append([at + out * 24, RED, w * 0.7])

func emitter(at: Vector3, s: float) -> void:
	shard(at + Vector3(0, -s * 1.4, 0), at + Vector3(0, s * 1.4, 0), s * 0.55, 0.5, 4, MID)
	lamp(at + Vector3(0, s * 1.5, 0), RED, s * 0.6)

func flourish(at: Vector3, s: float) -> void:
	eye(at + Vector3(0, s * 0.8, 0), s * 0.75, Vector3.FORWARD)
	halo(at + Vector3(0, s * 0.8, 0), s * 1.15, s * 0.05, Vector3.BACK, 6, PI / 6.0)
