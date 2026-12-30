## Solar Mandate: the old empire from Earth. Slab armour with cut corners, stepped
## battleship towers, long guns, a ram prow and a brass sun on everything that
## matters. Stone-ivory hull, crimson bands, brass trim, amber light.
extends "faction_kit.gd"

const IVORY := Color("#c6bfae")
const STONE := Color("#9b9588")
const IRON := Color("#55535a")
const RED := Color("#97283a")
const BRASS := Color("#d3a447")
const AMBER := Color("#ffc25c")
const DRIVE := Color("#ff9a3c")
const ROCK := Color("#7a6a5c")


## Cross section with cut corners: half width, top, bottom.
func _oct(z: float, w: float, top: float, bot: float, y := 0.0, x := 0.0) -> Array:
	var h := top + bot
	var cx := w * 0.3
	var cy := h * 0.24
	var out := []
	for p: Vector2 in [Vector2(w, -bot + cy), Vector2(w, top - cy), Vector2(w - cx, top), Vector2(-w + cx, top),
			Vector2(-w, top - cy), Vector2(-w, -bot + cy), Vector2(-w + cx, -bot), Vector2(w - cx, -bot)]:
		out.append(Vector3(x + p.x, y + p.y, z))
	return out


## Armoured hull through [z, half width, top, bottom] stations. The waist is
## ivory, the belly iron; stretches named in "banded" wear crimson flanks.
func hull(stations: Array, banded := [], y := 0.0, x := 0.0) -> void:
	var rings := []
	for s: Array in stations:
		rings.append(_oct(s[0], s[1], s[2], s[3], y, x))
	loft(rings, func(i: int, k: int) -> Color:
		if k in [5, 6, 7]:
			return IRON
		if i in banded and k in [0, 4]:
			return RED
		return IVORY if k in [0, 2, 4] else STONE)


## The sun of the Mandate, flat on a face looking "out".
func sun(at: Vector3, r: float, out: Vector3) -> void:
	var u := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.BACK).normalized()
	var v := u.cross(out).normalized()
	var lift := out * r * 0.08
	for k in 12:
		var a := TAU * k / 12.0
		var b := a + TAU / 12.0
		var m := a + TAU / 24.0
		var reach := 1.0 if k % 2 == 0 else 0.72
		tri(at + lift * 2.0, at + lift * 2.0 + (u * cos(a) + v * sin(a)) * r * 0.45,
			at + lift * 2.0 + (u * cos(b) + v * sin(b)) * r * 0.45, BRASS, at - out * r)
		tri(at + lift + (u * cos(a) + v * sin(a)) * r * 0.55, at + lift + (u * cos(b) + v * sin(b)) * r * 0.55,
			at + lift + (u * cos(m) + v * sin(m)) * r * reach, BRASS, at - out * r)


## A pointed brass ram from z back to z + length.
func ram(z: float, w: float, top: float, bot: float, length: float, y := 0.0) -> void:
	loft([_oct(z, w * 0.08, top * 0.08, bot * 0.08, y), _oct(z + length, w, top, bot, y)], flat_colour(BRASS))


## A gun turret sitting on a deck, "s" its half width, guns forward.
func turret(at: Vector3, s: float, barrels := 2, up := 1.0, aft := false) -> void:
	var dir := 1.0 if aft else -1.0
	var rings := []
	for p: Array in [[0.0, 1.15], [0.25, 1.15], [0.3, 1.0], [0.9, 0.72]]:
		var r := []
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			r.append(at + Vector3(cos(a) * s * p[1], p[0] * s * up, sin(a) * s * p[1]))
		rings.append(r)
	loft(rings, func(i: int, _k: int) -> Color: return [IRON, RED, IVORY][i])
	for i in barrels:
		var x := (i - (barrels - 1) / 2.0) * s * 0.5
		var mid := at + Vector3(x, 0.55 * s * up, 0)
		_beam(mid + Vector3(0, 0, dir * s * 0.6), mid + Vector3(0, 0, dir * s * 1.6), s * 0.26, IRON)
		_beam(mid + Vector3(0, 0, dir * s * 1.6), mid + Vector3(0, 0, dir * s * 2.7), s * 0.15, STONE)
		_beam(mid + Vector3(0, 0, dir * s * 2.7), mid + Vector3(0, 0, dir * s * 2.9), s * 0.22, BRASS)


## A stepped command tower standing on a deck.
func tower(at: Vector3, w: float, h: float, tiers: int) -> void:
	var y := at.y
	for i in tiers:
		var k := 1.0 - 0.62 * i / tiers
		var th := h / tiers
		var tw := w * k
		var z := at.z + i * th * 0.15
		hull([[z - tw * 1.2, tw * 0.8, th, 0], [z - tw * 0.6, tw, th, 0], [z + tw, tw, th, 0]], [], y, at.x)
		box(Vector3(at.x, y + th * 0.94, z - tw * 0.1), Vector3(tw * 2.1, th * 0.1, tw * 2.0), BRASS if i == tiers - 1 else IRON)
		windows(Vector3(at.x - tw * 0.55, y + th * 0.55, z - tw * 1.2), Vector3(at.x + tw * 0.55, y + th * 0.55, z - tw * 1.2),
			7, tw * 0.1, th * 0.18, Vector3.FORWARD, AMBER, 0.95)
		for s in [-1.0, 1.0]:
			windows(Vector3(at.x + s * tw, y + th * 0.5, z - tw * 0.5), Vector3(at.x + s * tw, y + th * 0.5, z + tw * 0.9),
				8, tw * 0.09, th * 0.16, Vector3(s, 0, 0), AMBER, 0.5)
		y += th
	for s in [-1.0, 1.0]:
		_beam(Vector3(at.x + s * w * 0.25, y, at.z), Vector3(at.x + s * w * 0.25, y + h * 0.5, at.z), w * 0.045, IRON)
		lamp(Vector3(at.x + s * w * 0.25, y + h * 0.5, at.z), Color("#ff4a3c"), w * 0.18)
	_beam(Vector3(at.x - w * 0.4, y + h * 0.3, at.z), Vector3(at.x + w * 0.4, y + h * 0.3, at.z), w * 0.04, BRASS)


