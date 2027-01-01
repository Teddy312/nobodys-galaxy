## Meridian Combine: a league of corporations. Glossy white rounded hulls,
## snap-on modules (repairs by subscription), ring-ducted drives, corporate blue,
## and advert boards on anything with room for one. Cool blue light.
extends "faction_kit.gd"

const MODELS := ["broker", "parcel", "warden", "dividend", "underwriter", "bulkline", "chairman", "prospectus",
	"exchange", "service_depot", "drill_rig", "rest_stop", "meridian_prime", "miner"]
const HUB := "meridian_prime"

const WHITE := Color("#d9dee8")
const GREY := Color("#99a3b4")
const NAVY := Color("#2c3652")
const BLUE := Color("#2176d9")
const CYAN := Color("#63dcff")
const PINK := Color("#ff5fa2")
const LEMON := Color("#ffd84a")
const MINT := Color("#5ee39a")
const PALE := Color("#cfeeff")

## A 3x5 pixel alphabet for the adverts, rows top to bottom.
const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "K": "101101110101101", "L": "100100100100111", "M": "101111111101101",
	"N": "110101101101101", "O": "010101101101010", "P": "110101110100100", "R": "110101110101101",
	"S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010",
	"W": "101101111111101", "X": "101101010101101", "Z": "111001010100111", "Y": "101101010010010", "+": "000010111010000",
	"!": "010010010000010", "?": "110001010000010", "0": "111101101101111", "1": "010110010010111",
	"2": "110001010100111", "4": "101101111001001", "7": "111001010010010", "%": "101001010100101"}


# ---------------------------------------------------------------- parts

## Smooth rounded hull through [z, half width, top, bottom] stations. White above,
## grey below, navy keel, blue on the flanks of the stretches in "banded".
func hull(stations: Array, banded := [], y := 0.0, x := 0.0) -> void:
	var rings := []
	for s: Array in stations:
		rings.append(ring(Vector3(x, y, s[0]), s[1], s[2], s[3], 12))
	loft(rings, func(i: int, k: int) -> Color:
		if k in [8, 9]:
			return NAVY
		if i in banded and k in [11, 5]:
			return BLUE
		return GREY if k >= 6 and k <= 10 else WHITE)


## A ball-ended tank or pod lying along Z.
func pod(at: Vector3, r: float, length: float, color: Color, band := BLUE) -> void:
	var h := length / 2.0
	tube(at.x, at.y, [[at.z - h, r * 0.45], [at.z - h * 0.75, r * 0.9], [at.z - h * 0.45, r], [at.z - h * 0.2, r],
		[at.z + h * 0.45, r], [at.z + h * 0.75, r * 0.9], [at.z + h, r * 0.45]],
		func(i: int, _k: int) -> Color: return band if i == 2 else color, 10)


## A round tank.
func ball(at: Vector3, r: float, color: Color, band := BLUE) -> void:
	var rings := []
	for a: float in [-1.4, -0.9, -0.45, -0.1, 0.1, 0.45, 0.9, 1.4]:
		rings.append(ring(at + Vector3(0, 0, sin(a) * r), cos(a) * r, cos(a) * r, cos(a) * r, 12))
	loft(rings, func(i: int, _k: int) -> Color: return band if i == 3 else color)


## A ring (torus) round an axis: the way the Combine builds ducts and habitats.
func hoop(at: Vector3, radius: float, thick: float, deep: float, color: Color, inner: Color,
		axis := Vector3.BACK, segs := 36) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var section := [Vector2(-0.5, -0.25), Vector2(-0.25, -0.5), Vector2(0.25, -0.5), Vector2(0.5, -0.25),
		Vector2(0.5, 0.25), Vector2(0.25, 0.5), Vector2(-0.25, 0.5), Vector2(-0.5, 0.25)]  # (out, along)
	for i in segs:
		var a := TAU * i / segs
		var b := TAU * (i + 1) / segs
		var o1 := u * cos(a) + v * sin(a)
		var o2 := u * cos(b) + v * sin(b)
		var centre := at + (o1 + o2) / 2.0 * radius
		for k in 8:
			var p: Vector2 = section[k]
			var q: Vector2 = section[(k + 1) % 8]
			quad(at + o1 * (radius + p.x * thick) + axis * p.y * deep, at + o1 * (radius + q.x * thick) + axis * q.y * deep,
				at + o2 * (radius + q.x * thick) + axis * q.y * deep, at + o2 * (radius + p.x * thick) + axis * p.y * deep,
				inner if k in [7, 0] else color, centre)


## Lights round a hoop whose axis is Z.
func hoop_lights(at: Vector3, radius: float, deep: float, count: int, size: float) -> void:
	for i in count:
		var a := TAU * i / count
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		for face in [-1.0, 1.0]:
			if rng.randf() < 0.75:
				pane(at + out * radius + Vector3(0, 0, face * (deep / 2.0 + size * 0.1)), side * size, out * size * 0.6,
					Vector3(0, 0, face), PALE if rng.randf() < 0.8 else LEMON)


