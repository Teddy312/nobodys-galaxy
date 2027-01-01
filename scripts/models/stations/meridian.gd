extends "res://scripts/models/meridian.gd"

var kind := ""
const SIGNS := {"refinery": "REFINED\nFOR YOU", "factory": "MADE BY\nMERIDIAN", "shipyard": "NEW SHIPS\n0% DOWN",
	"wharf": "TRADE IN\nTODAY", "equipment_dock": "UPGRADE\nNOW!", "trading": "BUY SELL\nSAVE", "defence": "SECURED BY\nMERIDIAN"}

func big_ship() -> String: return "underwriter"
func medium_ship() -> String: return "warden"
func small_ship() -> String: return "broker"
func freighter() -> String: return "dividend"

func hauler() -> String: return "bulkline"

func capital_ship() -> String: return "prospectus"

func ship(name: String, cut := AABB()) -> Node3D:
	var b = get_script().new()
	b.rng.seed = 11
	if cut.size != Vector3.ZERO:
		b.cuts = [cut]
	return b.call(name)

func fire_colours() -> Array:
	return [Color("#ff7a2a"), Color("#ffd470")]

func core(z0: float, z1: float, r: float, y: float) -> void:
	var t := minf(70.0, (z1 - z0) * 0.22)
	hull([[z0, r * 0.6, r * 0.5, r * 0.5], [z0 + t, r, r * 0.8, r * 0.8], [z1 - t, r, r * 0.8, r * 0.8], [z1, r * 0.55, r * 0.45, r * 0.45]], [1], y)
	strips(r + 0.4, [y - r * 0.15, y + r * 0.15], z0 + t, z1 - t, int((z1 - z0) / 12.0), 4, 6)

func gate(z: float, w: float, h: float, y := 0.0) -> void:
	hull([[z, w * 1.5, h * 1.7, h * 1.7], [z + 40, w * 1.75, h * 2.0, h * 2.0], [z + 120, w * 1.5, h * 1.7, h * 1.7]], [0], y)
	door(Vector3(0, y, z), w, h, BLUE, CYAN)

func column(base: Vector3, r: float, h: float) -> void:
	drum(base, [[0.0, r * 0.7], [h * 0.1, r], [h * 0.9, r], [h, r * 0.55]], [GREY, WHITE, BLUE])
	ringlights(base, r, [h * 0.35, h * 0.65], minf(r * 0.05, 6.0), minf(r * 0.07, 8.0))

func trim(at: Vector3, r: float) -> void:
	drum(at, [[-r * 0.07, r], [r * 0.07, r]], [BLUE])

func store(at: Vector3, r: float, i: int) -> void:
	ball(at, r, WHITE, [BLUE, LEMON, MINT][i % 3])

func strut(a: Vector3, b: Vector3, w: float) -> void:
	_beam(a, b, w, GREY if w < 20 else WHITE)
	if w >= 20:
		_beam(a + Vector3(0, w * 0.52, 0), b + Vector3(0, w * 0.52, 0), w * 0.2, BLUE)

func rib(a: Vector3, b: Vector3, w: float) -> void:
	_beam(a, b, w, NAVY if w > 10 else GREY)

func deck(at: Vector3, size: Vector3) -> void:
	box(at, size, NAVY)
	box(at + Vector3(0, size.y * 0.5, 0), Vector3(size.x * 1.02, size.y * 0.15, size.z * 0.12), BLUE)

func crate(at: Vector3, size: Vector3, i: int) -> void:
	box(at, size, [BLUE, WHITE, LEMON, WHITE, MINT, PINK, GREY, WHITE][i % 8])
	box(at + Vector3(0, 0, -size.z * 0.51), Vector3(size.x * 0.7, size.y * 0.7, 1), NAVY)

func mount(at: Vector3, s: float, up := 1.0, dir := Vector3.FORWARD) -> void:
	blister(at, s, up)
	var from := at + Vector3(0, s * 0.45 * up, 0)
	for k in [-0.3, 0.3]:
		var side: Vector3 = dir.cross(Vector3.UP) * k * s
		_beam(from + side, from + side + dir * s * 2.6, s * 0.18, NAVY)

func light(at: Vector3, size: float) -> void:
	lamp(at, CYAN, size)

func flame(at: Vector3, r: float) -> void:
	lamp(at, Color("#ff8a2a"), r)
	lamp(at + Vector3(0, r * 0.6, 0), Color("#ffc25c"), r * 0.65)
	lamp(at + Vector3(0, r * 1.2, 0), Color("#ff5a2a"), r * 0.45)

func smoke(at: Vector3, r: float) -> void:
	lamp(at, CYAN, r * 0.8)

func spark(at: Vector3, r: float) -> void:
	lamp(at, Color("#bfe6ff"), r)

func mouth(at: Vector3, w: float, h: float, out: Vector3) -> void:
	var side := Vector3(0, 0, 1)
	box(at - out * 3, Vector3(14, h * 2.3, w * 2.3), WHITE)
	pane(at + out * 5, side * w, Vector3(0, h, 0), out, Color("#ffae4c"))
	for k in [-0.35, 0.35]:
		box(at + out * 6 + side * w * k, Vector3(3, h * 2, w * 0.08), NAVY)
	box(at + Vector3(0, h * 1.15, 0), Vector3(20, h * 0.2, w * 2.4), BLUE)
	lamp(at + out * 20, Color("#ff9a3a"), w * 0.7)

func emitter(at: Vector3, s: float) -> void:
	hoop(at, s * 0.8, s * 0.3, s * 0.4, WHITE, BLUE, Vector3.UP, 16)
	lamp(at, CYAN, s * 0.9)

func flourish(at: Vector3, s: float) -> void:
	var p := at + Vector3(0, s * 1.2, 0)
	advert(p, s * 4.6, s * 1.5, Vector3.FORWARD, SIGNS[kind], PINK if kind in ["shipyard", "equipment_dock"] else BLUE)
	for x in [-1.5, 1.5]:
		_beam(at + Vector3(x * s, -s * 0.2, 0), p + Vector3(x * s, -s * 0.5, 2), s * 0.12, GREY)