## Mandate drive: square armoured housing round an amber nozzle.
func thruster(at: Vector3, r: float) -> void:
	drive(at, r, r * 2.2, IRON, BRASS, DRIVE)


## Rows of amber windows along both flanks.
func decks(x: float, ys: Array, z0: float, z1: float, count: int, w: float, h: float, share := 0.55) -> void:
	for y: float in ys:
		for s in [-1.0, 1.0]:
			windows(Vector3(s * x, y, z0), Vector3(s * x, y, z1), count, w, h, Vector3(s, 0, 0), AMBER, share)


func _nav(w: float, z: float, size: float) -> void:
	lamp(Vector3(-w, 0, z), Color("#ff4048"), size)
	lamp(Vector3(w, 0, z), Color("#40ff80"), size)


# ---------------------------------------------------------------- small

## Lancer interceptor, about 28 m.
func lancer() -> Node3D:
	uv_scale = 5.0
	hull([[-15, 0.5, 0.4, 0.4], [-9, 1.7, 1.0, 1.1], [-1, 2.4, 1.6, 1.6], [6, 2.9, 1.7, 1.7], [9, 2.2, 1.3, 1.3]], [2])
	ram(-18.5, 0.55, 0.45, 0.45, 3.5)
	# Low armoured canopy.
	loft([_oct(-6.5, 0.7, 0.2, 0, 1.1), _oct(-4, 1.25, 1.2, 0, 1.3), _oct(-1.5, 1.2, 1.1, 0, 1.5), _oct(0.2, 0.9, 0.5, 0, 1.6)],
		flat_colour(Color("#c98a2e")), "glass")
	for z in [-4.0, -1.5]:
		_beam(Vector3(-1.0, 2.55, z), Vector3(1.0, 2.55, z), 0.18, IRON)
	box(Vector3(0, 2.0, 2.4), Vector3(1.7, 1.0, 4.4), IVORY)
	sun(Vector3(0, 2.55, 3.0), 0.9, Vector3.UP)
	for s in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		plate([Vector3(2.2, -0.2, -1.0) * m, Vector3(7.2, -0.6, 3.4) * m, Vector3(7.2, -0.6, 7.2) * m, Vector3(2.4, -0.2, 7.6) * m],
			Vector3(0, 0.8, 0), IVORY, IRON)
		plate([Vector3(5.2, -0.4, 2.0) * m, Vector3(6.2, -0.5, 2.9) * m, Vector3(6.2, -0.5, 7.4) * m, Vector3(5.2, -0.4, 7.5) * m],
			Vector3(0, 0.95, 0), RED, RED)
		box(Vector3(7.6 * s, -0.6, 4.4), Vector3(1.3, 1.5, 5.6), IRON)
		_beam(Vector3(7.6 * s, -0.6, -8.5), Vector3(7.6 * s, -0.6, 1.8), 0.42, STONE)
		_beam(Vector3(7.6 * s, -0.6, -9.6), Vector3(7.6 * s, -0.6, -8.5), 0.62, BRASS)
		plate([Vector3(2.0, 1.2, 4.0) * m, Vector3(3.6, 4.6, 7.6) * m, Vector3(3.6, 4.6, 9.4) * m, Vector3(2.0, 1.2, 8.6) * m],
			Vector3(0.35, 0, 0), IVORY, BRASS)
		thruster(Vector3(1.55 * s, 0, 11.2), 1.25)
	_nav(7.8, 6.8, 0.8)
	return finish()


## Herald dispatch courier, about 36 m: news has to travel.
func herald() -> Node3D:
	uv_scale = 5.0
	hull([[-20, 0.6, 0.5, 0.5], [-14, 2.0, 1.4, 1.3], [-6, 2.2, 1.7, 1.5], [-4, 1.5, 1.1, 1.0], [6, 1.5, 1.1, 1.0],
		[8, 3.0, 2.3, 2.0], [13, 3.0, 2.3, 2.0]], [1, 5])
	ram(-23.5, 0.65, 0.55, 0.55, 3.5)
	loft([_oct(-14, 0.8, 0.2, 0, 1.3), _oct(-12, 1.2, 1.1, 0, 1.4), _oct(-8.5, 1.1, 0.9, 0, 1.6), _oct(-7, 0.8, 0.3, 0, 1.6)],
		flat_colour(Color("#c98a2e")), "glass")
	# Armoured dispatch drums slung either side of the slim waist.
	for s in [-1.0, 1.0]:
		tube(s * 2.7, -0.3, [[-4.0, 0.7], [-3.0, 1.35], [4.5, 1.35], [5.5, 0.7]],
			func(i: int, _k: int) -> Color: return [BRASS, IVORY, BRASS][i])
		box(Vector3(s * 1.8, -0.3, 0.5), Vector3(1.4, 0.6, 4.0), IRON)
		thruster(Vector3(s * 3.9, -0.4, 14.6), 0.9)
		box(Vector3(s * 3.3, -0.4, 10.6), Vector3(1.4, 1.2, 4.0), STONE)
	var fin := [Vector3(0, 2.2, 7), Vector3(0, 8.4, 12), Vector3(0, 8.4, 14.5), Vector3(0, 2.2, 13)]
	plate(fin, Vector3(0.5, 0, 0), RED, BRASS)
	sun(Vector3(0.28, 6.0, 12.0), 1.4, Vector3.RIGHT)
	sun(Vector3(-0.28, 6.0, 12.0), 1.4, Vector3.LEFT)
	thruster(Vector3(0, 0, 16.0), 2.0)
	decks(2.2, [0.5], -12, -7, 6, 0.4, 0.4, 0.8)
	_nav(4.6, 11.0, 0.8)
	return finish()