## Ducted drive: a hot nozzle inside a floating ring.
func duct(at: Vector3, r: float) -> void:
	drive(at, r, r * 2.4, WHITE, BLUE, CYAN)
	hoop(at + Vector3(0, 0, -r * 0.5), r * 1.55, r * 0.36, r * 1.3, WHITE, BLUE, Vector3.BACK, 16)
	for i in 3:
		var a := PI / 2.0 + TAU * i / 3.0
		_beam(at + Vector3(0, 0, -r * 0.5), at + Vector3(cos(a) * r * 1.5, sin(a) * r * 1.5, -r * 0.5), r * 0.16, GREY)


## An advert board of width "w" and height "h" on an upright face looking "out".
func advert(at: Vector3, w: float, h: float, out: Vector3, text: String, bg: Color, ink := Color("#ffffff")) -> void:
	var right := Vector3.UP.cross(out).normalized()
	var turn := Basis(right, Vector3.UP, out)
	box(at, Vector3(w * 1.08, h * 1.16, h * 0.08), NAVY, turn)
	var face := at + out * h * 0.06
	pane(face, right * w / 2.0, Vector3(0, h / 2.0, 0), out, bg.darkened(0.25))
	var lines := text.split("\n")
	var longest := 1
	for l in lines:
		longest = maxi(longest, l.length())
	var cell := minf(w * 0.9 / (longest * 4 - 1), h * 0.84 / (lines.size() * 6 - 1))
	var top := (lines.size() * 6 - 1) * cell / 2.0
	for n in lines.size():
		var line: String = lines[n]
		var left := -(line.length() * 4 - 1) * cell / 2.0
		for c in line.length():
			if not FONT.has(line[c]):
				continue
			var bits: String = FONT[line[c]]
			for i in 15:
				if bits[i] == "1":
					var p := face + out * h * 0.02 + right * (left + (c * 4 + i % 3 + 0.5) * cell) \
						+ Vector3(0, top - (n * 6 + i / 3 + 0.5) * cell, 0)
					pane(p, right * cell * 0.52, Vector3(0, cell * 0.52, 0), out, ink)
	for s in [-1.0, 1.0]:
		lamp(face + right * s * w * 0.54 + Vector3(0, h * 0.58, 0), bg, h * 0.18)


## The same board on both flanks.
func adverts(x: float, y: float, z: float, w: float, h: float, text: String, bg: Color, ink := Color("#ffffff")) -> void:
	for s in [-1.0, 1.0]:
		advert(Vector3(s * x, y, z), w, h, Vector3(s, 0, 0), text, bg, ink)


## The Combine's mark: a globe's meridians.
func mark(at: Vector3, r: float, axis: Vector3) -> void:
	hoop(at, r, r * 0.22, r * 0.14, BLUE, BLUE, axis, 20)
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK).normalized()
	var v := axis.cross(u).normalized()
	for k in 20:
		var a := TAU * k / 20.0
		var b := TAU * (k + 1) / 20.0
		_beam(at + u * cos(a) * r * 0.42 + v * sin(a) * r, at + u * cos(b) * r * 0.42 + v * sin(b) * r, r * 0.14, BLUE)


## Unbroken strips of cool light along both flanks.
func strips(x: float, ys: Array, z0: float, z1: float, count: int, w: float, h: float, share := 0.85) -> void:
	for y: float in ys:
		for s in [-1.0, 1.0]:
			windows(Vector3(s * x, y, z0), Vector3(s * x, y, z1), count, w, h, Vector3(s, 0, 0), PALE, share)


## A rounded glass bridge or canopy.
func bubble(at: Vector3, rx: float, ry: float, length: float) -> void:
	var rings := []
	var h := length / 2.0
	for s: Array in [[-1.0, 0.25], [-0.7, 0.75], [-0.25, 1.0], [0.3, 0.95], [0.75, 0.7], [1.0, 0.3]]:
		rings.append(ring(at + Vector3(0, 0, s[0] * h), rx * s[1], ry * s[1], ry * 0.3, 10))
	loft(rings, flat_colour(Color("#2c86c4")), "glass")


## A small blister turret: the Combine hides its guns under white domes.
func blister(at: Vector3, s: float, up := 1.0) -> void:
	var rings := []
	for p: Array in [[0.0, 1.1], [0.35, 1.0], [0.75, 0.65], [0.95, 0.25]]:
		var r := []
		for k in 10:
			var a := TAU * k / 10.0
			r.append(at + Vector3(cos(a) * s * p[1], p[0] * s * up, sin(a) * s * p[1]))
		rings.append(r)
	loft(rings, func(i: int, _k: int) -> Color: return NAVY if i == 0 else WHITE)
	for x in [-0.3, 0.3]:
		_beam(at + Vector3(x * s, 0.45 * s * up, -s * 0.5), at + Vector3(x * s, 0.45 * s * up, -s * 2.1), s * 0.18, NAVY)
	lamp(at + Vector3(0, s * up, 0), CYAN, s * 0.35)


func _nav(w: float, z: float, size: float) -> void:
	lamp(Vector3(-w, 0, z), Color("#ff4048"), size)
	lamp(Vector3(w, 0, z), Color("#40ff80"), size)


# ---------------------------------------------------------------- small

