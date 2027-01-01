## The Choir: people merged with their machines. Faceted dark shards in threes and
## sixes, pale silver edges, thin red seams, sensor eyes where windows would be.
## Parts hover clear of each other, held in place, and every copy is identical.
extends "faction_kit.gd"

const MODELS := ["cantor", "echo", "tenor", "psalm", "dirge", "litany", "antiphon", "refrain",
	"node", "chorus", "thorn", "quiet_eye", "unison", "miner"]
const HUB := "unison"

const HIDE := Color("#56535f")
const DEEP := Color("#2e2b36")
const MID := Color("#77737f")
const EDGE := Color("#c9c6d1")
const BLOOD := Color("#b51f33")
const RED := Color("#ff2f45")
const CORE := Color("#ffb0a8")


# ---------------------------------------------------------------- parts

func _around(centre: Vector3, axis: Vector3, r: float, sides: int, turn: float) -> Array:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := u.cross(axis).normalized()
	var out := []
	for k in sides:
		var a := TAU * k / sides + turn
		out.append(centre + (u * cos(a) + v * sin(a)) * r)
	return out


## A pointed crystal from a to b, widest "at" of the way along, with silver edges.
func shard(a: Vector3, b: Vector3, r: float, at := 0.4, sides := 6, color := HIDE, turn := 0.0, edged := true) -> void:
	var axis := (b - a).normalized()
	var waist := _around(a.lerp(b, at), axis, r, sides, turn)
	var centre := a.lerp(b, at)
	for k in sides:
		var j := (k + 1) % sides
		var c := color if k % 2 == 0 else color.lerp(DEEP, 0.55)
		tri(a, waist[k], waist[j], c, centre)
		tri(b, waist[j], waist[k], c.lerp(DEEP, 0.2), centre)
		if edged:
			_beam(a, waist[k], r * 0.06, EDGE)
			_beam(waist[k], b, r * 0.06, EDGE)


## A thin line of red light.
func seam(a: Vector3, b: Vector3, width: float) -> void:
	_beam(a, b, width, RED, "glow")


## A sensor: a red lens in a silver hexagon, facing "out".
func eye(at: Vector3, r: float, out: Vector3, glow := true) -> void:
	var outer := _around(at, out, r, 6, 0.0)
	var mid := _around(at + out * r * 0.25, out, r * 0.72, 6, 0.0)
	var inner := _around(at + out * r * 0.3, out, r * 0.42, 6, 0.0)
	for k in 6:
		var j := (k + 1) % 6
		quad(outer[k], outer[j], mid[j], mid[k], EDGE if k % 2 == 0 else MID, at - out * r)
		quad(mid[k], mid[j], inner[j], inner[k], DEEP, at - out * r)
		tri(at + out * r * 0.45, inner[k], inner[j], RED, at - out * r, "glow")
	if glow:
		lamps.append([at + out * r * 0.6, RED, r * 1.3])


## A red ring of light, round an axis.
func halo(at: Vector3, r: float, width: float, axis := Vector3.BACK, sides := 6, turn := 0.0) -> void:
	var p := _around(at, axis, r, sides, turn)
	for k in sides:
		seam(p[k], p[(k + 1) % sides], width)


## A drive: a hollow hexagon with a red-white heart and no nozzle.
func voice(at: Vector3, r: float) -> void:
	var p := _around(at, Vector3.BACK, r, 6, 0.0)
	for k in 6:
		_beam(p[k], p[(k + 1) % 6], r * 0.3, DEEP)
		_beam(p[k] + Vector3(0, 0, -r * 0.6), p[k], r * 0.18, EDGE)
	var q := _around(at + Vector3(0, 0, r * 0.05), Vector3.BACK, r * 0.62, 6, 0.0)
	for k in 6:
		tri(at + Vector3(0, 0, r * 0.3), q[k], q[(k + 1) % 6], CORE, at, "glow")
	lamps.append([at + Vector3(0, 0, r * 0.5), RED, r * 2.4])


## Threefold (or n-fold) places around the Z axis, first one on top.
func around_z(n: int, r: float, z: float, turn := 0.0) -> Array:
	var out := []
	for k in n:
		var a := PI / 2.0 + TAU * k / n + turn
		out.append(Vector3(cos(a) * r, sin(a) * r, z))
	return out


## A small drone, the Choir's unit of everything.
func mote(at: Vector3, s: float) -> void:
	shard(at + Vector3(0, 0, -s * 2), at + Vector3(0, 0, s), s * 0.55, 0.7, 3, MID, PI / 2.0, false)
	lamps.append([at + Vector3(0, 0, s * 1.1), RED, s * 0.9])


