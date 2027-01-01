## Verdant Accord: terraformers with living ships. Grown, not built: smooth
## bark-and-leaf hulls, seed pods, petals, tendrils and membranes, violet light.
## They heal and they need feeding.
extends "faction_kit.gd"

const MODELS := ["seedling", "drifter", "thornback", "gourd", "mantis", "orchard", "worldtree", "seedfall",
	"lily", "greenhouse", "lichen", "dewdrop", "heartwood", "miner"]
const HUB := "heartwood"

const BARK := Color("#6b5a48")
const ROOT := Color("#4c3f38")
const MOSS := Color("#5f7a48")
const LEAF := Color("#83a85a")
const PALE := Color("#c8cc9a")
const PLUM := Color("#6d4a86")
const PETAL := Color("#b487d0")
const GLOWV := Color("#c58cff")
const SOFT := Color("#e9d2ff")
const SAP := Color("#a8ffd0")


# ---------------------------------------------------------------- parts

## A grown hull along Z through [z, half width, top, bottom] stations, ribbed like
## a seed: two greens in stripes above, bark below.
func body(stations: Array, y := 0.0, x := 0.0, skin := MOSS, rib := LEAF, sides := 14) -> void:
	var rings := []
	for s: Array in _smooth(stations):
		rings.append(ring(Vector3(x, y, s[0]), s[1], s[2], s[3], sides))
	loft(rings, func(i: int, k: int) -> Color:
		if k >= sides / 2 + 1 and k < sides - 1:
			return BARK if (k + i / 3) % 2 == 0 else ROOT
		return rib if k % 3 == 0 else skin)


## Extra stations between the given ones, on a curve, so hulls swell and taper.
func _smooth(stations: Array) -> Array:
	var out := []
	for i in stations.size() - 1:
		var p0: Array = stations[maxi(i - 1, 0)]
		var p1: Array = stations[i]
		var p2: Array = stations[i + 1]
		var p3: Array = stations[mini(i + 2, stations.size() - 1)]
		for j in 3:
			var t := j / 3.0
			var s := [lerpf(p1[0], p2[0], t)]
			for c in range(1, 4):
				s.append(maxf(cubic_interpolate(p1[c], p2[c], p0[c], p3[c], t), 0.05))
			out.append(s)
	out.append(stations[stations.size() - 1])
	return out


## A tendril along a curve through a, b, c, d, thinning from r0 to r1.
func vine(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r0: float, r1: float, color := BARK, steps := 14, kind := "panel") -> void:
	var rings := []
	var up := Vector3.ZERO
	for i in steps + 1:
		var t := float(i) / steps
		var p := a.bezier_interpolate(b, c, d, t)
		var ahead := a.bezier_derivative(b, c, d, t).normalized()
		if up == Vector3.ZERO:
			up = Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT
		var u := ahead.cross(up).normalized()
		up = u.cross(ahead).normalized()
		var r := lerpf(r0, r1, t)
		var pts := []
		for k in 7:
			var w := TAU * k / 7.0
			pts.append(p + (u * cos(w) + up * sin(w)) * r)
		rings.append(pts)
	loft(rings, flat_colour(color), kind)


## A leaf or petal from root to tip, cupped towards "face", with a glowing vein.
func leaf(root: Vector3, tip: Vector3, width: float, face: Vector3, color := LEAF, vein := true, cup := 0.18) -> void:
	var along := tip - root
	var side := along.cross(face).normalized()
	var lift := side.cross(along).normalized()
	if lift.dot(face) < 0:
		lift = -lift
	var steps := 8
	var mid := []
	var l := []
	var r := []
	for i in steps + 1:
		var t := float(i) / steps
		var w := sin(PI * pow(t, 0.8)) * width / 2.0
		var p := root + along * t + lift * sin(PI * t) * along.length() * cup * 0.5
		mid.append(p)
		l.append(p - side * w + lift * w * cup * 2.0)
		r.append(p + side * w + lift * w * cup * 2.0)
	for i in steps:
		var c := color if i % 2 == 0 else color.darkened(0.08)
		quad(mid[i], mid[i + 1], l[i + 1], l[i], c, mid[i] - lift * width)
		quad(mid[i], mid[i + 1], r[i + 1], r[i], c.darkened(0.1), mid[i] - lift * width)
		_beam(l[i], l[i + 1], width * 0.025, color.darkened(0.3))
		_beam(r[i], r[i + 1], width * 0.025, color.darkened(0.3))
		if vein:
			_beam(mid[i] + lift * width * 0.015, mid[i + 1] + lift * width * 0.015, width * 0.028 * (1.0 - i / 10.0), GLOWV, "glow")