## Broker fighter, about 24 m.
func broker() -> Node3D:
	uv_scale = 6.0
	hull([[-13, 0.3, 0.25, 0.3], [-9, 1.3, 0.8, 0.9], [-3, 2.1, 1.3, 1.4], [3, 2.0, 1.3, 1.4], [7.5, 1.1, 0.8, 0.8]], [2, 3])
	bubble(Vector3(0, 1.0, -4.5), 1.25, 1.4, 8.0)
	for s in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		plate([Vector3(1.6, 0, -2) * m, Vector3(5.4, 0, 1.5) * m, Vector3(5.4, 0, 5.5) * m, Vector3(1.6, 0, 4.5) * m],
			Vector3(0, 0.45, 0), WHITE, BLUE)
		duct(Vector3(6.8 * s, 0, 8.0), 1.15)
		_beam(Vector3(4.6 * s, 0, 3.5), Vector3(6.8 * s, 0, 6.8), 0.7, GREY)
		pod(Vector3(3.6 * s, -0.8, -1.0), 0.55, 9.0, GREY)
		_beam(Vector3(3.6 * s, -0.8, -7.5), Vector3(3.6 * s, -0.8, -5.0), 0.25, NAVY)
	duct(Vector3(0, 0.2, 9.6), 1.0)
	var fin := [Vector3(0, 1.0, 2.5), Vector3(0, 4.6, 6.0), Vector3(0, 4.6, 7.8), Vector3(0, 1.0, 7.0)]
	plate(fin, Vector3(0.3, 0, 0), BLUE, WHITE)
	_nav(8.6, 7.4, 0.7)
	return finish()


## Parcel courier, about 34 m, carrying other people's mail and ads.
func parcel() -> Node3D:
	uv_scale = 6.0
	hull([[-17, 0.8, 0.6, 0.6], [-13, 2.4, 1.8, 1.6], [-8, 2.6, 2.0, 1.7], [-5, 1.2, 1.0, 1.0], [10, 1.2, 1.0, 1.0],
		[13, 2.0, 1.5, 1.4], [15, 1.4, 1.0, 1.0]], [1])
	bubble(Vector3(0, 1.3, -11.5), 1.6, 1.5, 7.0)
	# The snap-on cargo box, as wide as the ship, sold by the month.
	box(Vector3(0, 0, 2.5), Vector3(7.0, 4.6, 12.0), WHITE)
	box(Vector3(0, 2.4, 2.5), Vector3(7.2, 0.3, 12.2), BLUE)
	adverts(3.65, 0, 2.5, 10.5, 3.4, "WE\nDELIVER", BLUE)
	for z in [-3.8, 8.8]:
		hoop(Vector3(0, 0, z), 3.2, 0.7, 0.8, GREY, NAVY, Vector3.BACK, 12)
	for s in [-1.0, 1.0]:
		_beam(Vector3(s * 1.0, 0, 12), Vector3(s * 4.0, 0, 13), 0.6, GREY)
		duct(Vector3(s * 4.4, 0, 16.0), 1.2)
	_nav(6.2, 14.6, 0.7)
	return finish()


# ---------------------------------------------------------------- medium

## Warden security gunship, about 90 m: fleets for hire.
func warden() -> Node3D:
	uv_scale = 16.0
	hull([[-45, 2, 1.5, 2], [-36, 8, 4, 5], [-18, 12, 6, 7], [10, 13, 7, 7.5], [28, 10, 6, 6], [36, 6, 4, 4]], [2, 3])
	bubble(Vector3(0, 5.5, -18), 4.5, 5.0, 22.0)
	blister(Vector3(0, 7.0, 8), 4.6)
	blister(Vector3(0, -6.8, -18), 3.4, -1.0)
	for s in [-1.0, 1.0]:
		plate([Vector3(10 * s, 0, -6), Vector3(21 * s, -1, 8), Vector3(21 * s, -1, 22), Vector3(10 * s, 0, 24)],
			Vector3(0, 2.4, 0), WHITE, BLUE)
		pod(Vector3(s * 22, -1, 10), 4.2, 36, WHITE)
		blister(Vector3(s * 22, 3.0, 4), 2.6)
		duct(Vector3(s * 22, -1, 33), 3.4)
	duct(Vector3(0, 0, 44), 5.0)
	advert(Vector3(-11.0, 9.5, 17), 22, 8, Vector3.LEFT, "SAFE?\nSUBSCRIBE", NAVY, CYAN)
	advert(Vector3(11.0, 9.5, 17), 22, 8, Vector3.RIGHT, "SAFE?\nSUBSCRIBE", NAVY, CYAN)
	_nav(27, 12, 2.0)
	return finish()


## Dividend freighter, about 160 m: standard containers clipped round a spine.
func dividend() -> Node3D:
	uv_scale = 18.0
	hull([[-82, 3, 3, 3], [-74, 10, 8, 8], [-60, 11, 9, 8], [-54, 4, 4, 4]], [1])
	bubble(Vector3(0, 7.0, -68), 6.0, 5.5, 18.0)
	tube(0, 0, [[-55, 3.5], [52, 3.5]], flat_colour(GREY), 10)
	var cols := [BLUE, WHITE, GREY, WHITE, LEMON, WHITE, MINT, WHITE]
	for i in 4:
		var z := -40.0 + i * 25.0
		hoop(Vector3(0, 0, z - 11.8), 7.0, 2.4, 1.6, NAVY, NAVY, Vector3.BACK, 16)
		for s in [-1.0, 1.0]:
			for t in [-1.0, 1.0]:
				var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
				box(Vector3(s * 9.5, t * 7.5, z), Vector3(11, 11, 21), c)
				box(Vector3(s * 9.5, t * 7.5, z - 10.7), Vector3(8, 8, 0.6), NAVY)
	adverts(15.4, 7.5, -2.5, 46, 9, "MERIDIAN FREIGHT", BLUE)
	hull([[52, 6, 6, 6], [60, 17, 13, 13], [72, 17, 13, 13], [78, 9, 7, 7]], [1])
	for s in [-1.0, 1.0]:
		duct(Vector3(s * 8, 0, 85), 4.6)
		mark(Vector3(s * 17.4, 0, 66), 6.0, Vector3(s, 0, 0))
	strips(16.6, [5.0], 61, 71, 8, 0.9, 1.0)
	_nav(20, 60, 2.4)
	return finish()