# ---------------------------------------------------------------- small

## Cantor fighter, about 26 m: a needle and three blades that never touch it.
func cantor() -> Node3D:
	uv_scale = 5.0
	shard(Vector3(0, 0, -15), Vector3(0, 0, 9), 2.0, 0.62)
	eye(Vector3(0, 1.45, -5), 0.8, Vector3(0, 0.95, -0.3).normalized())
	for p: Vector3 in around_z(3, 5.0, 3.0):
		var out := Vector3(p.x, p.y, 0).normalized()
		shard(p * Vector3(0.8, 0.8, 1) + Vector3(0, 0, -7), p + out * 0.8 + Vector3(0, 0, 8), 0.95, 0.75, 4, HIDE)
		seam(out * 1.6 + Vector3(0, 0, 2), p * Vector3(0.92, 0.92, 1), 0.14)
		seam(p * Vector3(0.83, 0.83, 1) + out * 0.75 + Vector3(0, 0, -5), p + out * 1.4 + Vector3(0, 0, 4), 0.2)
	voice(Vector3(0, 0, 10.0), 1.2)
	return finish()


## Echo courier, about 34 m: a tuning fork, the news held between the prongs.
func echo() -> Node3D:
	uv_scale = 5.0
	for s in [-1.0, 1.0]:
		shard(Vector3(s * 2.6, 0, -20), Vector3(s * 3.6, 0, 12), 1.5, 0.7)
		seam(Vector3(s * 1.7, 0, -12), Vector3(s * 2.3, 0, 3), 0.18)
		voice(Vector3(s * 3.5, 0, 13.0), 1.1)
		eye(Vector3(s * 4.55, 0.4, 2), 0.55, Vector3(s, 0.3, 0).normalized())
		shard(Vector3(s * 1.0, -0.2, 7), Vector3(s * 3.0, 0, 7), 0.7, 0.5, 4, DEEP)
	shard(Vector3(0, 0, -6), Vector3(0, 0, 12), 2.2, 0.55, 6, MID)
	eye(Vector3(0, 1.9, 2), 1.0, Vector3.UP)
	halo(Vector3(0, 0, -10), 1.5, 0.22)
	halo(Vector3(0, 0, -13), 1.1, 0.18)
	shard(Vector3(0, 2.6, 5), Vector3(0, 7.5, 12), 0.6, 0.3, 4, HIDE)
	return finish()


# ---------------------------------------------------------------- medium

## Tenor gunship, about 110 m: three lances round one mind.
func tenor() -> Node3D:
	uv_scale = 16.0
	shard(Vector3(0, 0, -38), Vector3(0, 0, 42), 11.0, 0.55)
	eye(Vector3(0, 8.6, -4), 4.0, Vector3.UP)
	eye(Vector3(-8.6, -2, -4), 3.0, Vector3(-1, -0.3, 0).normalized())
	eye(Vector3(8.6, -2, -4), 3.0, Vector3(1, -0.3, 0).normalized())
	for p: Vector3 in around_z(3, 22.0, 0.0, PI / 3.0):
		var out := Vector3(p.x, p.y, 0).normalized()
		shard(p + Vector3(0, 0, -62), p + Vector3(0, 0, 34), 4.6, 0.7)
		seam(p + Vector3(0, 0, -62), p + Vector3(0, 0, -78), 0.9)
		shard(out * 8 + Vector3(0, 0, 10), out * 20 + Vector3(0, 0, 20), 2.6, 0.5, 4, DEEP)
		seam(out * 9 + Vector3(0, 0, -6), out * 18 + Vector3(0, 0, -20), 0.6)
		voice(p + Vector3(0, 0, 36), 3.0)
	halo(Vector3(0, 0, -24), 13.0, 0.8)
	voice(Vector3(0, 0, 45), 4.6)
	return finish()