# ---------------------------------------------------------------- medium

## Halberd gunship, about 95 m.
func halberd() -> Node3D:
	uv_scale = 14.0
	hull([[-46, 3, 2.5, 3], [-38, 9, 5, 6], [-20, 11, 6, 8], [8, 13, 6.5, 8.5], [30, 14, 7, 8], [38, 11, 5, 6]], [1, 3])
	ram(-59, 3.2, 2.7, 3.2, 13)
	turret(Vector3(0, 6.2, -18), 6.0, 2)
	turret(Vector3(0, -8.0, -28), 3.4, 2, -1.0)
	tower(Vector3(0, 6.6, 18), 6.0, 13.0, 3)
	for s in [-1.0, 1.0]:
		hull([[-14, 2, 2, 2], [-6, 4.5, 3.5, 3.5], [24, 4.5, 3.5, 3.5], [30, 3, 2.5, 2.5]], [1], -2.0, s * 16.0)
		turret(Vector3(s * 16, 1.5, 4), 2.8, 2)
		thruster(Vector3(s * 16, -2, 35), 2.8)
		thruster(Vector3(s * 6, -1, 45), 4.0)
		sun(Vector3(s * 20.7, -2.0, 13), 2.8, Vector3(s, 0, 0))
	decks(13.2, [1.0, -2.0], -16, 4, 12, 0.9, 0.9)
	_nav(20.8, -4, 2.2)
	return finish()


## Quartermaster armed freighter, about 150 m.
func quartermaster() -> Node3D:
	uv_scale = 18.0
	hull([[-76, 4, 3, 4], [-66, 13, 8, 9], [-48, 14, 9, 10], [-44, 9, 6, 7]], [1])
	ram(-88, 4.2, 3.2, 4.2, 12)
	hull([[-44, 5, 4, 4], [40, 5, 4, 4]])
	for i in 4:
		var z := -32.0 + i * 20.0
		for s in [-1.0, 1.0]:
			hull([[z - 8.5, 5.5, 7, 7], [z - 7, 6.5, 8.5, 8.5], [z + 7, 6.5, 8.5, 8.5], [z + 8.5, 5.5, 7, 7]], [], 0, s * 12.0)
			box(Vector3(s * 18.7, 0, z), Vector3(0.6, 5.0, 14.4), RED)
			box(Vector3(s * 19.1, 0, z), Vector3(0.4, 1.0, 14.4), BRASS)
		box(Vector3(0, 5.0, z), Vector3(11, 2.0, 3.0), IRON)
	hull([[40, 8, 6, 7], [46, 15, 9, 10], [66, 15, 9, 10], [72, 11, 7, 8]], [1])
	tower(Vector3(0, 9, 56), 7.0, 17.0, 3)
	turret(Vector3(0, 8.8, -56), 3.8, 2)
	for s in [-1.0, 1.0]:
		turret(Vector3(s * 10, 9, 66), 2.4, 2, 1.0, true)
		sun(Vector3(s * 13.8, 0.5, -57), 3.8, Vector3(s, 0, 0))
		thruster(Vector3(s * 8, 0, 81), 4.6)
	decks(15.2, [3.0, -1.0, -5.0], 48, 64, 12, 0.8, 0.9)
	_nav(19.5, -32, 2.6)
	return finish()


# ---------------------------------------------------------------- large

## Justiciar destroyer, about 430 m.
func justiciar() -> Node3D:
	uv_scale = 60.0
	hull([[-215, 4, 8, 14], [-185, 18, 11, 18], [-100, 30, 14, 22], [20, 40, 18, 26], [130, 48, 20, 28], [170, 44, 18, 24]], [1, 3])
	# Ram.
	ram(-262, 4.5, 8.5, 14.5, 47)
	# Raised armoured citadel.
	hull([[-60, 14, 8, 0], [-40, 24, 11, 0], [120, 28, 11, 0], [140, 22, 8, 0]], [1], 17.0)
	turret(Vector3(0, 13, -140), 13.0, 3)
	turret(Vector3(0, 19, -85), 13.0, 3, 1.35)
	turret(Vector3(0, 27, -28), 11.0, 3, 1.5)
	tower(Vector3(0, 28, 55), 20.0, 62.0, 4)
	turret(Vector3(0, 28, 118), 11.0, 3, 1.0, true)
	for s in [-1.0, 1.0]:
		for z in [-10.0, 40.0, 90.0]:
			box(Vector3(s * (41.0 + z * 0.06), -2, z), Vector3(9, 13, 24), IRON)
			turret(Vector3(s * (43.0 + z * 0.06), 4.5, z), 5.0, 2)
		sun(Vector3(s * 30.6, -1, -100), 10.0, Vector3(s, 0, 0))
		thruster(Vector3(s * 30, 4, 200), 12.0)
		thruster(Vector3(s * 12, -14, 195), 9.0)
		decks(s * s * 38.0, [-9.0, -15.0], -5, 110, 40, 1.6, 2.0)
	_nav(52, 140, 7.0)
	return finish()