# ---------------------------------------------------------------- large

## Underwriter destroyer, about 440 m.
func underwriter() -> Node3D:
	uv_scale = 70.0
	hull([[-220, 5, 5, 6], [-190, 22, 13, 16], [-120, 36, 20, 22], [-20, 30, 18, 20], [60, 42, 24, 26],
		[150, 44, 24, 26], [185, 28, 16, 17]], [1, 4])
	# Bridge blister and a sensor hoop round the waist.
	bubble(Vector3(0, 21, 70), 17, 20, 90.0)
	hoop(Vector3(0, 0, -30), 62, 11, 16, WHITE, BLUE)
	hoop_lights(Vector3(0, 0, -30), 62, 16, 60, 2.2)
	for i in 3:
		var a := PI / 2.0 + TAU * i / 3.0
		_beam(Vector3(0, 0, -30), Vector3(cos(a) * 58, sin(a) * 58, -30), 5, GREY)
	for z: float in [-150.0, -105.0, -65.0]:
		blister(Vector3(0, 13.0 if z < -140 else 19.0, z), 11.0)
	for s in [-1.0, 1.0]:
		pod(Vector3(s * 58, -8, 100), 17, 160, WHITE)
		_beam(Vector3(s * 36, -4, 80), Vector3(s * 58, -8, 80), 11, GREY)
		_beam(Vector3(s * 36, -4, 130), Vector3(s * 58, -8, 130), 11, GREY)
		for z: float in [55.0, 100.0, 145.0]:
			blister(Vector3(s * 58, 8, z), 7.0)
		duct(Vector3(s * 58, -8, 195), 13.0)
		strips(s * s * 43.6, [4.0, -5.0], 65, 145, 40, 1.5, 2.0)
		mark(Vector3(s * 35.8, 0, -120), 13.0, Vector3(s, 0, 0))
	duct(Vector3(0, 4, 205), 18.0)
	adverts(76, -8, 100, 92, 17, "INSURED BY\nMERIDIAN", BLUE)
	_nav(78, 150, 7.0)
	return finish()


## Bulkline tanker, about 560 m.
func bulkline() -> Node3D:
	uv_scale = 70.0
	hull([[-270, 8, 10, 10], [-245, 28, 24, 22], [-205, 28, 24, 22], [-190, 12, 12, 12]], [1])
	bubble(Vector3(0, 21, -232), 16, 16, 55.0)
	tube(0, 0, [[-192, 10], [170, 10]], flat_colour(GREY), 10)
	for i in 4:
		var z := -148.0 + i * 92.0
		for s in [-1.0, 1.0]:
			ball(Vector3(s * 44, 0, z), 40.0, WHITE, [BLUE, LEMON, BLUE, MINT][i])
			_beam(Vector3(0, 0, z), Vector3(s * 10, 0, z), 14, NAVY)
		ball(Vector3(0, 34, z + 46), 22.0, GREY)
		hoop(Vector3(0, 0, z + 46), 20, 7, 7, NAVY, NAVY, Vector3.BACK, 14)
	hull([[170, 14, 14, 14], [190, 40, 30, 30], [245, 40, 30, 30], [262, 20, 16, 16]], [1])
	bubble(Vector3(0, 27, 215), 18, 18, 60.0)
	strips(39.5, [8.0, -4.0], 192, 243, 26, 1.5, 2.2)
	# A billboard mast, readable from a long way off.
	_beam(Vector3(0, 30, 200), Vector3(0, 90, 200), 6, GREY)
	advert(Vector3(-2, 92, 200), 120, 38, Vector3.LEFT, "THIRSTY?\nBUY FUEL", PINK)
	advert(Vector3(2, 92, 200), 120, 38, Vector3.RIGHT, "THIRSTY?\nBUY FUEL", PINK)
	for s in [-1.0, 1.0]:
		duct(Vector3(s * 24, 0, 285), 15.0)
	_nav(86, -148, 8.0)
	return finish()


# ---------------------------------------------------------------- capital