## Psalm carrier of goods, about 180 m: identical cells keeping station round a spine.
func psalm() -> Node3D:
	uv_scale = 20.0
	shard(Vector3(0, 0, -95), Vector3(0, 0, -45), 11.0, 0.6)
	eye(Vector3(0, 8.6, -68), 4.0, Vector3(0, 0.95, -0.3).normalized())
	seam(Vector3(0, 0, -45), Vector3(0, 0, 62), 1.6)
	for i in 4:
		var z := -30.0 + i * 25.0
		halo(Vector3(0, 0, z), 8.0, 0.7)
		for p: Vector3 in around_z(3, 18.0, z, PI / 3.0 if i % 2 == 0 else 0.0):
			shard(p + Vector3(0, 0, -11), p + Vector3(0, 0, 11), 9.0, 0.5, 6, HIDE)
			halo(p, 9.6, 0.45)
	shard(Vector3(0, 0, 62), Vector3(0, 0, 100), 14.0, 0.45, 6, MID)
	for p: Vector3 in around_z(3, 17.0, 90.0):
		voice(p, 4.5)
	eye(Vector3(0, 12.0, 79), 5.0, Vector3.UP)
	return finish()


# ---------------------------------------------------------------- large

## Dirge destroyer, about 520 m: a great fork that sings down the middle.
func dirge() -> Node3D:
	uv_scale = 70.0
	for p: Vector3 in [Vector3(-42, 16, 0), Vector3(42, 16, 0), Vector3(0, -40, 0)]:
		shard(p + Vector3(0, 0, -270), p + Vector3(0, 0, 160), 22.0, 0.72)
		var out := p.normalized()
		seam(p + out * 20 + Vector3(0, 0, -110), p + out * 22 + Vector3(0, 0, 36), 3.0)
		eye(p + out * 20 + Vector3(0, 0, 60), 9.0, out)
		voice(p + Vector3(0, 0, 168), 13.0)
		shard(p * 0.25 + Vector3(0, 0, 80), p * 0.85 + Vector3(0, 0, 80), 11.0, 0.5, 4, DEEP)
	shard(Vector3(0, 0, 20), Vector3(0, 0, 220), 36.0, 0.5, 6, MID)
	eye(Vector3(0, 30, 120), 15.0, Vector3(0, 1, 0))
	seam(Vector3(0, 0, -190), Vector3(0, 0, 20), 4.0)
	for i in 4:
		halo(Vector3(0, 0, -190 + i * 52.0), 14.0 + i * 3.0, 2.2)
	lamp(Vector3(0, 0, -200), RED, 40)
	voice(Vector3(0, 0, 232), 17.0)
	return finish()


## Litany hauler, about 640 m: the same great cell, said again and again.
func litany() -> Node3D:
	uv_scale = 80.0
	shard(Vector3(0, 0, -330), Vector3(0, 0, -220), 32.0, 0.65)
	eye(Vector3(0, 26, -255), 11.0, Vector3(0, 0.95, -0.3).normalized())
	for i in 5:
		var z := -160.0 + i * 92.0
		shard(Vector3(0, 0, z - 40), Vector3(0, 0, z + 40), 58.0, 0.5, 6, HIDE, PI / 6.0 * (i % 2))
		halo(Vector3(0, 0, z), 62.0, 2.6, Vector3.BACK, 6, PI / 6.0 * (i % 2))
		eye(Vector3(0, 50, z), 9.0, Vector3.UP, false)
		seam(Vector3(0, 0, z + 40), Vector3(0, 0, z + 52), 6.0)
	for p: Vector3 in around_z(3, 84.0, 0.0, PI / 3.0):
		shard(p + Vector3(0, 0, -200), p + Vector3(0, 0, 300), 9.0, 0.8, 4, MID)
		voice(p + Vector3(0, 0, 306), 11.0)
	return finish()


# ---------------------------------------------------------------- capital

## Antiphon carrier, about 1.7 km: six blades round an open heart, where the
## fighters gather and leave as one.
func antiphon() -> Node3D:
	uv_scale = 220.0
	for i in 6:
		var p: Vector3 = around_z(6, 250.0, 0.0)[i]
		var out := p.normalized()
		shard(p * 0.8 + Vector3(0, 0, -820), p + Vector3(0, 0, 640), 74.0, 0.68)
		seam(p * 0.97 + out * 66 + Vector3(0, 0, -220), p + out * 68 + Vector3(0, 0, 150), 9.0)
		eye(p + out * 68 + Vector3(0, 0, 260), 30.0, out)
		voice(p + Vector3(0, 0, 665), 40.0)
		seam(p * 0.76 + Vector3(0, 0, 180), out * 82 + Vector3(0, 0, 180), 6.0)
	shard(Vector3(0, 0, -60), Vector3(0, 0, 720), 105.0, 0.55, 6, MID)
	for z: float in [-420.0, -200.0, 20.0]:
		halo(Vector3(0, 0, z), 175.0, 9.0, Vector3.BACK, 6, PI / 2.0)
	eye(Vector3(0, 90, 370), 46.0, Vector3.UP)
	# A wing of motes, each exactly like the last.
	for row in 4:
		for p: Vector3 in around_z(6, 40.0 + row * 14.0, -420.0 - row * 180.0, row * PI / 6.0):
			mote(p, 9.0)
	voice(Vector3(0, 0, 745), 62.0)
	return finish()