## Legion transport, about 500 m: troops and bulk for the outer colonies.
func legion() -> Node3D:
	uv_scale = 70.0
	hull([[-250, 12, 14, 14], [-228, 40, 30, 34], [-190, 42, 32, 36], [-170, 30, 24, 26]], [1])
	ram(-278, 12.5, 14.5, 14.5, 28)
	hull([[-170, 30, 24, 26], [-160, 56, 40, 44], [-30, 56, 40, 44], [-20, 34, 26, 28], [0, 34, 26, 28],
		[10, 56, 40, 44], [140, 56, 40, 44], [150, 34, 26, 28]], [1, 5])
	hull([[150, 34, 26, 28], [165, 46, 34, 36], [225, 46, 34, 36], [245, 30, 22, 24]], [1])
	for z in [-95.0, 75.0]:
		for s in [-1.0, 1.0]:
			# Big landing-bay doors in the flanks, lit round the edge.
			box(Vector3(s * 56.5, -4, z), Vector3(2, 34, 74), IRON)
			box(Vector3(s * 57.8, -4, z), Vector3(1, 2.5, 74), BRASS)
			for y in [-23.0, 15.0]:
				windows(Vector3(s * 57.5, y, z - 36), Vector3(s * 57.5, y, z + 36), 14, 2.6, 2.0, Vector3(s, 0, 0), AMBER, 1.0)
			sun(Vector3(s * 58.6, -4, z), 12.0, Vector3(s, 0, 0))
		box(Vector3(0, 40.5, z), Vector3(54, 3, 104), RED)
		turret(Vector3(0, 42, z - 30), 9.0, 2)
	tower(Vector3(0, 34, 200), 18.0, 48.0, 3)
	decks(56.2, [24.0, 31.0], -155, -35, 46, 1.6, 2.2)
	decks(56.2, [24.0, 31.0], 15, 135, 46, 1.6, 2.2)
	for s in [-1.0, 1.0]:
		for y in [-18.0, 18.0]:
			thruster(Vector3(s * 24, y, 275), 13.0)
	_nav(58, -160, 8.0)
	return finish()


# ---------------------------------------------------------------- capital

## Sovereign battle carrier, about 1.6 km, with its hangar mouths in the flanks.
func sovereign() -> Node3D:
	uv_scale = 220.0
	hull([[-780, 14, 20, 40], [-700, 60, 34, 56], [-460, 120, 46, 72], [-300, 150, 55, 80]], [1])
	ram(-900, 15, 21, 41, 120)
	# The hangar: floor and roof slabs with an open, lit gallery between them.
	hull([[-300, 150, -30, 80], [330, 175, -30, 80]], [])
	hull([[-300, 150, 55, -30], [330, 175, 55, -30]], [])
	box(Vector3(0, 0, 15), Vector3(130, 60, 620), IRON)
	for s in [-1.0, 1.0]:
		for i in 7:
			var z := -270.0 + i * 100.0
			box(Vector3(s * (150 + i * 3.0), 0, z), Vector3(14, 62, 16), IVORY)
			box(Vector3(s * (150 + i * 3.0), 0, z), Vector3(16, 8, 18), RED)
		for i in 6:
			var z := -220.0 + i * 100.0
			pane(Vector3(s * 66, 0, z), Vector3(0, 0, 34), Vector3(0, 20, 0), Vector3(s, 0, 0), Color("#8a5a2c"))
			windows(Vector3(s * 67, 24, z - 40), Vector3(s * 67, 24, z + 40), 8, 4, 3, Vector3(s, 0, 0), AMBER, 1.0)
			# Parked fighters, for size.
			for j in 2:
				var at := Vector3(s * (100 + i * 3.0), -27, z - 20 + j * 40.0)
				box(at, Vector3(5, 4, 24), IVORY)
				box(at + Vector3(0, 0, 4), Vector3(17, 1.5, 9), RED)
	hull([[330, 175, 55, 80], [420, 190, 66, 90], [680, 180, 62, 84], [760, 130, 44, 60]], [1])
	# Citadel and command.
	hull([[-260, 60, 26, 0], [-180, 95, 34, 0], [560, 105, 34, 0], [620, 80, 24, 0]], [1], 55.0)
	tower(Vector3(0, 89, 440), 70.0, 220.0, 5)
	turret(Vector3(0, 44, -560), 40.0, 3)
	turret(Vector3(0, 52, -400), 40.0, 3, 1.4)
	turret(Vector3(0, 89, -170), 36.0, 3, 1.2)
	turret(Vector3(0, 89, -40), 36.0, 3, 1.2)
	for s in [-1.0, 1.0]:
		for z in [-120.0, 40.0, 200.0, 360.0]:
			turret(Vector3(s * 135, 55, z), 17.0, 2)
		sun(Vector3(s * 185.5, -5, 530), 48.0, Vector3(s, 0, 0))
		decks(s * s * 180.0, [-45.0, -30.0], 340, 660, 90, 3.0, 4.0)
		thruster(Vector3(s * 110, 0, 860), 46.0)
		thruster(Vector3(s * 40, -40, 840), 32.0)
		thruster(Vector3(s * 40, 40, 840), 32.0)
	for s in [-1.0, 1.0]:
		var x: float = s * 330.0
		hull([[-420, 60, 34, 34], [-360, 95, 52, 52], [260, 95, 52, 52], [360, 60, 34, 34]], [1], -10.0, x)
		# Wide launch mouth at the front, fighters leaving it.
		box(Vector3(x, -10, -423), Vector3(104, 62, 4), BRASS)
		pane(Vector3(x, -10, -426), Vector3(46, 0, 0), Vector3(0, 26, 0), Vector3.FORWARD, Color("#c9853a"))
		for j in 3:
			var at := Vector3(x + (j - 1) * 34.0, -20 + absf(j - 1) * 14.0, -520.0 - (1 - absf(j - 1)) * 70.0)
			box(at, Vector3(5, 4, 24), IVORY)
			box(at + Vector3(0, 0, 4), Vector3(19, 1.5, 9), RED)
			lamp(at + Vector3(0, 0, 16), DRIVE, 9)
		# Armoured deck plate and the struts back to the main hull.
		box(Vector3(x, 45, -40), Vector3(120, 8, 560), IRON)
		for z in [-280.0, -140.0, 0.0, 140.0]:
			box(Vector3(x, 50, z), Vector3(84, 3, 8), AMBER, Basis.IDENTITY, "glow")
		for z in [-180.0, 140.0]:
			box(Vector3(s * 215, -10, z), Vector3(110, 36, 90), STONE)
		turret(Vector3(x, 49, 200), 30.0, 3)
		windows(Vector3(x + s * 95.5, -10, -340), Vector3(x + s * 95.5, -10, 240), 50, 4, 5, Vector3(s, 0, 0), AMBER, 0.6)
		thruster(Vector3(x, -10, 440), 38.0)
	_nav(430, 0, 26.0)
	return finish()