## Chairman carrier, about 1.6 km: twin hulls, a great hoop, fighters launching
## from between them.
func chairman() -> Node3D:
	uv_scale = 230.0
	for s in [-1.0, 1.0]:
		var x: float = s * 230.0
		hull([[-780, 14, 16, 16], [-700, 70, 55, 60], [-450, 100, 75, 80], [350, 100, 75, 80], [620, 110, 80, 85], [720, 60, 45, 50]],
			[1, 3], 0.0, x)
		bubble(Vector3(x, 66, -520), 46, 55, 260.0)
		for z: float in [-280.0, -80.0, 120.0]:
			blister(Vector3(x, 73, z), 30.0)
		# Lit launch gallery on the inner face.
		pane(Vector3(x - s * 100.5, -5, -60), Vector3(0, 0, 330), Vector3(0, 32, 0), Vector3(-s, 0, 0), Color("#1a5c86"))
		for i in 9:
			box(Vector3(x - s * 102, -5, -390 + i * 82.0), Vector3(6, 70, 10), NAVY)
		strips(s * s * 0.0 + absf(x) + 99.5, [38.0, -40.0], -440, 340, 110, 4.0, 5.0)
		adverts(absf(x) + 103, -2, -80, 440, 66, "MERIDIAN COMBINE", BLUE)
		for t in [-1.0, 1.0]:
			duct(Vector3(x + t * 48, 0, 790), 38.0)
	# Bridge decks between the hulls, and the boardroom tower.
	for z: float in [-420.0, 280.0]:
		box(Vector3(0, 0, z), Vector3(290, 40, 130), GREY)
		box(Vector3(0, 22, z), Vector3(300, 6, 40), BLUE)
	hull([[200, 40, 30, 20], [240, 74, 50, 30], [380, 74, 50, 30], [430, 40, 30, 20]], [1], 40.0)
	tube(0, 120, [[275, 26], [345, 26]], flat_colour(GREY), 12)
	_beam(Vector3(0, 80, 310), Vector3(0, 240, 310), 34, WHITE)
	bubble(Vector3(0, 250, 300), 76, 50, 170.0)
	hoop(Vector3(0, 0, 500), 330, 42, 60, WHITE, BLUE, Vector3.BACK, 48)
	hoop_lights(Vector3(0, 0, 500), 330, 60, 130, 7.0)
	# Fighters on their way out.
	for i in 7:
		var at := Vector3((i % 3 - 1) * 60.0, -10 + (i % 2) * 24.0, -520.0 - i * 55.0)
		box(at, Vector3(6, 5, 22), WHITE)
		box(at + Vector3(0, 0, 5), Vector3(18, 1.5, 7), BLUE)
		lamp(at + Vector3(0, 0, 14), CYAN, 9)
	_nav(395, 0, 24.0)
	return finish()


## Prospectus colony ship, about 1.9 km: ring towns sold off the plan.
func prospectus() -> Node3D:
	uv_scale = 250.0
	hull([[-900, 24, 24, 24], [-840, 95, 80, 80], [-700, 110, 95, 90], [-640, 45, 45, 45]], [1])
	bubble(Vector3(0, 80, -780), 62, 70, 200.0)
	tube(0, 0, [[-645, 40], [620, 40]], flat_colour(GREY), 12)
	for i in 3:
		var z := -430.0 + i * 370.0
		hoop(Vector3(0, 0, z), 290, 80, 130, WHITE, BLUE, Vector3.BACK, 44)
		hoop_lights(Vector3(0, 0, z), 278, 130, 110, 8.0)
		hoop_lights(Vector3(0, 0, z), 310, 130, 120, 7.0)
		for k in 4:
			var a := PI / 4.0 + PI / 2.0 * k
			_beam(Vector3(0, 0, z), Vector3(cos(a) * 260, sin(a) * 260, z), 24, GREY)
		pod(Vector3(0, 0, z), 78, 160, WHITE)
	for s in [-1.0, 1.0]:
		advert(Vector3(s * 146, 0, 760), 200, 130, Vector3(s, 0, 0), "NEW\nHOMES!", MINT, Color("#10202c"))
		mark(Vector3(s * 112, 0, -740), 50.0, Vector3(s, 0, 0))
	hull([[620, 50, 50, 50], [680, 140, 110, 110], [840, 140, 110, 110], [900, 80, 60, 60]], [1])
	strips(139, [-85.0], 690, 835, 24, 4.0, 6.0)
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			duct(Vector3(s * 68, t * 52, 970), 36.0)
	_nav(335, -60, 26.0)
	return finish()


# ---------------------------------------------------------------- stations

## A drum standing upright: stations of [height, radius].
func drum(centre: Vector3, stations: Array, colours: Array, sides := 16) -> void:
	var rings := []
	for s: Array in stations:
		var r := []
		for k in sides:
			var a := TAU * (k + 0.5) / sides
			r.append(centre + Vector3(cos(a) * s[1], s[0], sin(a) * s[1]))
		rings.append(r)
	loft(rings, func(i: int, _k: int) -> Color: return colours[mini(i, colours.size() - 1)])


func ringlights(centre: Vector3, r: float, ys: Array, w: float, h: float, share := 0.7) -> void:
	for k in 16:
		var a := TAU * (k + 1.0) / 16.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var flat := r * cos(PI / 16.0)
		var half := r * sin(PI / 16.0) * 0.8
		for y: float in ys:
			windows(centre + out * flat - side * half + Vector3(0, y, 0), centre + out * flat + side * half + Vector3(0, y, 0),
				maxi(1, int(half * 2 / (w * 2.0))), w, h, out, PALE, share)