## Refrain colony ship, about 2 km: the sleepers, in cells round a single spine.
func refrain() -> Node3D:
	uv_scale = 240.0
	shard(Vector3(0, 0, -1000), Vector3(0, 0, -600), 130.0, 0.65)
	eye(Vector3(0, 108, -740), 40.0, Vector3(0, 0.95, -0.3).normalized())
	shard(Vector3(0, 0, -700), Vector3(0, 0, 800), 40.0, 0.5, 6, DEEP, 0.0, false)
	for i in 6:
		var z := -450.0 + i * 190.0
		halo(Vector3(0, 0, z), 150.0, 7.0)
		for p: Vector3 in around_z(6, 150.0, z, (i % 2) * PI / 6.0):
			shard(p * 0.55 + Vector3(0, 0, z * 0.45), p * 1.6 + Vector3(0, 0, z * -0.6), 40.0, 0.62, 6, HIDE)
			lamps.append([p * 1.62 + Vector3(0, 0, z * -0.6 + z), RED, 13.0])
	shard(Vector3(0, 0, 680), Vector3(0, 0, 1000), 160.0, 0.5, 6, MID)
	for p: Vector3 in around_z(3, 190.0, 900.0):
		shard(p * 0.4 + Vector3(0, 0, -80), p + Vector3(0, 0, -80), 24.0, 0.5, 4, DEEP)
		shard(p + Vector3(0, 0, -250), p + Vector3(0, 0, 60), 40.0, 0.7)
		voice(p + Vector3(0, 0, 80), 30.0)
	voice(Vector3(0, 0, 1030), 60.0)
	return finish()


# ---------------------------------------------------------------- stations

## The way in, on a face looking -Z: a hexagonal head with the slot cut in it.
func _gate(z: float, w: float, h: float, depth: float) -> void:
	var rings := []
	var r := w * 1.7
	for s: Array in [[0.0, r], [depth, r * 1.15], [depth * 2.0, r * 0.75]]:
		var pts := []
		for k in 6:
			var a := TAU * k / 6.0
			pts.append(Vector3(cos(a) * s[1], sin(a) * s[1] * 0.75, z + s[0]))
		rings.append(pts)
	loft(rings, func(_i: int, k: int) -> Color: return HIDE if k % 2 == 0 else DEEP)
	for k in 6:
		_beam(rings[0][k], rings[0][(k + 1) % 6], h * 0.14, EDGE)
		seam(rings[0][k] * 0.98 + Vector3(0, 0, z * 0.02 - 1), rings[1][k], h * 0.06)
	door(Vector3(0, 0, z - 1), w, h, EDGE, RED)


## Node: the ordinary station, one great crystal with its shards in attendance.
func node() -> Node3D:
	uv_scale = 130.0
	shard(Vector3(0, -520, 0), Vector3(0, 520, 0), 230.0, 0.5, 6, HIDE, PI / 6.0)
	halo(Vector3.ZERO, 238.0, 7.0, Vector3.UP, 6, PI / 6.0)
	halo(Vector3.ZERO, 360.0, 5.0, Vector3.UP, 6, PI / 6.0)
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		shard(out * 390 + Vector3(0, -170, 0), out * 390 + Vector3(0, 170, 0), 46.0, 0.5, 6, MID)
		eye(out * 438, 16.0, out)
		seam(out * 240, out * 346, 3.0)
		eye(out * 165 + Vector3(0, 140, 0), 20.0, (out + Vector3(0, 0.45, 0)).normalized(), false)
	_gate(-330.0, 66.0, 30.0, 60.0)
	lamp(Vector3(0, 530, 0), RED, 45)
	return finish()