## A glowing blister: what the Accord has for windows.
func sac(at: Vector3, r: float, color := GLOWV, halo := true) -> void:
	var rings := []
	for a: float in [-1.45, -0.8, 0.0, 0.8, 1.45]:
		rings.append(ring(at + Vector3(0, 0, sin(a) * r), cos(a) * r, cos(a) * r, cos(a) * r, 8))
	loft(rings, func(i: int, k: int) -> Color: return SOFT if i == 1 and k in [2, 3] else (color if i % 2 == 0 else color.darkened(0.2)), "glow")
	if halo:
		lamps.append([at, color, r * 1.5])


## Spots of light along both flanks of a body of half width w.
func freckles(w: float, y: float, z0: float, z1: float, count: int, r: float) -> void:
	for i in count:
		var t := (i + 0.5) / count
		for s in [-1.0, 1.0]:
			sac(Vector3(s * w, y + rng.randf_range(-r, r) * 1.5, lerpf(z0, z1, t)), r * rng.randf_range(0.6, 1.2), GLOWV, i % 3 == 0)


## A clear living dome over an eye or a garden.
func dome(at: Vector3, rx: float, ry: float, rz: float, color := Color("#7a4fb0")) -> void:
	var rings := []
	for s: Array in [[-1.0, 0.2], [-0.75, 0.7], [-0.3, 1.0], [0.3, 1.0], [0.75, 0.7], [1.0, 0.2]]:
		rings.append(ring(at + Vector3(0, 0, s[0] * rz), rx * s[1], ry * s[1], ry * 0.3, 12))
	loft(rings, flat_colour(color), "glass")
	for i in range(rings.size() - 1):
		for k in [1, 3, 5]:
			_beam(rings[i][k], rings[i + 1][k], rx * 0.035, BARK)


## A living drive: a flower throat breathing violet.
func bloom(at: Vector3, r: float) -> void:
	tube(at.x, at.y, [[at.z - r * 1.6, r * 0.6], [at.z - r * 0.5, r], [at.z, r * 0.9]], flat_colour(ROOT), 10)
	tube(at.x, at.y, [[at.z, r * 0.7], [at.z + r * 0.08, r * 0.7]], flat_colour(GLOWV), 10, "glow")
	tube(at.x, at.y, [[at.z + r * 0.08, r * 0.35], [at.z + r * 0.16, r * 0.35]], flat_colour(Color("#f6ecff")), 10, "glow")
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var out := Vector3(cos(a), sin(a), 0)
		leaf(at + out * r * 0.85 + Vector3(0, 0, -r * 0.6), at + out * r * 1.7 + Vector3(0, 0, r * 1.2), r * 0.8, out, PLUM, false, -0.15)
	lamps.append([at + Vector3(0, 0, r * 0.6), GLOWV, r * 2.8])


func _z_around(n: int, r: float, z: float, turn := 0.0) -> Array:
	var out := []
	for k in n:
		var a := PI / 2.0 + TAU * k / n + turn
		out.append(Vector3(cos(a) * r, sin(a) * r, z))
	return out


# ---------------------------------------------------------------- small

## Seedling fighter, about 26 m: a sharp seed with two leaves for wings.
func seedling() -> Node3D:
	uv_scale = 7.0
	body([[-13, 0.1, 0.1, 0.1], [-8, 1.3, 1.0, 0.9], [-1, 2.2, 1.7, 1.5], [6, 1.6, 1.2, 1.1], [9, 0.8, 0.6, 0.6]])
	dome(Vector3(0, 1.2, -3.5), 1.2, 1.3, 3.6)
	for s in [-1.0, 1.0]:
		leaf(Vector3(s * 1.6, 0, -1), Vector3(s * 10.5, 1.0, 8), 5.0, Vector3.UP, LEAF)
		leaf(Vector3(s * 1.2, -0.6, 3), Vector3(s * 5.0, -3.4, 10), 2.4, Vector3.UP, PLUM, false)
		vine(Vector3(s * 1.5, -0.8, -5), Vector3(s * 3.5, -1.5, -8), Vector3(s * 3.0, -1.2, -12), Vector3(s * 1.4, -0.8, -15), 0.45, 0.06, PALE)
	bloom(Vector3(0, 0, 10.2), 1.15)
	freckles(2.15, 0.2, -5, 3, 3, 0.28)
	return finish()