## Exchange: the ordinary trade station, a market deck under a mushroom cap.
func exchange() -> Node3D:
	uv_scale = 130.0
	drum(Vector3.ZERO, [[-90, 90], [-50, 330], [-20, 345], [20, 345], [50, 330], [80, 170]], [GREY, NAVY, BLUE, WHITE, WHITE])
	drum(Vector3.ZERO, [[80, 110], [200, 90], [230, 190], [270, 190], [330, 60]], [GREY, WHITE, BLUE, WHITE])
	drum(Vector3.ZERO, [[-420, 24], [-380, 80], [-260, 60], [-90, 90]], [GREY, WHITE, GREY])
	ringlights(Vector3.ZERO, 345, [-8.0, 8.0], 6, 8)
	ringlights(Vector3.ZERO, 191, [250.0], 6, 9)
	ringlights(Vector3(0, 0, 0), 80, [-340.0, -300.0], 5, 7)
	_beam(Vector3(0, 320, 0), Vector3(0, 450, 0), 10, GREY)
	lamp(Vector3(0, 450, 0), CYAN, 36)
	lamp(Vector3(0, -425, 0), Color("#ff5a6a"), 26)
	hull([[-440, 90, 48, 48], [-415, 110, 60, 60], [-310, 100, 55, 55]], [0])
	door(Vector3(0, 0, -440), 62, 28, BLUE, CYAN)
	# Billboards standing round the deck.
	var texts := ["BUY NOW", "EXCHANGE", "SAVE 20%", "PLAY LOTTO", "BIG DEALS"]
	var tints := [PINK, BLUE, MINT, LEMON, PINK]
	var spots := [-0.95, -0.38, 0.38, 0.95, PI]
	for i in 5:
		var a: float = -PI / 2.0 + spots[i]
		var out := Vector3(cos(a), 0, sin(a))
		advert(out * 372 + Vector3(0, 86, 0), 170, 62, out, texts[i], tints[i], Color("#10202c") if i in [2, 3] else Color.WHITE)
		_beam(out * 340 + Vector3(0, 20, 0), out * 370 + Vector3(0, 60, 0), 8, NAVY)
	mark(Vector3(0, 250, -200), 36.0, Vector3.FORWARD)
	return finish()


## Service depot: open repair cradles.
func service_depot() -> Node3D:
	uv_scale = 120.0
	hull([[-80, 60, 60, 60], [-30, 150, 110, 110], [220, 150, 110, 110], [280, 80, 60, 60]], [1])
	door(Vector3(0, 0, -80), 42, 22, BLUE, CYAN)
	bubble(Vector3(0, 105, 100), 80, 90, 220.0)
	strips(149, [-30.0, 0.0, 30.0], -20, 210, 40, 4.0, 6.0)
	mark(Vector3(-152, 60, 90), 34.0, Vector3.LEFT)
	for s in [-1.0, 1.0]:
		var x: float = s * 420.0
		for z: float in [-150.0, 50.0, 250.0]:
			hoop(Vector3(x, 0, z), 150, 26, 24, WHITE if z != 50.0 else BLUE, NAVY, Vector3.BACK, 24)
			hoop_lights(Vector3(x, 0, z), 150, 24, 30, 5.0)
		for t in [-1.0, 1.0]:
			_beam(Vector3(x + s * 0.0, t * 150, -150), Vector3(x, t * 150, 250), 18, GREY)
		_beam(Vector3(s * 140, 0, 50), Vector3(s * 270, 0, 50), 40, GREY)
	advert(Vector3(0, 250, -20), 380, 100, Vector3.FORWARD, "REPAIRS\n+PLUS PLAN", BLUE)
	_beam(Vector3(-120, 100, -18), Vector3(-120, 205, -18), 10, GREY)
	_beam(Vector3(120, 100, -18), Vector3(120, 205, -18), 10, GREY)
	_stack_lamps()
	return finish()


func _stack_lamps() -> void:
	lamp(Vector3(-420, 185, 50), Color("#ff4048"), 26)
	lamp(Vector3(420, 185, 50), Color("#40ff80"), 26)


# ---------------------------------------------------------------- outposts

## A company mining rig clamped to an asteroid.
func drill_rig() -> Node3D:
	uv_scale = 70.0
	rock(Vector3(0, -90, 40), Vector3(190, 120, 180), 12, Color("#726a68"))
	drum(Vector3(0, 0, 40), [[10, 100], [60, 110], [90, 80]], [GREY, WHITE], 12)
	ringlights(Vector3(0, 0, 40), 107, [40.0, 55.0], 4, 5)
	# Three clamp legs gripping the rock.
	for i in 3:
		var a := PI / 2.0 + TAU * i / 3.0
		var out := Vector3(cos(a), 0, sin(a))
		_beam(out * 90 + Vector3(0, 45, 40), out * 215 + Vector3(0, -10, 40), 20, BLUE)
		_beam(out * 215 + Vector3(0, -10, 40), out * 200 + Vector3(0, -130, 40), 16, GREY)
		lamp(out * 222 + Vector3(0, -8, 40), LEMON, 16)
	# Derrick.
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			_beam(Vector3(s * 46, 85, 40 + t * 46), Vector3(s * 12, 270, 40 + t * 12), 7, LEMON)
	for y: float in [140.0, 195.0, 245.0]:
		var k := lerpf(46.0, 12.0, (y - 85) / 185.0)
		for s in [-1.0, 1.0]:
			_beam(Vector3(-k, y, 40 + s * k), Vector3(k, y, 40 + s * k), 4, GREY)
			_beam(Vector3(s * k, y, 40 - k), Vector3(s * k, y, 40 + k), 4, GREY)
	_beam(Vector3(0, 85, 40), Vector3(0, 280, 40), 9, NAVY)
	lamp(Vector3(0, 282, 40), Color("#ff5a6a"), 22)
	for s in [-1.0, 1.0]:
		ball(Vector3(s * 135, 70, 70), 46, WHITE, LEMON)
		_beam(Vector3(s * 80, 55, 55), Vector3(s * 130, 70, 70), 12, GREY)
	hull([[-200, 46, 26, 26], [-180, 56, 34, 34], [-60, 48, 30, 30]], [0], 45.0)
	door(Vector3(0, 45, -200), 30, 15, BLUE, CYAN)
	advert(Vector3(0, 118, -90), 150, 40, Vector3.FORWARD, "DIG FOR US!", LEMON, Color("#10202c"))
	return finish()