## Chorus: seven identical spires that share one gate.
func chorus() -> Node3D:
	uv_scale = 130.0
	var spots := [Vector3.ZERO]
	for k in 6:
		var a := TAU * k / 6.0
		spots.append(Vector3(cos(a), 0, sin(a)) * 330.0)
	for i in spots.size():
		var p: Vector3 = spots[i]
		var tall := 1.0 if i == 0 else 0.72
		shard(p + Vector3(0, -360 * tall, 0), p + Vector3(0, 480 * tall, 0), 90.0 * (1.15 if i == 0 else 1.0), 0.45, 6, HIDE)
		halo(p + Vector3(0, -50 * tall, 0), 100.0 if i else 116.0, 4.0, Vector3.UP, 6, 0.0)
		eye(p + Vector3(0, 120 * tall, -74), 17.0, Vector3(0, 0.3, -1).normalized(), false)
		lamp(p + Vector3(0, 490 * tall, 0), RED, 30)
		if i:
			seam(p + Vector3(0, -40, 0), Vector3(0, -40, 0), 6.0)
			shard(Vector3(0, -40, 0), p + Vector3(0, -40, 0), 20.0, 0.5, 4, DEEP)
	_gate(-460.0, 66.0, 30.0, 70.0)
	shard(Vector3(0, 0, -390), Vector3(0, -30, -40), 46.0, 0.3, 6, MID)
	return finish()


# ---------------------------------------------------------------- outposts

## Thorn: a listening post driven into an asteroid.
func thorn() -> Node3D:
	uv_scale = 70.0
	rock(Vector3(0, 0, 50), Vector3(180, 140, 180), 47, Color("#605660"))
	for d: Array in [[Vector3(0.1, 1, 0.1), 420.0, 46.0], [Vector3(-0.8, 0.55, 0.2), 340.0, 32.0],
			[Vector3(0.85, 0.3, 0.3), 320.0, 32.0], [Vector3(0.2, -1, 0.1), 300.0, 28.0], [Vector3(-0.3, 0.1, 1), 310.0, 26.0]]:
		var out: Vector3 = (d[0] as Vector3).normalized()
		shard(out * 60 + Vector3(0, 0, 50), out * d[1] + Vector3(0, 0, 50), d[2], 0.55)
		seam(out * (d[1] * 0.98) + Vector3(0, 0, 50), out * (d[1] + 60) + Vector3(0, 0, 50), 4.0)
		halo(out * (d[1] * 0.75) + Vector3(0, 0, 50), d[2] * 1.5, 3.0, out)
	_gate(-215.0, 40.0, 19.0, 45.0)
	for s in [-1.0, 1.0]:
		eye(Vector3(s * 130, 80, -90), 24.0, Vector3(s * 0.5, 0.4, -1).normalized())
	return finish()


## The Quiet Eye: one great sensor hung over a small moon, watching.
func quiet_eye() -> Node3D:
	uv_scale = 60.0
	var axis := Vector3(-0.35, -0.12, -1).normalized()
	eye(Vector3(0, 90, -20), 95.0, axis)
	shard(Vector3(0, 90, -5), Vector3(0, 90, 190), 80.0, 0.25, 6, HIDE, PI / 6.0)
	halo(Vector3(0, 90, -20), 135.0, 4.0, axis, 6, PI / 6.0)
	for k in 3:
		var a := PI / 2.0 + TAU * k / 3.0
		var out := Vector3(cos(a), sin(a), 0)
		shard(out * 190 + Vector3(0, 90, -60), out * 190 + Vector3(0, 90, 120), 18.0, 0.7)
		seam(out * 90 + Vector3(0, 90, 50), out * 176 + Vector3(0, 90, 50), 2.5)
	shard(Vector3(0, -210, 30), Vector3(0, 20, 30), 34.0, 0.75)
	_gate(-70.0, 26.0, 12.0, 28.0)
	shard(Vector3(0, 0, -30), Vector3(0, 20, 60), 28.0, 0.5, 4, DEEP)
	return finish()


# ---------------------------------------------------------------- hub