## Exodus colony ship, about 1.8 km: two great habitat drums behind armour.
func exodus() -> Node3D:
	uv_scale = 240.0
	hull([[-880, 30, 34, 34], [-800, 110, 80, 80], [-640, 120, 90, 90], [-590, 60, 46, 46]], [1])
	ram(-960, 31, 35, 35, 80)
	# Hangar mouth in the bow for the landers.
	for s in [-1.0, 1.0]:
		box(Vector3(s * 121, -6, -720), Vector3(3, 66, 130), IRON)
		pane(Vector3(s * 123, -6, -720), Vector3(0, 0, 55), Vector3(0, 24, 0), Vector3(s, 0, 0), Color("#b9742f"))
		box(Vector3(s * 124, 30, -720), Vector3(3, 7, 134), BRASS)
	hull([[-590, 44, 40, 40], [520, 44, 40, 40]])
	for z0 in [-500.0, 30.0]:
		# A drum of twelve armoured sides with banded ends.
		var rings := []
		for s: Array in [[0.0, 110.0], [30.0, 190.0], [90.0, 205.0], [330.0, 205.0], [390.0, 190.0], [420.0, 110.0]]:
			var r := []
			for k in 12:
				var a := TAU * (k + 0.5) / 12.0
				r.append(Vector3(cos(a) * s[1], sin(a) * s[1], z0 + s[0]))
			rings.append(r)
		loft(rings, func(i: int, k: int) -> Color:
			if i in [1, 3]:
				return RED
			return IVORY if k % 2 == 0 else STONE)
		for k in 12:
			var a := TAU * (k + 1.0) / 12.0
			var out := Vector3(cos(a), sin(a), 0)
			var side := Vector3(-out.y, out.x, 0)
			var flat := 205.0 * cos(PI / 12.0)
			for u in [-30.0, -10.0, 10.0, 30.0]:
				windows(out * flat + side * u + Vector3(0, 0, z0 + 100), out * flat + side * u + Vector3(0, 0, z0 + 320),
					22, 4.5, 5, out, AMBER, 0.55)
			box(out * 208 + Vector3(0, 0, z0 + 210), Vector3(12, 8, 240), BRASS,
				Basis(Vector3(-sin(a - PI / 12.0), cos(a - PI / 12.0), 0), Vector3(cos(a - PI / 12.0), sin(a - PI / 12.0), 0), Vector3(0, 0, 1)))
	hull([[520, 60, 50, 50], [580, 140, 100, 100], [780, 140, 100, 100], [850, 100, 70, 70]], [1])
	tower(Vector3(0, 100, 680), 55.0, 160.0, 4)
	turret(Vector3(0, 88, -700), 30.0, 3, 1.2)
	for s in [-1.0, 1.0]:
		sun(Vector3(s * 140.6, 0, 680), 48.0, Vector3(s, 0, 0))
		for y in [-48.0, 48.0]:
			thruster(Vector3(s * 62, y, 950), 40.0)
	_nav(210, -290, 28.0)
	return finish()


# ---------------------------------------------------------------- stations

## The way in: a lit slot on a face looking -Z, wide "w" by high "h" (half sizes).
func _door(at: Vector3, w: float, h: float) -> void:
	# A lit tunnel drawn in forced perspective, so it reads as a way in.
	var outer := [Vector3(-w, -h, -1), Vector3(w, -h, -1), Vector3(w, h, -1), Vector3(-w, h, -1)]
	var inner := []
	for p: Vector3 in outer:
		inner.append(Vector3(p.x * 0.45, p.y * 0.4, -1.2))
	var shades := [Color("#4a4550"), Color("#322e3a"), Color("#1d1a24"), Color("#322e3a")]
	for k in 4:
		var j := (k + 1) % 4
		quad(at + outer[k], at + outer[j], at + inner[j], at + inner[k], shades[k], at + Vector3(0, 0, 10), "glow")
		var lit_a: Vector3 = (outer[k] as Vector3).lerp(inner[k], 0.5)
		var lit_b: Vector3 = (outer[j] as Vector3).lerp(inner[j], 0.5)
		_beam(at + lit_a + Vector3(0, 0, -1), at + lit_b + Vector3(0, 0, -1), h * 0.045, AMBER, "glow")
	quad(at + inner[0], at + inner[1], at + inner[2], at + inner[3], Color("#c9853a"), at + Vector3(0, 0, 10), "glow")
	var t := h * 0.22
	for s in [-1.0, 1.0]:
		box(at + Vector3(0, s * (h + t / 2.0), -t / 2.0), Vector3(w * 2 + t * 2, t, t), BRASS)
		box(at + Vector3(s * (w + t / 2.0), 0, -t / 2.0), Vector3(t, h * 2, t), BRASS)
		for y in [-0.6, 0.0, 0.6]:
			lamp(at + Vector3(s * (w + t / 2.0), h * y, -t - 2), Color("#ff5a4a") if s < 0 else Color("#5cff8a"), h * 0.16)


## A drum standing upright or lying along Z: stations of [height, radius].
func _stack(centre: Vector3, stations: Array, colours: Array, sides := 8) -> void:
	var rings := []
	for s: Array in stations:
		var r := []
		for k in sides:
			var a := TAU * (k + 0.5) / sides
			r.append(centre + Vector3(cos(a) * s[1], s[0], sin(a) * s[1]))
		rings.append(r)
	loft(rings, func(i: int, _k: int) -> Color: return colours[mini(i, colours.size() - 1)])