## Drifter courier, about 36 m: news carried on a floating seed with a long tail.
func drifter() -> Node3D:
	uv_scale = 8.0
	body([[-18, 0.2, 0.2, 0.2], [-14, 2.2, 1.9, 1.7], [-7, 3.2, 2.8, 2.4], [-1, 1.8, 1.5, 1.4], [6, 0.7, 0.6, 0.6], [10, 0.5, 0.4, 0.4]], 0, 0, PALE, LEAF)
	dome(Vector3(0, 2.2, -10), 1.7, 1.5, 3.4)
	for p: Vector3 in _z_around(5, 1.0, 9.0):
		var out := Vector3(p.x, p.y, 0).normalized()
		vine(p, p + out * 3 + Vector3(0, 0, 3), out * 7.5 + Vector3(0, 0, 13), out * 5.5 + Vector3(0, 0, 21), 0.35, 0.05, PLUM)
		sac(out * 5.5 + Vector3(0, 0, 21), 0.45)
		leaf(out * 1.6 + Vector3(0, 0, -5), out * 6.0 + Vector3(0, 0, 7), 2.6, out, LEAF, false)
	bloom(Vector3(0, 0, 10.6), 1.0)
	freckles(3.0, 0.3, -12, -4, 3, 0.4)
	return finish()


# ---------------------------------------------------------------- medium

## Thornback gunship, about 110 m: the Accord's reluctant answer to pirates.
func thornback() -> Node3D:
	uv_scale = 22.0
	body([[-48, 2, 2, 2], [-38, 9, 6, 7], [-16, 15, 9, 10], [8, 18, 12, 11], [28, 12, 8, 8], [40, 5, 4, 4]], 0, 0, ROOT.lightened(0.1), MOSS)
	for i in 6:
		var z := -30.0 + i * 11.0
		var h := 12.0 + sin(PI * (i + 0.5) / 6.0) * 7.0
		vine(Vector3(0, h - 6, z), Vector3(0, h + 3, z + 1), Vector3(0, h + 9, z + 5), Vector3(0, h + 11, z + 13), 3.0, 0.15, PALE, 8)
		for s in [-1.0, 1.0]:
			vine(Vector3(s * 11, 3, z), Vector3(s * 19, 6, z), Vector3(s * 23, 7, z + 4), Vector3(s * 25, 5, z + 11), 2.0, 0.1, PALE, 8)
	for s in [-1.0, 1.0]:
		# Seed cannons: long pods that spit.
		body([[-52, 0.6, 0.6, 0.6], [-44, 3.2, 3.2, 3.2], [-28, 4.6, 4.2, 4.2], [-12, 2.0, 2.0, 2.0]], -5, s * 17.0, PLUM, PETAL, 10)
		sac(Vector3(s * 17, -5, -53), 1.8)
		leaf(Vector3(s * 12, -3, 6), Vector3(s * 40, -8, 38), 17.0, Vector3.UP, MOSS)
	sac(Vector3(-7, 6, -34), 2.6)
	sac(Vector3(7, 6, -34), 2.6)
	bloom(Vector3(0, 0, 45), 6.0)
	freckles(17.6, -1.0, -8, 18, 5, 1.3)
	return finish()


## Gourd freighter, about 180 m: the cargo grows fat along the stem.
func gourd() -> Node3D:
	uv_scale = 26.0
	body([[-92, 1, 1, 1], [-80, 9, 8, 7], [-64, 12, 10, 9], [-50, 5, 4, 4]], 0, 0, LEAF, PALE)
	dome(Vector3(0, 8, -70), 7, 6, 12)
	vine(Vector3(0, 0, -55), Vector3(0, 8, -20), Vector3(0, -8, 30), Vector3(0, 0, 68), 4.0, 4.0, BARK, 20)
	for i in 4:
		var z := -32.0 + i * 25.0
		for p: Vector3 in _z_around(3, 17.0, z, i * PI / 3.0):
			body([[p.z - 14, 1, 1, 1], [p.z - 8, 10, 10, 10], [p.z + 3, 11.5, 11.5, 11.5], [p.z + 13, 3, 3, 3]], p.y, p.x,
				[PALE, LEAF, PETAL, MOSS][rng.randi_range(0, 3)], BARK, 10)
			vine(Vector3(0, 0, z - 16), Vector3(p.x * 0.3, p.y * 0.3, z - 20), Vector3(p.x, p.y, z - 20), Vector3(p.x, p.y, z - 13), 1.6, 1.0, ROOT, 8)
	body([[62, 6, 6, 6], [72, 15, 13, 12], [86, 12, 11, 10], [92, 6, 6, 6]])
	bloom(Vector3(0, 0, 99), 7.0)
	freckles(14.5, 1.0, 68, 88, 4, 1.3)
	for s in [-1.0, 1.0]:
		leaf(Vector3(s * 10, 4, 74), Vector3(s * 48, 22, 112), 20.0, Vector3.UP, MOSS)
	return finish()