## A roadside fuel stop over a small moon, sign and all.
func rest_stop() -> Node3D:
	uv_scale = 60.0
	drum(Vector3.ZERO, [[-40, 30], [-20, 120], [10, 125], [25, 90]], [GREY, BLUE, WHITE], 16)
	ringlights(Vector3.ZERO, 124, [-6.0], 4, 6)
	drum(Vector3(0, 0, 40), [[25, 46], [70, 46], [95, 22]], [WHITE, BLUE], 12)
	ringlights(Vector3(0, 0, 40), 46, [44.0, 58.0], 4, 5, 0.9)
	# Forecourt canopy and pumps.
	for s in [-1.0, 1.0]:
		box(Vector3(s * 180, 70, 0), Vector3(130, 9, 130), WHITE)
		box(Vector3(s * 180, 76, 0), Vector3(134, 4, 30), BLUE)
		box(Vector3(s * 180, -20, 0), Vector3(130, 6, 130), NAVY)
		_beam(Vector3(s * 115, -10, 0), Vector3(s * 250, -16, 0), 12, GREY)
		for z: float in [-52.0, 52.0]:
			_beam(Vector3(s * 235, -18, z), Vector3(s * 235, 68, z), 6, GREY)
			box(Vector3(s * 180, -2, z), Vector3(16, 30, 12), LEMON)
			lamp(Vector3(s * 180, 62, z), PALE, 20)
		ball(Vector3(s * 55, -80, 20), 40, WHITE, LEMON)
		_beam(Vector3(s * 40, -40, 20), Vector3(s * 55, -70, 20), 12, GREY)
	hull([[-165, 30, 18, 18], [-150, 40, 24, 24], [-100, 36, 22, 22]], [0])
	door(Vector3(0, 0, -165), 22, 11, BLUE, CYAN)
	_beam(Vector3(0, 90, 40), Vector3(0, 175, 40), 10, GREY)
	advert(Vector3(0, 215, 40), 190, 80, Vector3.FORWARD, "LAST STOP\nFUEL+FOOD", PINK)
	return finish()


# ---------------------------------------------------------------- hub