## Lit windows round an upright drum of radius r.
func _ringlights(centre: Vector3, r: float, sides: int, ys: Array, w: float, h: float) -> void:
	var flat := r * cos(PI / sides)
	var half := r * sin(PI / sides) * 0.8
	for k in sides:
		var a := TAU * (k + 1.0) / sides
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		for y: float in ys:
			windows(centre + out * flat + side * -half + Vector3(0, y, 0), centre + out * flat + side * half + Vector3(0, y, 0),
				int(half * 2 / (w * 2.2)), w, h, out, AMBER, 0.5)


## Bastion: the ordinary naval station, a fortress keep about 900 m tall.
func bastion() -> Node3D:
	uv_scale = 130.0
	_stack(Vector3.ZERO, [[-260, 60], [-200, 170], [-90, 190], [-70, 230], [70, 230], [90, 190], [200, 170], [230, 120]],
		[IRON, STONE, IRON, IVORY, IRON, STONE, IVORY])
	_stack(Vector3.ZERO, [[230, 120], [330, 115], [340, 135], [370, 135], [430, 60]], [IVORY, RED, BRASS, IVORY])
	_stack(Vector3.ZERO, [[-420, 40], [-380, 90], [-260, 75]], [IRON, STONE])
	_stack(Vector3.ZERO, [[-72, 233], [-58, 233]], [RED])
	_stack(Vector3.ZERO, [[58, 233], [72, 233]], [RED])
	_ringlights(Vector3.ZERO, 230, 8, [-35.0, 0.0, 35.0], 6, 8)
	_ringlights(Vector3.ZERO, 180, 8, [130.0, 160.0, -130.0, -160.0], 5, 6)
	_ringlights(Vector3.ZERO, 118, 8, [270.0, 300.0], 5, 6)
	# Gatehouse with the way in.
	hull([[-320, 110, 62, 62], [-280, 125, 72, 72], [-190, 125, 72, 72]], [0])
	_door(Vector3(0, 0, -320), 70, 34)
	sun(Vector3(0, 120, -176), 56.0, Vector3.FORWARD)
	# Four corner bastions with guns.
	for i in 4:
		var a := PI / 4.0 + PI / 2.0 * i
		var at := Vector3(cos(a), 0, sin(a)) * 350.0
		box(at / 2.0, Vector3(46, 40, 240), IRON, Basis(Vector3.UP, atan2(at.x, at.z)))
		_stack(at, [[-110, 30], [-70, 66], [60, 66], [80, 78], [100, 78]], [IRON, IVORY, BRASS, STONE])
		_stack(at, [[10, 68], [28, 68]], [RED])
		_ringlights(at, 66, 8, [-40.0, -10.0, 40.0], 4, 5)
		turret(at + Vector3(0, 100, 0), 30.0, 2, 1.0, at.z > 0)
	_beam(Vector3(0, 430, 0), Vector3(0, 620, 0), 12, IRON)
	lamp(Vector3(0, 620, 0), Color("#ffffff"), 34)
	lamp(Vector3(0, -420, 0), Color("#ff4a3c"), 30)
	return finish()


## Tollhouse: customs and supply station, about 1 km across, with cargo yards.
func tollhouse() -> Node3D:
	uv_scale = 130.0
	hull([[-300, 110, 70, 70], [-260, 135, 90, 90], [-140, 135, 90, 90], [-110, 100, 70, 70], [200, 100, 70, 70],
		[240, 140, 100, 100], [340, 140, 100, 100], [380, 90, 60, 60]], [1, 5])
	_door(Vector3(0, 0, -300), 76, 36)
	sun(Vector3(0, 91, -200), 58.0, Vector3.UP)
	tower(Vector3(0, 100, 290), 52.0, 190.0, 4)
	for s in [-1.0, 1.0]:
		# Arms out to the cargo yards.
		for z in [-40.0, 140.0]:
			box(Vector3(s * 260, 0, z), Vector3(330, 26, 30), IRON)
			_beam(Vector3(s * 100, -60, z), Vector3(s * 400, 0, z), 9, STONE)
		box(Vector3(s * 440, 0, 50), Vector3(40, 46, 300), IVORY)
		box(Vector3(s * 440, 24, 50), Vector3(42, 4, 300), RED)
		for i in 6:
			for j in 2:
				var col: Color = [STONE, RED, IVORY, IRON][rng.randi_range(0, 3)]
				box(Vector3(s * (385 + j * 110), 0, -75 + i * 50.0), Vector3(62, 40, 42), col)
				box(Vector3(s * (385 + j * 110), 21, -75 + i * 50.0), Vector3(62, 3, 8), BRASS)
		turret(Vector3(s * 440, 26, -110), 24.0, 2)
		turret(Vector3(s * 440, 26, 215), 24.0, 2, 1.0, true)
		lamp(Vector3(s * 530, 0, 50), Color("#ff4048") if s < 0 else Color("#40ff80"), 30)
	decks(135.3, [-30.0, 0.0, 30.0], -250, -150, 20, 4, 6)
	decks(100.3, [-10.0, 20.0], -100, 190, 45, 3.5, 5)
	decks(140.3, [-40.0, 0.0, 40.0], 250, 330, 16, 4, 6)
	_stack(Vector3(0, -240, 290), [[0, 30], [40, 80], [150, 70]], [IRON, STONE])
	_ringlights(Vector3(0, -240, 290), 72, 8, [80.0, 110.0], 4, 5)
	return finish()


# ---------------------------------------------------------------- outposts