# ---------------------------------------------------------------- large

## Mantis destroyer, about 520 m: two great hooked limbs and a hard shell.
func mantis() -> Node3D:
	uv_scale = 90.0
	body([[-200, 6, 8, 8], [-160, 26, 24, 22], [-90, 22, 20, 20], [-30, 44, 34, 30], [70, 62, 48, 38], [160, 46, 34, 30], [220, 14, 12, 12]], 0, 0, MOSS, ROOT)
	dome(Vector3(0, 22, -150), 18, 16, 36)
	for s in [-1.0, 1.0]:
		# Shell halves, slightly open over violet.
		leaf(Vector3(s * 14, 34, -30), Vector3(s * 52, 30, 230), 96.0, Vector3(s * 0.55, 1, 0).normalized(), PLUM)
		vine(Vector3(s * 30, -10, -50), Vector3(s * 100, -20, -90), Vector3(s * 100, -30, -220), Vector3(s * 30, -16, -290), 18.0, 2.0, BARK, 18)
		vine(Vector3(s * 92, -23, -140), Vector3(s * 70, -30, -170), Vector3(s * 45, -34, -180), Vector3(s * 25, -35, -168), 7.0, 0.5, PALE, 8)
		sac(Vector3(s * 96, -20, -130), 12.0)
		for i in 3:
			var z := -10.0 + i * 55.0
			vine(Vector3(s * 45, -20, z), Vector3(s * 85, -36, z + 8), Vector3(s * 96, -52, z + 40), Vector3(s * 80, -68, z + 72), 8.0, 0.6, BARK, 8)
		bloom(Vector3(s * 26, 0, 232), 15.0)
	freckles(60.0, -4.0, -20, 130, 9, 4.0)
	bloom(Vector3(0, -14, 240), 11.0)
	return finish()


## Orchard hauler, about 620 m: fields under glass, carried to where nothing grows.
func orchard() -> Node3D:
	uv_scale = 100.0
	body([[-300, 4, 4, 4], [-270, 34, 28, 26], [-225, 38, 32, 30], [-190, 14, 12, 12]], 0, 0, LEAF, PALE)
	dome(Vector3(0, 28, -248), 22, 18, 40)
	vine(Vector3(0, -6, -200), Vector3(0, -20, -60), Vector3(0, -20, 100), Vector3(0, -6, 230), 17.0, 17.0, BARK, 24)
	for i in 3:
		var z := -120.0 + i * 130.0
		body([[z - 60, 6, 2, 6], [z - 40, 66, 8, 30], [z + 40, 66, 8, 30], [z + 60, 6, 2, 6]], 6, 0, ROOT.lightened(0.15), BARK)
		dome(Vector3(0, 12, z), 58, 56, 50, Color("#8a5cc0"))
		for j in 16:
			var at := Vector3(rng.randf_range(-34, 34), 70.0 - rng.randf_range(0, 12), z + rng.randf_range(-38, 38))
			at.y = 12 + 56.0 * sqrt(maxf(1.0 - pow(at.x / 58.0, 2), 0.0)) + 1.0
			sac(at, rng.randf_range(2, 5), SAP, false)
		lamp(Vector3(0, 74, z), GLOWV, 40)
		for s in [-1.0, 1.0]:
			leaf(Vector3(s * 55, 0, z - 30), Vector3(s * 160, -20, z + 50), 62.0, Vector3.UP, MOSS)
	body([[225, 14, 12, 12], [250, 40, 34, 30], [290, 36, 30, 28], [310, 14, 14, 14]])
	for p: Vector3 in _z_around(3, 26.0, 326.0):
		bloom(p, 14.0)
	freckles(37.0, 2.0, 245, 290, 4, 3.6)
	return finish()


