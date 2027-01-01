extends "res://scripts/models/mandate.gd"

func big_ship() -> String: return "justiciar"
func medium_ship() -> String: return "halberd"
func small_ship() -> String: return "lancer"
func freighter() -> String: return "quartermaster"

func hauler() -> String: return "legion"

func capital_ship() -> String: return "exodus"

func ship(name: String, cut := AABB()) -> Node3D:
	var b = get_script().new()
	b.rng.seed = 11
	if cut.size != Vector3.ZERO:
		b.cuts = [cut]
	return b.call(name)

func fire_colours() -> Array:
	return [Color("#ff7a2a"), Color("#ffd470")]

func core(z0: float, z1: float, r: float, y: float) -> void:
	var t := minf(40.0, (z1 - z0) * 0.15)
	hull([[z0, r * 0.75, r * 0.55, r * 0.55], [z0 + t, r, r * 0.75, r * 0.75], [z1 - t, r, r * 0.75, r * 0.75], [z1, r * 0.65, r * 0.5, r * 0.5]], [1], y)
	decks(r + 0.4, [y - r * 0.25, y + r * 0.2], z0 + t, z1 - t, int((z1 - z0) / 14.0), 4, 6)

func gate(z: float, w: float, h: float, y := 0.0) -> void:
	hull([[z, w * 1.6, h * 1.8, h * 1.8], [z + 40, w * 1.85, h * 2.1, h * 2.1], [z + 120, w * 1.85, h * 2.1, h * 2.1]], [0], y)
	door(Vector3(0, y, z), w, h, BRASS, AMBER)

func column(base: Vector3, r: float, h: float) -> void:
	_stack(base, [[0.0, r * 0.8], [h * 0.08, r], [h * 0.92, r], [h, r * 0.65]], [IRON, IVORY, BRASS])
	_ringlights(base, r, 8, [h * 0.35, h * 0.65], minf(r * 0.06, 6.0), minf(r * 0.08, 8.0))

func trim(at: Vector3, r: float) -> void:
	_stack(at, [[-r * 0.08, r], [r * 0.08, r]], [RED])

func store(at: Vector3, r: float, _i: int) -> void:
	_stack(at, [[-r, r * 0.45], [-r * 0.6, r * 0.95], [r * 0.6, r * 0.95], [r, r * 0.45]], [STONE, IVORY, STONE])
	trim(at, r)

func strut(a: Vector3, b: Vector3, w: float) -> void:
	_beam(a, b, w, IRON if w < 20 else STONE)
	if w >= 20:
		_beam(a + Vector3(0, w * 0.52, 0), b + Vector3(0, w * 0.52, 0), w * 0.18, BRASS)

func rib(a: Vector3, b: Vector3, w: float) -> void:
	_beam(a, b, w, IRON)

func deck(at: Vector3, size: Vector3) -> void:
	box(at, size, IRON)
	box(at + Vector3(0, size.y * 0.5, 0), Vector3(size.x * 1.02, size.y * 0.15, size.z * 0.12), RED)

func crate(at: Vector3, size: Vector3, i: int) -> void:
	box(at, size, [STONE, RED, IVORY, IRON][i % 4])
	box(at + Vector3(0, size.y * 0.51, 0), Vector3(size.x * 1.02, 3, size.z * 0.15), BRASS)

func mount(at: Vector3, s: float, up := 1.0, dir := Vector3.FORWARD) -> void:
	turret(at, s, 2, up, dir.z > 0.1)
	if absf(dir.x) > 0.1:
		for k in [-0.35, 0.35]:
			var from := at + Vector3(0, s * 0.55 * up, k * s)
			_beam(from, from + Vector3(signf(dir.x), 0, 0) * s * 2.8, s * 0.2, IRON)

func light(at: Vector3, size: float) -> void:
	lamp(at, AMBER, size)

func flame(at: Vector3, r: float) -> void:
	lamp(at, Color("#ff8a2a"), r)
	lamp(at + Vector3(0, r * 0.6, 0), Color("#ffc25c"), r * 0.65)
	lamp(at + Vector3(0, r * 1.2, 0), Color("#ff5a2a"), r * 0.45)

func smoke(at: Vector3, r: float) -> void:
	lamp(at, DRIVE, r * 0.8)

func spark(at: Vector3, r: float) -> void:
	lamp(at, Color("#bfe6ff"), r)

func mouth(at: Vector3, w: float, h: float, out: Vector3) -> void:
	var side := Vector3(0, 0, 1)
	box(at - out * 3, Vector3(14, h * 2.3, w * 2.3), IRON)
	pane(at + out * 5, side * w, Vector3(0, h, 0), out, Color("#ff9a3c"))
	for k in [-0.35, 0.35]:
		box(at + out * 6 + side * w * k, Vector3(3, h * 2, w * 0.08), IRON)
	box(at + Vector3(0, h * 1.15, 0), Vector3(20, h * 0.2, w * 2.4), BRASS)
	lamp(at + out * 20, Color("#ff8a2a"), w * 0.7)

func emitter(at: Vector3, s: float) -> void:
	_stack(at, [[-s, s * 0.2], [-s * 0.3, s * 0.6], [s * 0.3, s * 0.6], [s, s * 0.2]], [IRON, BRASS, IRON])
	lamp(at + Vector3(0, s * 1.2, 0), AMBER, s * 0.7)

func flourish(at: Vector3, s: float) -> void:
	sun(at, s, Vector3.FORWARD)
