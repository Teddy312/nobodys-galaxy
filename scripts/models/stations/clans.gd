extends "res://scripts/models/clans.gd"

func big_ship() -> String: return "warhorse"
func medium_ship() -> String: return "mastiff"
func small_ship() -> String: return "magpie"
func freighter() -> String: return "packrat"

func hauler() -> String: return "caravan"

func capital_ship() -> String: return "wanderer"

func ship(name: String, cut := AABB()) -> Node3D:
	var b = get_script().new()
	b.rng.seed = 11
	if cut.size != Vector3.ZERO:
		b.cuts = [cut]
	return b.call(name)

func fire_colours() -> Array:
	return [Color("#ff6a1a"), Color("#ffc25c")]

func core(z0: float, z1: float, r: float, y: float) -> void:
	var t := minf(60.0, (z1 - z0) * 0.2)
	var m := (z0 + z1) / 2.0
	hull([[z0, r * 0.6, r * 0.55, r * 0.55], [z0 + t, r, r * 0.8, r * 0.8], [m, r, r * 0.8, r * 0.8]], OCHRE, y, 0, 8, 0.35)
	hull([[m, r * 0.9, r * 0.75, r * 0.75], [z1 - t, r, r * 0.8, r * 0.8], [z1, r * 0.55, r * 0.45, r * 0.45]], [TEAL, RUST, STEEL][int(r) % 3], y, 0, 8, 0.35)
	scraps(Vector3(0, y, m), Vector3(r * 0.9, r * 0.75, (z1 - z0) * 0.42), int((z1 - z0) / 18.0), r * 0.22)
	ports(r + 0.4, y, z0 + t, z1 - t, int((z1 - z0) / 20.0), 5, 5, 0.6)

func gate(z: float, w: float, h: float, y := 0.0) -> void:
	hull([[z, w * 1.5, h * 1.7, h * 1.7], [z + 40, w * 1.75, h * 2.0, h * 2.0], [z + 120, w * 1.6, h * 1.8, h * 1.8]], RUST, y, 0)
	door(Vector3(0, y, z), w, h, HAZARD, BURN)
	hazard(Vector3(0, y + h * 1.45, z - 1), Vector3(w, 0, 0), Vector3(0, h * 0.16, 0), Vector3.FORWARD, 12)

func column(base: Vector3, r: float, h: float) -> void:
	var cols := [OCHRE, STEEL, RUST, BONE, TEAL, OLIVE]
	var n := 3 if h > 250 else 2
	for i in n:
		var rings := []
		var rr := r * (1.0 - 0.08 * (i % 2))
		for s: Array in [[h * i / n, rr * 0.9], [h * i / n + h * 0.03, rr], [h * (i + 1) / n - h * 0.03, rr], [h * (i + 1) / n, rr * 0.9]]:
			var pts := []
			for k in 10:
				var a := TAU * k / 10.0
				pts.append(base + Vector3(cos(a) * s[1], s[0], sin(a) * s[1]))
			rings.append(pts)
		var col: Color = cols[(i + int(absf(base.x + base.z) / 7.0)) % cols.size()]
		loft(rings, flat_colour(col))
	for i in int(r / 5.0):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		pane(base + out * r * 1.01 + Vector3(0, rng.randf_range(0.1, 0.9) * h, 0), Vector3(-out.z, 0, out.x) * 4.0, Vector3(0, 5, 0), out, LAMP)

func trim(at: Vector3, r: float) -> void:
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		_beam(at + Vector3(cos(a), 0, sin(a)) * r * 0.93, at + Vector3(cos(b), 0, sin(b)) * r * 0.93, r * 0.1, SOOT)

func store(at: Vector3, r: float, i: int) -> void:
	tank(at, r * 0.75, r * 2.1, [RUST, TEAL, BONE][i % 3])

func strut(a: Vector3, b: Vector3, w: float) -> void:
	if w < 12:
		_beam(a, b, w, STEEL)
	else:
		truss(a, b, w * 1.15, HAZARD if w in [70.0, 59.5, 32.0, 27.2] else STEEL)

func rib(a: Vector3, b: Vector3, w: float) -> void:
	_beam(a, b, w, RUST)

func deck(at: Vector3, size: Vector3) -> void:
	box(at, size, SOOT)
	for i in int(size.x * size.z / 2600.0) + 2:
		box(at + Vector3(rng.randf_range(-0.38, 0.38) * size.x, size.y * 0.52, rng.randf_range(-0.38, 0.38) * size.z),
			Vector3(size.x * 0.22, size.y * 0.15, size.z * 0.18), any())

func crate(at: Vector3, size: Vector3, i: int) -> void:
	box(at, size * Vector3(rng.randf_range(0.85, 1.0), rng.randf_range(0.8, 1.0), rng.randf_range(0.85, 1.0)), PATCH[i % PATCH.size()],
		Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)))
	box(at, Vector3(size.x * 1.03, size.y * 0.1, size.z * 1.03), SOOT)

func mount(at: Vector3, s: float, up := 1.0, dir := Vector3.FORWARD) -> void:
	box(at + Vector3(0, s * 0.25 * up, 0), Vector3(s * 2, s * 0.5, s * 2), SOOT)
	box(at + Vector3(0, s * 0.85 * up, 0), Vector3(s * 1.5, s * 0.7, s * 1.4), any())
	for k in [-0.3, 0.3]:
		var from: Vector3 = at + Vector3(0, s * 0.9 * up, 0) + dir.cross(Vector3.UP) * k * s
		_beam(from, from + dir * s * 2.7, s * 0.2, SOOT)

func light(at: Vector3, size: float) -> void:
	lamp(at, LAMP, size)

func flame(at: Vector3, r: float) -> void:
	lamp(at, BURN, r)
	lamp(at + Vector3(0, r * 0.6, 0), Color("#ffc25c"), r * 0.65)
	lamp(at + Vector3(0, r * 1.2, 0), Color("#ff5a2a"), r * 0.45)

func smoke(at: Vector3, r: float) -> void:
	lamp(at, BURN, r * 0.9)

func spark(at: Vector3, r: float) -> void:
	lamp(at, Color("#bfe6ff"), r)

func mouth(at: Vector3, w: float, h: float, out: Vector3) -> void:
	var side := Vector3(0, 0, 1)
	box(at - out * 3, Vector3(14, h * 2.3, w * 2.3), any())
	pane(at + out * 5, side * w, Vector3(0, h, 0), out, Color("#ff7a2a"))
	for k in [-0.5, 0.0, 0.5]:
		box(at + out * 6 + side * w * k, Vector3(3, h * 2, w * 0.08), SOOT)
	hazard(at + Vector3(0, h * 1.25, 0) + out * 6, side * w, Vector3(0, h * 0.14, 0), out, 10)
	lamp(at + out * 20, BURN, w * 0.7)

func emitter(at: Vector3, s: float) -> void:
	box(at, Vector3(s, s * 1.2, s), any())
	mount(at + Vector3(0, s * 0.5, 0), s * 0.35, 1.0, Vector3(at.x, 0, at.z).normalized())
	lamp(at + Vector3(0, -s, 0), LAMP, s * 0.6)

func flourish(at: Vector3, s: float) -> void:
	pennant(at + Vector3(-s * 0.7, 0, 0), s * 2.0, RUST)
	pennant(at + Vector3(s * 0.7, 0, 10), s * 1.4, HAZARD)
	sail(at + Vector3(s * 0.9, 0, 30), Vector3(s * 2.0, s * 1.2, 0), Vector3(0, 0, s * 2.0), 4, 4)