# ---------------------------------------------------------------- capital

## Worldtree carrier, about 1.7 km: a flying trunk, its fighters hanging from the
## boughs like fruit.
func worldtree() -> Node3D:
	uv_scale = 260.0
	body([[-760, 10, 10, 10], [-650, 80, 70, 70], [-430, 100, 88, 90], [-100, 85, 75, 78], [250, 110, 95, 95], [520, 140, 120, 110], [720, 80, 70, 70]], 0, 0, BARK.lightened(0.12), MOSS)
	dome(Vector3(0, 72, -560), 55, 46, 120)
	# Boughs.
	for s in [-1.0, 1.0]:
		for i in 4:
			var z := -330.0 + i * 220.0
			var tip := Vector3(s * (360 + (i % 2) * 70), 60 + i * 25, z + 190)
			var knee := Vector3(s * 210, -20, z - 10)
			vine(Vector3(s * 50, 0, z - 30), knee, Vector3(s * 340, 10, z + 60), tip, 38.0, 6.0, BARK, 16)
			leaf(tip, tip + Vector3(s * 100, 60, 150), 110.0, Vector3.UP, LEAF)
			leaf(tip, tip + Vector3(s * 130, -10, 40), 80.0, Vector3.UP, MOSS, false)
			leaf(tip, tip + Vector3(-s * 20, 110, 90), 80.0, Vector3(0, 0.3, -1).normalized(), PLUM, false)
			for j in 3:
				var at := Vector3(s * (170 + j * 62), -44 - (j % 2) * 26, z + 14 + j * 34)
				_beam(at, at + Vector3(0, 40, 0), 5, ROOT)
				sac(at, 17.0, GLOWV, j == 1)
		# Roots trailing aft round the drive.
		vine(Vector3(s * 90, -40, 560), Vector3(s * 250, -110, 660), Vector3(s * 160, -60, 860), Vector3(s * 250, -120, 1000), 40.0, 3.0, ROOT, 16)
		freckles(97.0, 0.0, -500, -150, 9, 9.0)
	for i in 5:
		var z := -380.0 + i * 190.0
		leaf(Vector3(0, 70, z), Vector3(0, 280 + (i % 2) * 60, z + 180), 130.0, Vector3(0, 0, -1), MOSS)
	bloom(Vector3(0, 0, 780), 85.0)
	return finish()


## Seedfall, about 2.1 km: the seed that wakes a dead world.
func seedfall() -> Node3D:
	uv_scale = 300.0
	body([[-900, 8, 8, 8], [-760, 130, 130, 130], [-480, 280, 280, 280], [-120, 320, 320, 320], [260, 240, 240, 240], [560, 110, 110, 110], [720, 70, 70, 70]], 0, 0, PALE, LEAF, 18)
	for p: Vector3 in _z_around(6, 1.0, 0.0):
		var out := Vector3(p.x, p.y, 0).normalized()
		leaf(out * 150 + Vector3(0, 0, 420), out * 250 + Vector3(0, 0, -860), 270.0, out, PLUM, true, 0.34)
		vine(out * 90 + Vector3(0, 0, 640), out * 220 + Vector3(0, 0, 800), out * 500 + Vector3(0, 0, 900), out * 430 + Vector3(0, 0, 1200), 30.0, 3.0, BARK, 14)
		sac(out * 430 + Vector3(0, 0, 1200), 30.0)
	for i in 130:
		var z := rng.randf_range(-420, 220)
		var a := rng.randf() * TAU
		sac(Vector3(cos(a) * 312, sin(a) * 312, z), rng.randf_range(6, 14), GLOWV, i % 9 == 0)
	sac(Vector3(0, 0, -915), 36.0, SAP)
	bloom(Vector3(0, 0, 790), 90.0)
	return finish()


# ---------------------------------------------------------------- stations