## A lumpy rock, flat shaded.
func rock(at: Vector3, r: Vector3, seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.3
	var rows := 11
	var cols := 18
	var pts := []
	for i in rows + 1:
		var lat := -PI / 2.0 + PI * i / rows
		var row := []
		for k in cols:
			var lon := TAU * k / cols + (0.17 if i % 2 == 1 else 0.0)
			var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var bump := 1.0 + noise.get_noise_3dv(d) * 0.55 + noise.get_noise_3dv(d * 3.0) * 0.18
			row.append(at + d * r * bump)
		pts.append(row)
	for i in rows:
		for k in cols:
			var j := (k + 1) % cols
			var col := ROCK.darkened(rng.randf_range(0.0, 0.28))
			tri(pts[i][k], pts[i][j], pts[i + 1][j], col, at)
			tri(pts[i][k], pts[i + 1][j], pts[i + 1][k], col.darkened(0.06), at)


## Watchpost dug into an asteroid, the rock about 450 m.
func rock_fort() -> Node3D:
	uv_scale = 80.0
	rock(Vector3(0, 0, 60), Vector3(190, 150, 210), 5)
	hull([[-235, 70, 40, 40], [-205, 84, 52, 52], [-80, 84, 52, 52]], [0])
	_door(Vector3(0, 0, -235), 46, 22)
	sun(Vector3(0, 53, -150), 34.0, Vector3.UP)
	decks(84.3, [-14.0, 14.0], -200, -120, 14, 3, 4)
	tower(Vector3(0, 135, 40), 26.0, 90.0, 3)
	for s in [-1.0, 1.0]:
		box(Vector3(s * 160, 40, 30), Vector3(90, 34, 80), STONE)
		turret(Vector3(s * 190, 57, 20), 22.0, 2)
		box(Vector3(s * 160, 40, -11), Vector3(92, 8, 3), RED)
		windows(Vector3(s * 120, 46, -10.5), Vector3(s * 200, 46, -10.5), 10, 4, 5, Vector3.FORWARD, AMBER, 0.8)
	return finish()


## Signal post over a small moon: a relay mast with a dish and a little dock.
func signal_post() -> Node3D:
	uv_scale = 60.0
	_stack(Vector3.ZERO, [[-60, 20], [-40, 62], [30, 62], [45, 74], [60, 40]], [IRON, IVORY, BRASS, STONE])
	_stack(Vector3.ZERO, [[-22, 64], [-8, 64]], [RED])
	_ringlights(Vector3.ZERO, 62, 8, [8.0, 22.0, -34.0], 3, 4)
	hull([[-135, 40, 24, 24], [-112, 48, 30, 30], [-40, 48, 30, 30]], [0])
	_door(Vector3(0, 0, -135), 26, 13)
	_beam(Vector3(0, 55, 0), Vector3(0, 230, 0), 9, IRON)
	for y in [100.0, 140.0, 180.0]:
		_beam(Vector3(-34, y, 0), Vector3(34, y, 0), 4, BRASS)
		lamp(Vector3(-34, y, 0), Color("#ff4a3c"), 9)
	lamp(Vector3(0, 232, 0), Color("#ffffff"), 18)
	# The dish, facing forward and up.
	var axis := Vector3(0, 0.45, -1).normalized()
	var u := Vector3.RIGHT
	var v := axis.cross(u)
	var hub := Vector3(0, 150, -26)
	for k in 14:
		var a := TAU * k / 14.0
		var b := TAU * (k + 1) / 14.0
		var p := hub + axis * 20 + (u * cos(a) + v * sin(a)) * 66.0
		var q := hub + axis * 20 + (u * cos(b) + v * sin(b)) * 66.0
		tri(hub, p, q, IVORY if k % 2 == 0 else STONE, hub - axis * 50)
		_beam(p, q, 4, BRASS)
	_beam(hub, hub + axis * 58, 3, IRON)
	lamp(hub + axis * 58, AMBER, 12)
	for s in [-1.0, 1.0]:
		box(Vector3(s * 105, 0, 0), Vector3(90, 8, 8), IRON)
		for y in [-44.0, 0.0, 44.0]:
			box(Vector3(s * 190, y, 0), Vector3(90, 40, 5), Color("#3a2f56"), Basis.IDENTITY)
			box(Vector3(s * 190, y, -3), Vector3(92, 3, 2), BRASS)
		box(Vector3(s * 146, 0, 0), Vector3(5, 132, 7), STONE)
	return finish()


# ---------------------------------------------------------------- hub

## A wheel about the Z axis: an armoured rim on thick spokes with towers on it.
func _wheel(z: float, radius: float, spokes: int, turn: float) -> void:
	var segs := 48
	var section := [Vector2(-130, -90), Vector2(-90, -130), Vector2(90, -130), Vector2(130, -90),
		Vector2(130, 90), Vector2(90, 130), Vector2(-90, 130), Vector2(-130, 90)]
	for i in segs:
		var a := TAU * i / segs + turn
		var b := TAU * (i + 1) / segs + turn
		var o1 := Vector3(cos(a), sin(a), 0)
		var o2 := Vector3(cos(b), sin(b), 0)
		var centre := (o1 + o2) / 2.0 * radius + Vector3(0, 0, z)
		for k in 8:
			var p: Vector2 = section[k]
			var q: Vector2 = section[(k + 1) % 8]
			var col := IVORY if k in [1, 5, 7, 3] else STONE
			if i % 6 == 0:
				col = RED
			quad(o1 * (radius + p.y) + Vector3(0, 0, z + p.x), o1 * (radius + q.y) + Vector3(0, 0, z + q.x),
				o2 * (radius + q.y) + Vector3(0, 0, z + q.x), o2 * (radius + p.y) + Vector3(0, 0, z + p.x), col, centre)
	for i in 300:
		var a := TAU * i / 300.0 + turn
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		for face in [-1.0, 1.0]:
			for up in [-45.0, 0.0, 45.0]:
				if rng.randf() < 0.45:
					pane(out * (radius + up) + Vector3(0, 0, z + face * 132.0), side * 8.0, out * 10.0, Vector3(0, 0, face), AMBER)
	for i in spokes:
		var a := TAU * i / spokes + turn
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3(-out.y, out.x, 0), out, Vector3(0, 0, 1))
		box(out * ((500 + radius) / 2.0) + Vector3(0, 0, z), Vector3(130, radius - 540, 120), STONE, basis)
		box(out * ((500 + radius) / 2.0) + Vector3(0, 0, z), Vector3(40, radius - 540, 126), RED, basis)
		# A keep riding the rim over each spoke.
		var y := radius + 130
		for t: Array in [[190.0, 120.0], [130.0, 100.0], [70.0, 90.0]]:
			box(out * (y + t[1] / 2.0) + Vector3(0, 0, z), Vector3(t[0] * 1.3, t[1], t[0]), IVORY, basis)
			box(out * (y + t[1]) + Vector3(0, 0, z), Vector3(t[0] * 1.38, 14, t[0] * 1.08), BRASS, basis)
			for face in [-1.0, 1.0]:
				windows(out * (y + t[1] / 2.0) + basis.x * -t[0] * 0.55 + Vector3(0, 0, z + face * (t[0] / 2.0 + 1)),
					out * (y + t[1] / 2.0) + basis.x * t[0] * 0.55 + Vector3(0, 0, z + face * (t[0] / 2.0 + 1)),
					6, 10, 16, Vector3(0, 0, face), AMBER, 0.8)
			y += t[1]
		lamp(out * (y + 30) + Vector3(0, 0, z), Color("#ff5a4a") if i % 2 == 0 else Color("#5cff8a"), 45)