## Meridian Prime: the Combine's capital hub, about 4.4 km. The same plan as the
## great hub (still tube with the way in, wheels spinning round it) as a showroom:
## smooth white wheels, a skyline on the drum, billboards and blue solar petals.
func meridian_prime() -> Node3D:
	uv_scale = 260.0
	tube(0, 0, [[-2300, 330], [-2240, 450], [-2050, 480], [-1900, 390], [-1780, 390], [-500, 390], [-420, 520],
		[500, 520], [620, 340], [1150, 340], [1300, 560], [1600, 560], [1800, 200]],
		func(i: int, _k: int) -> Color: return [WHITE, WHITE, BLUE, NAVY, WHITE, GREY, WHITE, GREY, NAVY, BLUE, WHITE, GREY][i], 16)
	door(Vector3(0, 0, -2301), 190, 85, BLUE, CYAN)
	mark(Vector3(0, 225, -2310), 80.0, Vector3.FORWARD)
	advert(Vector3(0, -225, -2320), 420, 120, Vector3.FORWARD, "WELCOME\nSPEND FREELY", BLUE)
	for z: float in [-1700.0, -1450.0, -1200.0, -950.0, -700.0]:
		hoop(Vector3(0, 0, z), 396, 24, 40, BLUE, BLUE)
	for i in 700:
		var a := TAU * (rng.randi_range(0, 15) + 1.0) / 16.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var front := i % 3 != 0
		var r := (390.0 if front else 520.0) * cos(PI / 16.0) + 2.0
		pane(out * r + side * rng.randf_range(-55, 55) + Vector3(0, 0, rng.randf_range(-1750, -520) if front else rng.randf_range(-380, 480)),
			side * 8.0, Vector3(0, 0, 14), out, PALE if rng.randf() < 0.8 else LEMON)
	var texts := ["MERIDIAN", "BUY HOMES", "DRINK ZIP", "MERIDIAN"]
	var tints := [BLUE, MINT, PINK, BLUE]
	for s in [-1.0, 1.0]:
		for i in 2:
			var z := -1550.0 + i * 700.0
			advert(Vector3(s * 440, 0, z), 560, 170, Vector3(s, 0, 0), texts[i * 2 if s < 0 else i * 2 + 1],
				tints[i * 2 if s < 0 else i * 2 + 1], Color("#10202c") if tints[i * 2 if s < 0 else i * 2 + 1] == MINT else Color.WHITE)
	ring_part()
	for w: Array in [[-300.0, 1350.0], [380.0, 1750.0]]:
		var z: float = w[0]
		var radius: float = w[1]
		hoop(Vector3(0, 0, z), radius, 200, 260, WHITE, BLUE, Vector3.BACK, 64)
		hoop_lights(Vector3(0, 0, z), radius - 45, 260, 200, 14.0)
		hoop_lights(Vector3(0, 0, z), radius + 40, 260, 220, 11.0)
		for i in 4:
			var a := PI / 2.0 * i + (0.0 if radius > 1500 else PI / 4.0)
			var out := Vector3(cos(a), sin(a), 0)
			_beam(out * 480 + Vector3(0, 0, z), out * (radius - 80) + Vector3(0, 0, z), 90, WHITE)
			_beam(out * 480 + Vector3(0, 0, z + 48), out * (radius - 80) + Vector3(0, 0, z + 48), 24, BLUE)
		# Company towers standing on the rim.
		for i in 24:
			var a := TAU * (i + 0.5) / 24.0
			var out := Vector3(cos(a), sin(a), 0)
			var basis := Basis(Vector3(-out.y, out.x, 0), out, Vector3(0, 0, 1))
			var h := rng.randf_range(60, 230)
			box(out * (radius + 90 + h / 2.0) + Vector3(0, 0, z), Vector3(rng.randf_range(50, 100), h, rng.randf_range(60, 130)),
				[WHITE, GREY, WHITE, BLUE][rng.randi_range(0, 3)], basis)
			lamp(out * (radius + 100 + h) + Vector3(0, 0, z), CYAN if i % 3 else PINK, 30)
	ring_part()
	# Solar petals round the back.
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var basis := Basis(side, out, Vector3(0, 0, 1))
		_beam(out * 500 + Vector3(0, 0, 1450), out * 900 + Vector3(0, 0, 1500), 40, GREY)
		for p: Array in [[950.0, 220.0], [1200.0, 340.0], [1500.0, 420.0], [1780.0, 300.0]]:
			box(out * p[0] + Vector3(0, 0, 1520), Vector3(p[1], 230, 14), Color("#1c4f9c"), basis)
			box(out * p[0] + Vector3(0, 0, 1510), Vector3(p[1] + 14, 14, 8), WHITE, basis)
	bubble(Vector3(0, 560, 1450), 190, 240, 420.0)
	_beam(Vector3(0, 0, 1750), Vector3(0, 0, 2300), 50, GREY)
	lamp(Vector3(0, 0, 2320), Color("#ffffff"), 90)
	for i in 4:
		var a := PI / 4.0 + PI / 2.0 * i
		duct(Vector3(cos(a) * 330, sin(a) * 330, 1840), 75.0)
	return finish()


# ---------------------------------------------------------------- mining

## Dividend Digger, about 105 m: a ringed intake, a cutting laser and snap-on ore pods.
func miner() -> Node3D:
	uv_scale = 14.0
	hull([[-26, 3, 3, 3], [-18, 10, 8, 8], [-2, 11, 8, 8], [8, 6, 5, 5], [34, 6, 5, 5], [42, 10, 7, 7], [48, 6, 5, 5]], [1, 5])
	bubble(Vector3(0, 7.0, -14), 5.0, 5.0, 16.0)
	# The intake ring out front, with cutters aimed at what it swallows.
	hoop(Vector3(0, 0, -46), 17, 5, 7, WHITE, BLUE, Vector3.BACK, 28)
	hoop_lights(Vector3(0, 0, -46), 17, 7, 24, 1.2)
	for i in 3:
		var a := PI / 2.0 + TAU * i / 3.0
		var at := Vector3(cos(a) * 17, sin(a) * 17, -46)
		_beam(Vector3(cos(a) * 7, sin(a) * 7, -20), at, 2.6, GREY)
		_beam(at, at + Vector3(-cos(a) * 5, -sin(a) * 5, -11), 2.0, NAVY)
		lamp(at + Vector3(-cos(a) * 5.5, -sin(a) * 5.5, -12), LEMON, 2.4)
		_beam(at + Vector3(-cos(a) * 5.5, -sin(a) * 5.5, -12), Vector3(0, 0, -74), 0.5, LEMON, "glow")
	rock(Vector3(0, 0, -76), Vector3(8, 7, 8), 5)
	# Ore pods, rented by the load.
	for s in [-1.0, 1.0]:
		for z: float in [13.0, 29.0]:
			ball(Vector3(s * 14, 0, z), 7.6, WHITE, LEMON)
			_beam(Vector3(s * 4, 0, z), Vector3(s * 8, 0, z), 3.0, GREY)
		duct(Vector3(s * 9, 0, 53), 3.4)
		mark(Vector3(s * 11.2, 0, -8), 4.0, Vector3(s, 0, 0))
	duct(Vector3(0, 0, 56), 4.4)
	advert(Vector3(0, 12.5, 21), 22, 7, Vector3.LEFT, "ORE+\nMORE", NAVY, LEMON)
	advert(Vector3(0.4, 12.5, 21), 22, 7, Vector3.RIGHT, "ORE+\nMORE", NAVY, LEMON)
	_nav(22, 20, 2.0)
	return finish()