## The way in: a woody throat ringed with petals, facing -Z.
func _gate(z: float, w: float, h: float, depth: float) -> void:
	var r := w * 1.5
	var rings := []
	for s: Array in [[0.0, r * 1.06], [depth * 0.3, r * 1.15], [depth, r * 0.8]]:
		rings.append(ring(Vector3(0, 0, z + s[0]), s[1], s[1] * 0.62, s[1] * 0.62, 14))
	loft(rings, func(i: int, k: int) -> Color: return BARK if k % 2 == 0 else ROOT)
	for k in 10:
		var a := TAU * (k + 0.5) / 10.0
		var out := Vector3(cos(a), sin(a) * 0.62, 0)
		leaf(out * r + Vector3(0, 0, z + depth * 0.25), out * r * 1.55 + Vector3(0, 0, z - depth * 0.25), w * 0.66, Vector3.FORWARD, PETAL if k % 2 else PLUM, false)
	door(Vector3(0, 0, z - 1), w, h, PALE, GLOWV)


## Lily: the ordinary station, a flower open to its sun.
func lily() -> Node3D:
	uv_scale = 140.0
	body([[-200, 20, 20, 20], [-120, 150, 70, 90], [0, 190, 90, 110], [120, 150, 70, 90], [200, 20, 20, 20]], 0, 0, MOSS, LEAF, 18)
	dome(Vector3(0, 70, 0), 105, 130, 110)
	for k in 9:
		var a := TAU * k / 9.0 + 0.17
		var out := Vector3(cos(a), 0, sin(a))
		if out.z > -0.93:
			leaf(out * 140 + Vector3(0, 30, 0), out * 520 + Vector3(0, 150, 0), 230.0, Vector3.UP, PETAL, true, 0.28)
		var b := a + PI / 9.0
		var o2 := Vector3(cos(b), 0, sin(b))
		leaf(o2 * 130 + Vector3(0, -40, 0), o2 * 430 + Vector3(0, -130, 0), 170.0, Vector3.UP, MOSS, false, -0.2)
		sac(out * 186 + Vector3(0, -8, 0), 16.0)
	# Roots hanging below, drinking light.
	for k in 5:
		var a := TAU * k / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		vine(out * 60 + Vector3(0, -80, 0), out * 190 + Vector3(0, -220, 0), out * 20 + Vector3(0, -330, 0), out * 110 + Vector3(0, -470, 0), 32.0, 3.0, BARK, 16)
		sac(out * 110 + Vector3(0, -470, 0), 15.0)
	_gate(-330.0, 62.0, 28.0, 190.0)
	return finish()


## Greenhouse: a station that feeds a system, gourds on a spiralling stem.
func greenhouse() -> Node3D:
	uv_scale = 130.0
	vine(Vector3(0, -480, 40), Vector3(160, -200, -40), Vector3(-160, 180, 120), Vector3(0, 480, 40), 55.0, 26.0, BARK, 30)
	for i in 6:
		var a := i * 2.3
		var y := -360.0 + i * 142.0
		var at := Vector3(cos(a) * 250, y, sin(a) * 160 + 120)
		vine(Vector3(0, y - 50, 40), Vector3(at.x * 0.3, y, 80), Vector3(at.x * 0.6, y + 30, at.z), at, 20.0, 12.0, ROOT, 10)
		body([[at.z - 110, 8, 8, 8], [at.z - 60, 84, 70, 70], [at.z + 50, 90, 76, 76], [at.z + 110, 8, 8, 8]], at.y, at.x, ROOT.lightened(0.15), MOSS)
		dome(at + Vector3(0, 40, 0), 62, 70, 74, Color("#8a5cc0"))
		lamp(at + Vector3(0, 118, 0), SAP, 30)
		leaf(at + Vector3(0, -40, 0), at + Vector3(signf(cos(a)) * 220, -90, 60), 120.0, Vector3.UP, LEAF)
	body([[-190, 10, 10, 10], [-120, 80, 62, 62], [20, 70, 56, 56], [80, 30, 30, 30]], 0, 0, MOSS, LEAF)
	_gate(-290.0, 56.0, 25.0, 130.0)
	sac(Vector3(0, 510, 40), 34.0)
	return finish()


# ---------------------------------------------------------------- outposts