func _barrel(stations: Array, colours: Array) -> void:
	var rings := []
	for s: Array in stations:
		var r := []
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			r.append(Vector3(cos(a) * s[1], sin(a) * s[1], s[0]))
		rings.append(r)
	loft(rings, func(i: int, k: int) -> Color:
		var c: Color = colours[mini(i, colours.size() - 1)]
		return c.darkened(0.12) if k % 2 == 1 else c)


## Sunthrone: the Mandate's capital hub, about 4 km. Same plan as the great hub
## (still tube with the way in, wheels spinning round it) built as a fortress.
func sunthrone() -> Node3D:
	uv_scale = 260.0
	_barrel([[-2300, 420], [-2180, 500], [-1960, 500], [-1880, 410], [-1300, 410], [-1270, 450], [-1150, 450],
		[-1120, 410], [-160, 410], [-100, 540], [700, 540], [800, 460], [1200, 620], [1600, 620], [1750, 300]],
		[IVORY, IVORY, IRON, STONE, IRON, RED, IRON, IVORY, IRON, STONE, IRON, IVORY, BRASS, IRON])
	_door(Vector3(0, 0, -2300), 190, 85)
	sun(Vector3(0, 245, -2302), 120.0, Vector3.FORWARD)
	# Buttresses and rows of windows along the tube.
	for k in 8:
		var a := TAU * (k + 1.0) / 8.0
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3(-out.y, out.x, 0), out, Vector3(0, 0, 1))
		for z in [-1700.0, -1480.0, -820.0]:
			box(out * 400 + Vector3(0, 0, z), Vector3(60, 80, 90), IVORY, basis)
			box(out * 446 + Vector3(0, 0, z), Vector3(70, 14, 100), BRASS, basis)
		for u in [-80.0, -30.0, 30.0, 80.0]:
			var flat: Vector3 = out * 410 * cos(PI / 8.0) + basis.x * u
			windows(flat + Vector3(0, 0, -1860), flat + Vector3(0, 0, -1320), 18, 12, 16, out, AMBER, 0.45)
			windows(flat + Vector3(0, 0, -1100), flat + Vector3(0, 0, -180), 30, 12, 16, out, AMBER, 0.45)
			windows(out * 620 * cos(PI / 8.0) + basis.x * u * 2.0 + Vector3(0, 0, 1230),
				out * 620 * cos(PI / 8.0) + basis.x * u * 2.0 + Vector3(0, 0, 1570), 10, 16, 18, out, AMBER, 0.55)
	_wheel(-560, 1300, 6, PI / 2.0)
	_wheel(300, 1750, 8, PI / 8.0)
	# Gun decks on the stern fortress and four great radiator sails.
	for i in 4:
		var a := PI / 4.0 + PI / 2.0 * i
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		plate([out * 560 + Vector3(0, 0, 900), out * 1900 + Vector3(0, 0, 1650), out * 1900 + Vector3(0, 0, 2050),
			out * 560 + Vector3(0, 0, 1700)], side * 40, IRON, BRASS)
		for j in 5:
			var f := 0.16 + j * 0.17
			_beam(out * lerpf(560, 1900, f) + Vector3(0, 0, lerpf(900, 1650, f) + 30) + side * 24,
				out * lerpf(560, 1900, f) + Vector3(0, 0, lerpf(1700, 2050, f) - 30) + side * 24, 22, RED)
			_beam(out * lerpf(560, 1900, f) + Vector3(0, 0, lerpf(900, 1650, f) + 30) - side * 24,
				out * lerpf(560, 1900, f) + Vector3(0, 0, lerpf(1700, 2050, f) - 30) - side * 24, 22, RED)
		lamp(out * 1920 + Vector3(0, 0, 1850), Color("#ffffff"), 55)
	for s in [-1.0, 1.0]:
		turret(Vector3(s * 180, 470, -2070), 90.0, 3, 1.0)
		turret(Vector3(s * 200, 600, 1400), 110.0, 3, 1.0, true)
	tower(Vector3(0, 590, 1420), 110.0, 520.0, 5)
	for s in [-1.0, 1.0]:
		thruster(Vector3(s * 130, 0, 1900), 90.0)
	return finish()