## Unison: the Choir's capital hub, about 4.6 km. The great hub's plan (still tube
## with the way in, a wheel spinning round it) with no wheel you could touch: two
## rings of identical shards that turn together, joined only by light.
func unison() -> Node3D:
	uv_scale = 260.0
	var rings := []
	for s: Array in [[-2300.0, 430.0], [-2050.0, 500.0], [-1500.0, 340.0], [-600.0, 340.0], [0.0, 520.0], [600.0, 340.0], [1100.0, 420.0]]:
		var pts := []
		for k in 6:
			var a := TAU * k / 6.0
			pts.append(Vector3(cos(a) * s[1], sin(a) * s[1], s[0]))
		rings.append(pts)
	for i in rings.size() - 1:
		var z: float = (rings[i][0].z + rings[i + 1][0].z) / 2.0
		for k in 6:
			var j := (k + 1) % 6
			quad(rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k], HIDE if (k + i) % 2 == 0 else DEEP, Vector3(0, 0, z))
			_beam(rings[i][k], rings[i + 1][k], 16.0, EDGE)
			_beam(rings[i][k], rings[i][j], 12.0, MID)
			seam(rings[i][k].lerp(rings[i][j], 0.5) * Vector3(1.01, 1.01, 1), rings[i + 1][k].lerp(rings[i + 1][j], 0.5) * Vector3(1.01, 1.01, 1), 6.0)
	door(Vector3(0, 0, -2302), 190, 85, EDGE, RED)
	shard(Vector3(0, 0, 900), Vector3(0, 0, 2300), 420.0, 0.2, 6, HIDE)
	for k in 6:
		var a := TAU * k / 6.0 + PI / 6.0
		var out := Vector3(cos(a), sin(a), 0)
		eye(out * 440 + Vector3(0, 0, -2040), 70.0, out, false)
		eye(out * 470 + Vector3(0, 0, 0), 80.0, out, false)
		shard(out * 700 + Vector3(0, 0, 700), out * 900 + Vector3(0, 0, 2500), 90.0, 0.35, 4, MID)
		seam(out * 330 + Vector3(0, 0, 1250), out * 735 + Vector3(0, 0, 1150), 14.0)
	eye(Vector3(0, 300, -2310), 90.0, Vector3.FORWARD)
	ring_part()
	for ring_at: Array in [[-700.0, 1250.0, 12, 0.0], [350.0, 1800.0, 18, PI / 18.0]]:
		var z: float = ring_at[0]
		var radius: float = ring_at[1]
		var n: int = ring_at[2]
		var turn: float = ring_at[3]
		for k in n:
			var a := TAU * k / n + turn
			var out := Vector3(cos(a), sin(a), 0)
			var side := Vector3(-out.y, out.x, 0)
			var half := radius * PI / n * 0.9
			var mid := out * radius + Vector3(0, 0, z)
			shard(mid - side * half, mid + side * half, 140.0, 0.5, 6, HIDE, PI / 6.0)
			eye(mid + Vector3(0, 0, -128), 34.0, Vector3.FORWARD, false)
			seam(mid + out * 142 - side * half * 0.4, mid + out * 142 + side * half * 0.4, 14.0)
			lamps.append([out * (radius + 190) + Vector3(0, 0, z), RED, 34.0])
		halo(Vector3(0, 0, z), radius, 10.0, Vector3.BACK, n * 2, turn)
		for k in 6:
			var a := TAU * k / 6.0 + turn
			var out := Vector3(cos(a), sin(a), 0)
			seam(out * 520 + Vector3(0, 0, z), out * (radius - 120) + Vector3(0, 0, z), 14.0)
	ring_part()
	voice(Vector3(0, 0, 2340), 150.0)
	return finish()


# ---------------------------------------------------------------- mining

## Litany of Stone, about 120 m: three blades hold a rock and sing it apart.
func miner() -> Node3D:
	uv_scale = 16.0
	shard(Vector3(0, 0, -6), Vector3(0, 0, 56), 12.0, 0.45)
	eye(Vector3(0, 9.6, 20), 4.0, Vector3.UP)
	halo(Vector3(0, 0, 2), 10.0, 0.9)
	rock(Vector3(0, 0, -44), Vector3(11, 10, 11), 31, Color("#6d6670"))
	for p: Vector3 in around_z(3, 22.0, 0.0):
		var out := Vector3(p.x, p.y, 0).normalized()
		shard(out * 12 + Vector3(0, 0, 14), out * 24 + Vector3(0, 0, -24), 5.0, 0.4, 4, MID)
		shard(out * 24 + Vector3(0, 0, -24), out * 12 + Vector3(0, 0, -62), 3.4, 0.3, 4, HIDE)
		seam(out * 8 + Vector3(0, 0, 6), out * 20 + Vector3(0, 0, -18), 0.9)
		seam(out * 20 + Vector3(0, 0, -30), out * 5 + Vector3(0, 0, -42), 0.6)
		eye(out * 27 + Vector3(0, 0, -24), 2.2, out)
		# The ore is carried in sealed cells behind.
		var c := Vector3(-out.x * 14, -out.y * 14, 32)
		shard(c + Vector3(0, 0, -10), c + Vector3(0, 0, 12), 7.0, 0.5, 6, DEEP)
		halo(c, 7.6, 0.4)
	voice(Vector3(0, 0, 60), 5.4)
	return finish()