## Lichen: an outpost that has grown over its asteroid and begun to eat it.
func lichen() -> Node3D:
	uv_scale = 70.0
	rock(Vector3(0, 0, 60), Vector3(190, 140, 190), 63, Color("#6c625c"))
	for d: Array in [[Vector3(0.4, 0.9, 0), 0], [Vector3(-0.9, 0.3, -0.2), 1], [Vector3(0.7, -0.5, -0.5), 2], [Vector3(-0.3, 0.7, -0.6), 3], [Vector3(0.1, 0.6, 0.8), 4]]:
		var out: Vector3 = (d[0] as Vector3).normalized()
		var at := out * 176 + Vector3(0, 0, 60)
		var u := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := out.cross(u)
		for k in 6:
			var a: float = TAU * k / 6.0 + d[1]
			var side := u * cos(a) + v * sin(a)
			leaf(at, at + side * rng.randf_range(70, 120) - out * 18, 62.0, out, [MOSS, LEAF, PLUM][k % 3], k % 2 == 0, 0.3)
		sac(at + out * 18, 24.0)
	for s in [-1.0, 1.0]:
		vine(Vector3(s * 40, 0, -170), Vector3(s * 180, 60, -120), Vector3(s * 230, 20, 60), Vector3(s * 120, -110, 140), 22.0, 5.0, BARK, 18)
	body([[-215, 40, 30, 30], [-170, 66, 46, 46], [-100, 40, 34, 34]], 0, 0, MOSS, LEAF)
	_gate(-235.0, 34.0, 16.0, 40.0)
	return finish()


## Dewdrop: one garden bubble hung over a small moon.
func dewdrop() -> Node3D:
	uv_scale = 60.0
	body([[-85, 4, 4, 4], [-55, 80, 24, 70], [20, 105, 30, 100], [80, 70, 22, 60], [115, 4, 4, 4]], 0, 0, BARK.lightened(0.1), MOSS, 16)
	dome(Vector3(0, 22, 15), 92, 120, 90, Color("#8a5cc0"))
	for j in 26:
		var x := rng.randf_range(-55, 55)
		var z := rng.randf_range(-40, 70)
		sac(Vector3(x, 22 + 118.0 * sqrt(maxf(1.0 - pow(x / 92.0, 2) - pow((z - 15) / 100.0, 2), 0.0)), z), rng.randf_range(3, 7), SAP, j % 6 == 0)
	for k in 6:
		var a := TAU * k / 6.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		leaf(out * 80, out * 240 + Vector3(0, 46, 0), 96.0, Vector3.UP, LEAF, true, 0.25)
	vine(Vector3(0, -70, 20), Vector3(60, -140, 0), Vector3(-60, -200, 40), Vector3(0, -270, 20), 18.0, 2.0, BARK, 18)
	sac(Vector3(0, -274, 20), 12.0)
	_gate(-135.0, 22.0, 10.0, 70.0)
	return finish()


# ---------------------------------------------------------------- hub

## A woven ring about the Z axis: three boughs twisted round each other.
func _braid(z: float, radius: float, spread: float, thick: float, twists: int) -> void:
	for strand in 3:
		var segs := 120
		var prev := Vector3.ZERO
		var pts := []
		for i in segs + 1:
			var a := TAU * i / segs
			var w := a * twists + TAU * strand / 3.0
			var out := Vector3(cos(a), sin(a), 0)
			pts.append(out * (radius + cos(w) * spread) + Vector3(0, 0, z + sin(w) * spread))
		for i in segs:
			var dir: Vector3 = (pts[i + 1] - pts[i])
			vine(pts[i], pts[i] + dir / 3.0, pts[i] + dir * 2.0 / 3.0, pts[i + 1], thick, thick, [BARK, MOSS, ROOT.lightened(0.15)][strand], 1)


## Heartwood: the Accord's capital hub, about 4.6 km. The great hub's plan (still
## trunk with the way in, wheels spinning round it) as one living tree: two woven
## rings hung with gardens, and vast leaves behind to drink the sun.
func heartwood() -> Node3D:
	uv_scale = 320.0
	body([[-2150, 420, 330, 330], [-1980, 500, 420, 420], [-1600, 340, 320, 320], [-900, 400, 380, 380], [-200, 330, 320, 320], [500, 520, 500, 500], [1100, 340, 320, 320], [1600, 240, 230, 230], [2000, 60, 60, 60]], 0, 0, BARK.lightened(0.1), MOSS, 18)
	_gate(-2330.0, 190.0, 85.0, 230.0)
	for i in 260:
		var z := rng.randf_range(-1850, 1000)
		var a := rng.randf() * TAU
		var r := 362.0 + (130.0 if z > 250 and z < 800 else 0.0)
		sac(Vector3(cos(a) * r, sin(a) * r, z), rng.randf_range(9, 18), GLOWV, i % 8 == 0)
	ring_part()
	for ring_at: Array in [[-600.0, 1300.0, 6, 0.0], [350.0, 1780.0, 8, PI / 8.0]]:
		var z: float = ring_at[0]
		var radius: float = ring_at[1]
		var n: int = ring_at[2]
		_braid(z, radius, 90.0, 56.0, n * 2)
		for k in n:
			var a: float = TAU * k / n + ring_at[3]
			var out := Vector3(cos(a), sin(a), 0)
			var side := Vector3(-out.y, out.x, 0)
			vine(out * 300 + Vector3(0, 0, z), out * radius * 0.45 + side * 200 + Vector3(0, 0, z - 60),
				out * radius * 0.7 - side * 200 + Vector3(0, 0, z + 60), out * radius + Vector3(0, 0, z), 90.0, 50.0, BARK, 18)
			# A garden pod riding the rim over each bough.
			var mid := out * (radius + 190) + Vector3(0, 0, z)
			sac(mid, 115.0, Color("#8a5cc0"), false)
			lamps.append([mid, GLOWV, 150.0])
			for t in [-1.0, 1.0]:
				leaf(out * radius + Vector3(0, 0, z), out * (radius + 260) + side * (t * 300) + Vector3(0, 0, z - 40), 190.0, Vector3.FORWARD, LEAF if t < 0 else MOSS)
	ring_part()
	for p: Vector3 in _z_around(5, 1.0, 0.0, 0.3):
		var out := Vector3(p.x, p.y, 0).normalized()
		vine(out * 180 + Vector3(0, 0, 1300), out * 500 + Vector3(0, 0, 1500), out * 800 + Vector3(0, 0, 1450), out * 900 + Vector3(0, 0, 1600), 100.0, 40.0, BARK, 14)
		leaf(out * 800 + Vector3(0, 0, 1580), out * 2350 + Vector3(0, 0, 2050), 820.0, Vector3.FORWARD, LEAF, true, 0.12)
		vine(out * 90 + Vector3(0, 0, 1800), out * 300 + Vector3(0, 0, 2100), out * 100 + Vector3(0, 0, 2400), out * 420 + Vector3(0, 0, 2600), 70.0, 6.0, ROOT, 16)
		sac(out * 420 + Vector3(0, 0, 2600), 40.0)
	bloom(Vector3(0, 0, 2080), 150.0)
	return finish()


# ---------------------------------------------------------------- mining

## Burrower, about 115 m: mandibles that grip a rock and roots that drink from it.
func miner() -> Node3D:
	uv_scale = 20.0
	body([[-20, 5, 4, 4], [-10, 11, 9, 9], [6, 13, 11, 11], [22, 7, 6, 6], [30, 5, 4, 4]], 0, 0, ROOT.lightened(0.1), MOSS)
	dome(Vector3(0, 10, -8), 5, 4, 8)
	rock(Vector3(0, -3, -45), Vector3(11, 10, 11), 41)
	for s in [-1.0, 1.0]:
		vine(Vector3(s * 9, 0, -12), Vector3(s * 28, 2, -24), Vector3(s * 26, -2, -52), Vector3(s * 6, -3, -64), 4.0, 0.4, PALE, 16)
		vine(Vector3(s * 6, -7, -14), Vector3(s * 10, -18, -30), Vector3(s * 14, -14, -46), Vector3(s * 5, -10, -50), 1.8, 0.2, BARK, 12)
		leaf(Vector3(s * 11, 2, 2), Vector3(s * 34, 10, 30), 15.0, Vector3.UP, MOSS)
		sac(Vector3(s * 8, 5, -16), 2.4)
	# Roots into the stone.
	for d: float in [-6.0, 0.0, 6.0]:
		vine(Vector3(d * 0.4, -2, -20), Vector3(d, 3, -28), Vector3(d * 1.2, 4, -34), Vector3(d * 0.7, 3, -38), 1.2, 0.3, PLUM, 8, "glow")
	# The crop of ore swells in pods behind.
	for p: Vector3 in _z_around(3, 11.0, 38.0, PI):
		body([[p.z - 10, 1, 1, 1], [p.z - 4, 8, 8, 8], [p.z + 5, 8.5, 8.5, 8.5], [p.z + 13, 2, 2, 2]], p.y, p.x, PETAL, BARK, 10)
		sac(p + Vector3(0, 0, 13), 1.6)
	bloom(Vector3(0, 0, 57), 6.0)
	freckles(12.6, 0.0, -6, 14, 4, 1.2)
	return finish()
