## Drift Clans: nomads who never settle. Everything is salvage: mismatched plates
## in rust, faded teal and ochre, bolted-on tanks and guns, bare trusses, patched
## sails and clan pennants. Warm lamps, orange drives.
extends "faction_kit.gd"

const MODELS := ["magpie", "mule", "mastiff", "packrat", "warhorse", "caravan", "homestead", "wanderer",
	"swap_meet", "breaker_yard", "hideout", "moon_camp", "moot", "miner"]
const HUB := "moot"

const RUST := Color("#a9582f")
const TEAL := Color("#4f8a7c")
const OCHRE := Color("#c29a3c")
const BONE := Color("#b9ad92")
const OLIVE := Color("#6d7444")
const STEEL := Color("#7b7f86")
const SOOT := Color("#3d3a3c")
const HAZARD := Color("#e8b62c")
const LAMP := Color("#ffcf7a")
const BURN := Color("#ff7a2a")
const GREEN := Color("#7dffa0")
const PATCH := [RUST, TEAL, OCHRE, BONE, OLIVE, STEEL]


# ---------------------------------------------------------------- parts

func any() -> Color:
	return PATCH[rng.randi_range(0, PATCH.size() - 1)]


## A hull welded from whatever was to hand: mostly "base", with odd plates.
func hull(stations: Array, base: Color, y := 0.0, x := 0.0, sides := 8, odd := 0.3) -> void:
	var rings := []
	for s: Array in stations:
		rings.append(ring(Vector3(x, y, s[0]), s[1], s[2], s[3], sides))
	loft(rings, func(_i: int, k: int) -> Color:
		var c := base if rng.randf() > odd else any()
		return c.darkened(0.35) if k >= sides / 2 + 1 and k < sides - 1 else c)


## Repair plates and junk bolted over a box-shaped region.
func scraps(centre: Vector3, half: Vector3, count: int, size: float) -> void:
	for i in count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var on_top := i % 3 == 0
		var at := centre
		var s := Vector3(size * rng.randf_range(0.5, 1.4), size * rng.randf_range(0.5, 1.2), size * rng.randf_range(0.7, 1.8))
		if on_top:
			at += Vector3(rng.randf_range(-0.6, 0.6) * half.x, half.y, rng.randf_range(-1, 1) * half.z)
			s.y = size * 0.22
		else:
			at += Vector3(side * half.x, rng.randf_range(-0.4, 0.6) * half.y, rng.randf_range(-1, 1) * half.z)
			s.x = size * 0.22
		box(at, s, any())


## A lattice girder between two points.
func truss(a: Vector3, b: Vector3, width: float, color := SOOT) -> void:
	var along := (b - a).normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() * width / 2.0
	var v := along.cross(u).normalized() * width / 2.0
	var corners := [u + v, -u + v, -u - v, u - v]
	for c: Vector3 in corners:
		_beam(a + c, b + c, width * 0.14, color)
	var steps := maxi(1, int(a.distance_to(b) / width))
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var q := a.lerp(b, float(i + 1) / steps)
		for k in 4:
			_beam(p + corners[k], q + corners[(k + 1) % 4], width * 0.08, color)
			_beam(q + corners[k], q + corners[(k + 1) % 4], width * 0.08, color)


## A tank strapped on, lying along Z.
func tank(at: Vector3, r: float, length: float, color: Color) -> void:
	var h := length / 2.0
	tube(at.x, at.y, [[at.z - h, r * 0.5], [at.z - h + r * 0.4, r], [at.z + h - r * 0.4, r], [at.z + h, r * 0.5]],
		func(_i: int, _k: int) -> Color: return color, 8)
	for t: float in [-0.55, 0.55]:
		tube(at.x, at.y, [[at.z + t * h - r * 0.12, r * 1.07], [at.z + t * h + r * 0.12, r * 1.07]], flat_colour(SOOT), 8)


## An old drive off somebody else's ship.
func burner(at: Vector3, r: float, shell := STEEL) -> void:
	drive(at, r, r * 2.3, shell, any(), BURN)


## A salvaged gun: whatever length they could find.
func gun(at: Vector3, length: float, r: float) -> void:
	box(at, Vector3(r * 3.2, r * 2.6, r * 4.0), any())
	_beam(at + Vector3(0, 0, -r), at + Vector3(0, 0, -length), r, SOOT)
	_beam(at + Vector3(0, 0, -length), at + Vector3(0, 0, -length - r * 1.6), r * 1.5, STEEL)


## A junk turret on a deck.
func rig(at: Vector3, s: float, barrels := 2) -> void:
	box(at + Vector3(0, s * 0.25, 0), Vector3(s * 2, s * 0.5, s * 2), SOOT)
	box(at + Vector3(0, s * 0.85, 0), Vector3(s * 1.5, s * 0.7, s * 1.4), any())
	for i in barrels:
		var x := (i - (barrels - 1) / 2.0) * s * 0.6
		_beam(at + Vector3(x, s * 0.9, -s * 0.6), at + Vector3(x, s * 0.9, -s * 2.8), s * 0.2, SOOT)


## A patched sail or solar cloth: a grid of odd panes in the plane of u and v.
func sail(corner: Vector3, u: Vector3, v: Vector3, cols: int, rows: int) -> void:
	var cloth := [Color("#8a4a3a"), Color("#32496e"), Color("#a58a55"), Color("#3f6b62"), Color("#32496e")]
	var n := u.cross(v).normalized()
	for i in cols:
		for j in rows:
			if rng.randf() < 0.09:
				continue
			var a := corner + u * (i + 0.04) / cols + v * (j + 0.04) / rows
			var du := u * 0.92 / cols
			var dv := v * 0.92 / rows
			var c: Color = cloth[rng.randi_range(0, cloth.size() - 1)]
			quad(a, a + du, a + du + dv, a + dv, c, a - n)
	var thick := u.length() / cols * 0.07
	for i in cols + 1:
		_beam(corner + u * float(i) / cols, corner + u * float(i) / cols + v, thick, SOOT)
	for j in 2:
		_beam(corner + v * j, corner + u + v * j, thick * 1.4, SOOT)


## A mast flying a clan pennant.
func pennant(at: Vector3, h: float, color: Color) -> void:
	_beam(at, at + Vector3(0, h, 0), h * 0.035, SOOT)
	var top := at + Vector3(0, h, 0)
	plate([top, top + Vector3(0, -h * 0.12, h * 0.75), top + Vector3(0, -h * 0.32, 0)], Vector3(h * 0.012, 0, 0), color, color)
	lamp(top, LAMP, h * 0.12)


## Yellow and black bars across a face looking "out".
func hazard(at: Vector3, u: Vector3, v: Vector3, out: Vector3, count: int) -> void:
	for i in count:
		var a := at + u * (float(i) / count - 0.5) * 2.0
		var w := u / count
		quad(a - v + out * 0.3, a + w * 1.0 - v + out * 0.3, a + w * 2.0 + v + out * 0.3, a + w + v + out * 0.3,
			HAZARD if i % 2 == 0 else SOOT, a - out)


## Uneven lit ports along both flanks.
func ports(x: float, y: float, z0: float, z1: float, count: int, w: float, h: float, share := 0.4) -> void:
	for s in [-1.0, 1.0]:
		windows(Vector3(s * x, y, z0), Vector3(s * x, y, z1), count, w, h, Vector3(s, 0, 0), LAMP, share)


func _nav(w: float, z: float, size: float) -> void:
	lamp(Vector3(-w, 0, z), Color("#ff4048"), size)
	lamp(Vector3(w, 0, z), Color("#40ff80"), size)


# ---------------------------------------------------------------- small

## Magpie fighter, about 25 m: one big gun on one side, two small on the other.
func magpie() -> Node3D:
	uv_scale = 4.0
	hull([[-10, 0.7, 0.5, 0.6], [-6, 1.6, 1.0, 1.2], [1, 2.1, 1.5, 1.5], [7, 1.8, 1.3, 1.3], [9, 1.3, 0.9, 0.9]], RUST, 0, 0, 6, 0.35)
	loft([ring(Vector3(0, 1.3, -5), 0.6, 0.3, 0.2, 6), ring(Vector3(0, 1.4, -3), 1.1, 1.3, 0.3, 6),
		ring(Vector3(0, 1.4, -0.5), 1.0, 1.1, 0.3, 6)], flat_colour(Color("#4a9a8a")), "glass")
	_beam(Vector3(-1.0, 2.2, -3), Vector3(1.0, 2.2, -3), 0.2, SOOT)
	for s in [-1.0, 1.0]:
		plate([Vector3(1.6 * s, 0, -1), Vector3(6.5 * s, -0.8, 3), Vector3(6.5 * s, -0.8, 7), Vector3(1.6 * s, 0, 6)],
			Vector3(0, 0.5, 0), TEAL if s < 0 else OCHRE, SOOT)
		burner(Vector3(1.5 * s, -0.1, 11.5), 1.15, STEEL if s < 0 else BONE)
		_beam(Vector3(6.5 * s, -0.8, 2.5), Vector3(6.5 * s, -0.8, 8), 0.7, SOOT)
	gun(Vector3(-6.5, -0.8, 2.5), 11.0, 0.55)
	gun(Vector3(6.5, -0.3, 2.5), 6.0, 0.28)
	gun(Vector3(6.5, -1.3, 2.5), 6.0, 0.28)
	tank(Vector3(0, -1.9, 2.0), 0.9, 8.0, BONE)
	plate([Vector3(0, 1.3, 4), Vector3(0, 4.8, 7.5), Vector3(0, 4.8, 9), Vector3(0, 1.3, 8)], Vector3(0.3, 0, 0), OLIVE, HAZARD)
	scraps(Vector3(0, 0, 2), Vector3(2.0, 1.4, 4), 9, 1.3)
	_nav(6.6, 7.8, 0.6)
	return finish()


## Mule scout, about 35 m: a cab, an engine far too big for it, and luggage.
func mule() -> Node3D:
	uv_scale = 5.0
	hull([[-17, 0.9, 0.7, 0.7], [-13, 2.6, 2.2, 1.8], [-7, 2.6, 2.2, 1.8], [-5, 1.4, 1.2, 1.2]], OCHRE, 0, 0, 8, 0.25)
	bubble_glass(Vector3(0, 1.7, -11.5), 1.7, 1.5, 6.5)
	truss(Vector3(0, 0, -5), Vector3(0, 0, 8), 2.4)
	hull([[8, 2.2, 2.2, 2.2], [10, 4.0, 4.0, 4.0], [15, 4.0, 4.0, 4.0], [17, 3.0, 3.0, 3.0]], STEEL, 0, 0, 8, 0.2)
	burner(Vector3(0, 0, 21), 2.8)
	for s in [-1.0, 1.0]:
		tank(Vector3(s * 2.6, -0.4, 1.0), 1.4, 10.0, TEAL if s < 0 else RUST)
	for i in 4:
		box(Vector3(rng.randf_range(-0.8, 0.8), 2.1, -3.5 + i * 3.0), Vector3(2.6, 1.8, 2.6), any())
	_beam(Vector3(0, 3.3, -4.5), Vector3(0, 3.3, 7.0), 0.15, HAZARD)
	for s in [-1.0, 1.0]:
		sail(Vector3(s * 4.4, 0, 10), Vector3(s * 8, 0, 1.5), Vector3(0, 0, 5), 3, 2)
	_beam(Vector3(1.2, 2.0, -12), Vector3(4.2, 7.0, -10), 0.14, SOOT)
	pennant(Vector3(0, 3.8, 12), 5.0, RUST)
	_nav(12.4, 14, 0.7)
	return finish()


func bubble_glass(at: Vector3, rx: float, ry: float, length: float) -> void:
	var rings := []
	for s: Array in [[-0.5, 0.35], [-0.25, 0.95], [0.25, 1.0], [0.5, 0.5]]:
		rings.append(ring(at + Vector3(0, 0, s[0] * length), rx * s[1], ry * s[1], ry * 0.3, 6))
	loft(rings, flat_colour(Color("#3f8a7a")), "glass")
	for i in 3:
		for k in [1]:
			_beam(rings[i][k], rings[i + 1][k], rx * 0.09, SOOT)
			_beam(rings[i][k + 1], rings[i + 1][k + 1], rx * 0.09, SOOT)


# ---------------------------------------------------------------- medium

## Mastiff gunship, about 95 m: a tug hull with every gun the clan owns.
func mastiff() -> Node3D:
	uv_scale = 13.0
	hull([[-38, 9, 5, 7], [-30, 13, 8, 9], [-6, 13, 8, 9], [2, 9, 6, 7], [24, 12, 9, 9], [38, 10, 7, 7]], OLIVE, 0, 0, 8, 0.35)
	# Ram plough made of old armour.
	for i in 3:
		box(Vector3(0, -3 + i * 4.0, -40 - i), Vector3(20 - i * 3, 3.4, 3), [RUST, STEEL, OCHRE][i])
	hazard(Vector3(0, 1, -43.6), Vector3(8, 0, 0), Vector3(0, 1.4, 0), Vector3.FORWARD, 10)
	bubble_glass(Vector3(0, 8.6, -22), 5, 4, 12)
	rig(Vector3(0, 7.8, -6), 5.0, 3)
	rig(Vector3(0, 8.6, 24), 3.6, 2)
	for s in [-1.0, 1.0]:
		truss(Vector3(s * 9, -2, 8), Vector3(s * 20, -2, 8), 4.0)
		hull([[-8, 2.5, 2.5, 2.5], [-2, 4.5, 4, 4], [22, 4.5, 4, 4], [28, 3, 3, 3]], RUST if s < 0 else TEAL, -2, s * 21)
		gun(Vector3(s * 21, 3.2, -2), 24.0, 1.1)
		gun(Vector3(s * 14, -5, -30), 16.0, 0.8)
		burner(Vector3(s * 21, -2, 36), 3.6)
		tank(Vector3(s * 13.5, 4, 20), 3.0, 22, BONE)
	burner(Vector3(0, 0, 48), 5.6, BONE)
	scraps(Vector3(0, 0, -16), Vector3(13, 8.5, 14), 22, 4.5)
	ports(13.2, 1.0, -28, -8, 10, 0.9, 0.9)
	pennant(Vector3(-5, 9, 30), 12, RUST)
	pennant(Vector3(5, 9, 30), 9, TEAL)
	_nav(26, 8, 2.0)
	return finish()


## Packrat salvage ship, about 170 m: claws in front, the haul netted behind.
func packrat() -> Node3D:
	uv_scale = 18.0
	hull([[-52, 7, 6, 6], [-44, 13, 10, 10], [-30, 13, 10, 10], [-22, 8, 7, 7]], TEAL)
	bubble_glass(Vector3(0, 9.5, -43), 6.5, 5, 14)
	for s in [-1.0, 1.0]:
		var elbow := Vector3(s * 30, -4, -60)
		_beam(Vector3(s * 11, -4, -40), elbow, 4.0, HAZARD)
		_beam(elbow, Vector3(s * 17, -6, -88), 3.0, HAZARD)
		box(elbow, Vector3(6, 6, 6), SOOT)
		for t in [-1.0, 1.0]:
			_beam(Vector3(s * 17, -6, -88), Vector3(s * 11, -6 + t * 7, -97), 1.6, STEEL)
		lamp(Vector3(s * 17, -3, -88), LAMP, 5)
	truss(Vector3(0, 8, -22), Vector3(0, 8, 56), 6.0)
	truss(Vector3(0, -12, -22), Vector3(0, -12, 56), 6.0)
	for i in 34:
		var at := Vector3(rng.randf_range(-13, 13), rng.randf_range(-9, 5), rng.randf_range(-18, 50))
		var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 1.2)
		if i % 4 == 0:
			tank(at, rng.randf_range(3, 5), rng.randf_range(10, 20), any())
		else:
			box(at, Vector3(rng.randf_range(4, 13), rng.randf_range(3, 10), rng.randf_range(5, 16)), any(), turn)
	for i in 6:
		var z := -16.0 + i * 13.0
		for s in [-1.0, 1.0]:
			_beam(Vector3(s * 3, 11, z), Vector3(s * 19, -2, z), 0.8, SOOT)
			_beam(Vector3(s * 19, -2, z), Vector3(s * 3, -15, z), 0.8, SOOT)
	for s in [-1.0, 1.0]:
		_beam(Vector3(s * 19, -2, -16), Vector3(s * 19, -2, 49), 0.8, SOOT)
	hull([[54, 8, 8, 8], [62, 17, 12, 14], [78, 17, 12, 14], [84, 11, 9, 9]], OCHRE)
	for s in [-1.0, 1.0]:
		burner(Vector3(s * 9, -1, 93), 5.4)
		sail(Vector3(s * 17, 2, 58), Vector3(s * 30, 6, 4), Vector3(0, 0, 22), 4, 3)
	ports(17.2, 2.0, 63, 77, 8, 1.0, 1.0, 0.7)
	pennant(Vector3(0, 12, 70), 18, RUST)
	_nav(48, 70, 2.6)
	return finish()


# ---------------------------------------------------------------- large

## Warhorse, about 450 m: two dead warships welded side by side.
func warhorse() -> Node3D:
	uv_scale = 60.0
	hull([[-230, 6, 6, 8], [-180, 22, 16, 18], [-60, 26, 20, 22], [90, 28, 22, 24], [150, 20, 16, 16]], RUST, 0, -30, 8, 0.25)
	hull([[-160, 12, 10, 12], [-130, 30, 18, 20], [20, 30, 18, 20], [60, 24, 15, 16], [190, 30, 22, 22], [215, 18, 14, 14]], TEAL, -6, 30, 6, 0.25)
	for z: float in [-120.0, -30.0, 60.0, 130.0]:
		box(Vector3(0, 4, z), Vector3(40, 12, 18), SOOT)
		box(Vector3(0, 11, z), Vector3(44, 4, 6), HAZARD)
	for z: float in [-140.0, -80.0, -10.0]:
		rig(Vector3(-30, 18, z), 13.0, 3)
	for z: float in [-100.0, -40.0]:
		rig(Vector3(30, 11, z), 11.0, 2)
	gun(Vector3(30, -8, -160), 110.0, 5.0)
	# The bridge off a third ship, perched high.
	truss(Vector3(0, 8, 80), Vector3(0, 52, 90), 14.0)
	hull([[70, 10, 8, 6], [80, 24, 14, 8], [120, 22, 13, 8], [130, 12, 8, 6]], OCHRE, 60)
	windows(Vector3(-16, 66, 76), Vector3(16, 66, 76), 9, 2.2, 3, Vector3.FORWARD, LAMP, 0.9)
	for i in 5:
		tank(Vector3(58 if i % 2 == 0 else -62, rng.randf_range(-16, 4), -90 + i * 45.0), 11, 40, any())
	scraps(Vector3(-30, 0, -40), Vector3(27, 21, 110), 46, 13)
	scraps(Vector3(30, -6, -20), Vector3(30, 19, 100), 40, 12)
	burner(Vector3(-30, 0, 180), 17.0)
	burner(Vector3(20, -6, 245), 13.0, BONE)
	burner(Vector3(50, -6, 240), 9.0, RUST)
	ports(58.5, -2.0, -120, 10, 40, 1.8, 2.0)
	for p: Array in [[-24.0, 74.0, 100.0, RUST], [0.0, 74.0, 118.0, HAZARD], [20.0, 74.0, 104.0, TEAL]]:
		pennant(Vector3(p[0], p[1], p[2]), 30, p[3])
	_nav(75, -20, 7.0)
	return finish()


## Caravan hauler, about 600 m: a tug dragging everything a family owns.
func caravan() -> Node3D:
	uv_scale = 70.0
	hull([[-300, 12, 12, 14], [-275, 36, 28, 30], [-225, 36, 28, 30], [-205, 18, 16, 16]], RUST)
	bubble_glass(Vector3(0, 30, -262), 18, 14, 40)
	truss(Vector3(0, 0, -205), Vector3(0, 0, 245), 18.0)
	var z := -180.0
	for i in 7:
		for s in [-1.0, 1.0]:
			var at := Vector3(s * 34, rng.randf_range(-10, 10), z + rng.randf_range(-6, 6))
			match rng.randi_range(0, 2):
				0:
					box(at, Vector3(42, rng.randf_range(30, 52), 50), any())
					box(at + Vector3(s * 22, 0, 0), Vector3(2, 8, 50), HAZARD)
				1:
					tank(at, rng.randf_range(20, 26), 56, any())
				2:
					hull([[at.z - 30, 8, 8, 8], [at.z - 14, 24, 20, 20], [at.z + 20, 24, 20, 20], [at.z + 30, 14, 12, 12]], any(), at.y, at.x)
					windows(Vector3(at.x + s * 23, at.y + 4, at.z - 12), Vector3(at.x + s * 23, at.y + 4, at.z + 18), 6, 3, 3, Vector3(s, 0, 0), LAMP, 0.8)
		z += 62.0
	hull([[248, 20, 20, 20], [262, 44, 30, 32], [300, 44, 30, 32], [315, 26, 20, 20]], STEEL)
	for s in [-1.0, 1.0]:
		burner(Vector3(s * 24, 0, 340), 17.0)
		sail(Vector3(s * 10, 30, -120), Vector3(s * 130, 70, 0), Vector3(0, 0, 150), 5, 5)
		sail(Vector3(s * 10, 30, 90), Vector3(s * 100, 55, 0), Vector3(0, 0, 110), 4, 4)
	pennant(Vector3(0, 30, 285), 50, HAZARD)
	_nav(142, 20, 9.0)
	return finish()


# ---------------------------------------------------------------- capital

## Homestead carrier, about 1.6 km: the bones of an old giant, its ribs open and
## the clan's fighters clamped inside.
func homestead() -> Node3D:
	uv_scale = 220.0
	hull([[-800, 40, 40, 50], [-720, 130, 80, 100], [-480, 150, 95, 110], [-420, 110, 75, 90]], OCHRE, 0, 0, 8, 0.3)
	# Spine and open ribs.
	hull([[-430, 60, 40, -40], [430, 60, 40, -40]], STEEL, 85, 0, 8, 0.3)
	hull([[-430, 90, -30, 80], [430, 90, -30, 80]], SOOT, -20, 0, 8, 0.25)
	for i in 8:
		var z := -360.0 + i * 108.0
		var col := any()
		for s in [-1.0, 1.0]:
			_beam(Vector3(s * 40, 105, z), Vector3(s * 170, 60, z), 30, col)
			_beam(Vector3(s * 170, 60, z), Vector3(s * 175, -40, z), 30, col)
			_beam(Vector3(s * 175, -40, z), Vector3(s * 70, -80, z), 30, col)
			lamp(Vector3(s * 180, 10, z), LAMP, 22)
			if i < 7:
				for y: float in [20.0, -25.0]:
					if rng.randf() < 0.8:
						var at := Vector3(s * 105, y, z + 54)
						box(at, Vector3(22, 14, 68), any())
						box(at + Vector3(0, 0, 12), Vector3(70, 4, 22), any())
						_beam(at, Vector3(s * 40, y, z + 54), 6, SOOT)
	hull([[420, 100, 70, 80], [470, 180, 100, 110], [720, 170, 95, 100], [780, 110, 70, 70]], RUST, 0, 0, 8, 0.3)
	bubble_glass(Vector3(0, 108, -640), 70, 60, 200)
	for z: float in [-700.0, -560.0]:
		rig(Vector3(-70, 85, z), 34, 3)
		rig(Vector3(70, 85, z), 34, 3)
	for z: float in [-250.0, 0.0, 250.0]:
		rig(Vector3(0, 122, z), 32, 2)
	truss(Vector3(60, 100, 600), Vector3(90, 260, 620), 50.0)
	hull([[560, 30, 30, 20], [590, 75, 45, 30], [670, 70, 40, 30], [690, 40, 30, 20]], TEAL, 290, 90)
	windows(Vector3(40, 305, 578), Vector3(140, 305, 578), 10, 6, 9, Vector3.FORWARD, LAMP, 0.9)
	scraps(Vector3(0, 0, -590), Vector3(148, 95, 130), 46, 44)
	scraps(Vector3(0, 0, 590), Vector3(174, 98, 130), 46, 44)
	ports(152, 10, -700, -500, 24, 8, 8, 0.6)
	ports(178, 0, 490, 700, 24, 8, 8, 0.6)
	ports(178, -45, 490, 700, 24, 8, 8, 0.4)
	for s in [-1.0, 1.0]:
		sail(Vector3(s * 150, 60, 450), Vector3(s * 260, 170, 40), Vector3(0, 0, 280), 6, 6)
	burner(Vector3(-90, 30, 890), 56.0)
	burner(Vector3(90, 30, 890), 56.0, BONE)
	burner(Vector3(0, -55, 870), 44.0, RUST)
	pennant(Vector3(-40, 100, 660), 140, RUST)
	pennant(Vector3(-100, 90, 720), 100, HAZARD)
	_nav(420, 600, 26.0)
	return finish()


## Wanderer, about 1.9 km: the family ark. Every generation adds another home.
func wanderer() -> Node3D:
	uv_scale = 220.0
	hull([[-900, 40, 40, 40], [-850, 100, 80, 90], [-720, 100, 80, 90], [-680, 55, 50, 50]], TEAL)
	bubble_glass(Vector3(0, 85, -800), 56, 50, 140)
	truss(Vector3(0, 0, -690), Vector3(0, 0, 720), 70.0, STEEL)
	for i in 9:
		var z := -580.0 + i * 148.0
		for k in 3:
			var a := PI / 2.0 + TAU * k / 3.0 + i * 0.55
			var out := Vector3(cos(a), sin(a), 0)
			var at := out * rng.randf_range(160, 215) + Vector3(0, 0, z)
			_beam(Vector3(0, 0, z), at, 22, SOOT)
			match rng.randi_range(0, 2):
				0:
					hull([[z - 75, 20, 20, 20], [z - 45, 60, 58, 58], [z + 45, 60, 58, 58], [z + 75, 24, 24, 24]], any(), at.y, at.x)
				1:
					tank(at, 55, 150, any())
				2:
					box(at, Vector3(105, 95, 130), any())
			for j in 10:
				pane(at + out * 66 + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-55, 55)),
					Vector3(-out.y, out.x, 0) * 5.0, Vector3(0, 0, 7), out, LAMP)
	hull([[720, 70, 60, 60], [760, 150, 120, 120], [880, 150, 120, 120], [930, 90, 70, 70]], RUST)
	for s in [-1.0, 1.0]:
		sail(Vector3(s * 260, -20, -350), Vector3(s * 330, 40, 0), Vector3(0, 0, 420), 7, 8)
		truss(Vector3(0, 0, -140), Vector3(s * 270, -20, -140), 24)
		burner(Vector3(s * 72, -20, 1010), 52.0)
	burner(Vector3(0, 72, 990), 40.0, BONE)
	pennant(Vector3(0, 120, 850), 150, HAZARD)
	_nav(590, -140, 30.0)
	return finish()


# ---------------------------------------------------------------- stations

## Swap Meet: the ordinary clan station. Old hulls nosed into a junk core.
func swap_meet() -> Node3D:
	uv_scale = 120.0
	hull([[-110, 90, 90, 90], [-60, 170, 150, 150], [90, 170, 150, 150], [150, 100, 90, 90]], STEEL, 0, 0, 8, 0.5)
	scraps(Vector3(0, 0, 20), Vector3(165, 145, 90), 44, 38)
	hull([[-300, 92, 58, 58], [-270, 108, 70, 70], [-110, 100, 66, 66]], OCHRE)
	door(Vector3(0, 0, -300), 60, 28, HAZARD, BURN)
	hazard(Vector3(0, 52, -301), Vector3(70, 0, 0), Vector3(0, 9, 0), Vector3.FORWARD, 14)
	# Four hulls, each a different wreck, docked for good.
	var arms := [[Vector3(1, 0.1, 0.2), RUST, 420.0], [Vector3(-1, -0.15, 0), TEAL, 500.0],
		[Vector3(0.15, 1, 0.1), BONE, 330.0], [Vector3(-0.1, -1, 0.15), OLIVE, 380.0]]
	for a: Array in arms:
		var out: Vector3 = (a[0] as Vector3).normalized()
		var far: float = a[2]
		var side := out.cross(Vector3.BACK).normalized()
		var turn := Basis(side, out, side.cross(out).normalized())
		truss(out * 130, out * 220, 50)
		box(out * (far * 0.68), Vector3(105, far * 0.55, 95), a[1], turn)
		box(out * (far * 0.99), Vector3(72, 90, 72), any(), turn)
		for t in [-1.0, 1.0]:
			tank(out * (far * 0.7) + side * t * 76, 26, 110, any())
		for j in 40:
			var p := out * rng.randf_range(230, far * 0.92) + side * rng.randf_range(-40, 40)
			pane(p + Vector3(0, 0, -49.5), side * 4.0, out * 5.0, Vector3.FORWARD, LAMP)
		lamp(out * (far + 60), LAMP, 26)
	sail(Vector3(150, 90, 110), Vector3(200, 190, 0), Vector3(0, 0, 160), 5, 5)
	sail(Vector3(-150, -90, 110), Vector3(-200, -190, 0), Vector3(0, 0, 160), 5, 5)
	pennant(Vector3(60, 150, -20), 130, RUST)
	pennant(Vector3(-60, 150, 40), 90, HAZARD)
	return finish()


## Breaker's yard: where dead ships become live ones.
func breaker_yard() -> Node3D:
	uv_scale = 110.0
	# Gantry frames.
	for z: float in [-260.0, 0.0, 260.0]:
		for s in [-1.0, 1.0]:
			truss(Vector3(s * 230, -170, z), Vector3(s * 230, 170, z), 30, HAZARD)
			lamp(Vector3(s * 230, 190, z), LAMP, 30)
		truss(Vector3(-230, 170, z), Vector3(230, 170, z), 30, HAZARD)
		truss(Vector3(-230, -170, z), Vector3(230, -170, z), 30, HAZARD)
	for s in [-1.0, 1.0]:
		truss(Vector3(s * 230, 170, -260), Vector3(s * 230, 170, 260), 24, SOOT)
		truss(Vector3(s * 230, -170, -260), Vector3(s * 230, -170, 260), 24, SOOT)
	# Half a ship on the slip: plated forward, bare ribs aft.
	hull([[-230, 15, 15, 15], [-180, 75, 55, 60], [0, 85, 60, 66]], TEAL, 0, 0, 8, 0.2)
	for i in 7:
		var z := 20.0 + i * 34.0
		for k in 10:
			var a := TAU * k / 10.0
			var b := TAU * (k + 1) / 10.0
			_beam(Vector3(cos(a) * 82, sin(a) * 60, z), Vector3(cos(b) * 82, sin(b) * 60, z), 7, RUST)
		lamp(Vector3(rng.randf_range(-40, 40), rng.randf_range(-30, 30), z), Color("#cfe8ff"), 16)
	_beam(Vector3(0, -55, 0), Vector3(0, -55, 240), 18, SOOT)
	for i in 8:
		var at := Vector3(rng.randf_range(-190, 190), rng.randf_range(-120, 120), rng.randf_range(-200, 220))
		if at.length() > 130:
			box(at, Vector3(40, 8, 56), any(), Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf())))
			_beam(at, Vector3(signf(at.x) * 230, at.y, at.z), 3, SOOT)
	# The yard house, with the way in.
	hull([[-450, 62, 40, 40], [-420, 80, 55, 55], [-330, 76, 52, 52]], OCHRE, -250, 0)
	door(Vector3(0, -250, -450), 40, 20, HAZARD, BURN)
	truss(Vector3(0, -240, -340), Vector3(0, -170, -260), 40)
	ports(78, -250, -415, -335, 8, 6, 6, 0.8)
	tank(Vector3(150, -225, -150), 42, 180, RUST)
	tank(Vector3(-150, -225, -150), 42, 180, BONE)
	pennant(Vector3(0, 185, -260), 110, RUST)
	return finish()


# ---------------------------------------------------------------- outposts

## A hidden den: a hollow asteroid with a slot in it and not many lamps.
func hideout() -> Node3D:
	uv_scale = 70.0
	rock(Vector3(0, 0, 60), Vector3(200, 140, 200), 31, Color("#5f534c"))
	hull([[-235, 58, 34, 34], [-215, 66, 40, 40], [-110, 74, 46, 46]], SOOT, 0, 0, 8, 0.4)
	door(Vector3(0, 0, -235), 36, 17, RUST, BURN)
	scraps(Vector3(0, 0, -160), Vector3(68, 42, 45), 18, 22)
	for s in [-1.0, 1.0]:
		truss(Vector3(s * 100, 60, 0), Vector3(s * 250, 130, -40), 20)
		box(Vector3(s * 250, 130, -40), Vector3(46, 26, 46), any())
		gun(Vector3(s * 250, 150, -40), 70, 6)
		tank(Vector3(s * 150, -80, -60), 30, 110, any())
	_beam(Vector3(30, 120, 60), Vector3(60, 280, 70), 7, SOOT)
	_beam(Vector3(30, 240, 68), Vector3(90, 240, 68), 4, SOOT)
	lamp(Vector3(60, 282, 70), Color("#ff4a3c"), 18)
	sail(Vector3(40, 120, 80), Vector3(150, 40, 0), Vector3(0, 0, 110), 4, 3)
	return finish()


## A camp over a small moon: a few tanks, a greenhouse and washing on the line.
func moon_camp() -> Node3D:
	uv_scale = 50.0
	hull([[-90, 30, 24, 24], [-60, 50, 40, 40], [50, 50, 40, 40], [80, 26, 22, 22]], OCHRE)
	scraps(Vector3(0, 0, -5), Vector3(48, 38, 55), 22, 16)
	hull([[-145, 24, 15, 15], [-128, 32, 21, 21], [-90, 30, 20, 20]], RUST)
	door(Vector3(0, 0, -145), 19, 9, HAZARD, BURN)
	for s in [-1.0, 1.0]:
		tank(Vector3(s * 82, -8, 0), 30, 120, TEAL if s < 0 else BONE)
		truss(Vector3(s * 40, -8, 0), Vector3(s * 70, -8, 0), 16)
		ports(50.5, 6, -55, 45, 10, 4, 5, 0.6)
		sail(Vector3(s * 115, -10, -40), Vector3(s * 110, 20, 0), Vector3(0, 0, 90), 3, 3)
	# Greenhouse dome.
	var rings := []
	for p: Array in [[0.0, 36.0], [18.0, 32.0], [32.0, 20.0], [40.0, 6.0]]:
		var r := []
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			r.append(Vector3(cos(a) * p[1], 40 + p[0], 10 + sin(a) * p[1]))
		rings.append(r)
	loft(rings, func(_i: int, k: int) -> Color: return Color("#5fae6a") if k % 2 == 0 else Color("#8fd68a"), "glow")
	for i in 3:
		for k in 8:
			_beam(rings[i][k], rings[i + 1][k], 2.0, SOOT)
			_beam(rings[i][k], rings[i][(k + 1) % 8], 2.0, SOOT)
	_beam(Vector3(-24, 40, 55), Vector3(-24, 110, 55), 4, SOOT)
	_beam(Vector3(24, 40, 55), Vector3(24, 110, 55), 4, SOOT)
	_beam(Vector3(-24, 105, 55), Vector3(24, 105, 55), 1.0, SOOT)
	for i in 5:
		box(Vector3(-18 + i * 9.0, 98, 55), Vector3(6, 13, 0.6), [RUST, BONE, TEAL, HAZARD, BONE][i])
	pennant(Vector3(30, 40, -40), 60, RUST)
	_beam(Vector3(0, -40, 0), Vector3(0, -110, 0), 5, SOOT)
	lamp(Vector3(0, -112, 0), GREEN, 14)
	return finish()


# ---------------------------------------------------------------- hub

## The Moot: where the clans meet, about 4.4 km. The great hub's plan (still tube
## with the way in, a wheel spinning round it) built out of every wreck they ever
## towed home: the wheel is a ring of old hulls chained nose to tail.
func moot() -> Node3D:
	uv_scale = 260.0
	var parts := [[-2300.0, -1850.0, 440.0, OCHRE], [-1850.0, -1250.0, 360.0, RUST], [-1250.0, -700.0, 440.0, TEAL],
		[-700.0, 250.0, 330.0, STEEL], [250.0, 850.0, 500.0, OLIVE], [850.0, 1500.0, 380.0, BONE]]
	for p: Array in parts:
		var z0: float = p[0]
		var z1: float = p[1]
		var r: float = p[2]
		if z0 == -2300.0:
			# Open at the front so nothing covers the way in.
			hull([[z0, r * 0.94, r * 0.94, r * 0.94], [z0 + 60, r, r, r], [z1 - 50, r, r, r], [z1, r * 0.8, r * 0.8, r * 0.8]], p[3], 0, 0, 12, 0.3)
		else:
			hull([[z0, r * 0.7, r * 0.7, r * 0.7], [z0 + 60, r, r, r], [z1 - 60, r, r, r], [z1, r * 0.7, r * 0.7, r * 0.7]], p[3], 0, 0, 10, 0.35)
		for i in 90:
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), sin(a), 0)
			pane(out * (r + 3) + Vector3(0, 0, rng.randf_range(z0 + 80, z1 - 80)), Vector3(-out.y, out.x, 0) * 9.0, Vector3(0, 0, 13), out, LAMP)
		for i in 16:
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), sin(a), 0)
			var basis := Basis(Vector3(-out.y, out.x, 0), out, Vector3(0, 0, 1))
			box(out * (r + 12) + Vector3(0, 0, rng.randf_range(z0 + 100, z1 - 100)),
				Vector3(rng.randf_range(60, 180), rng.randf_range(16, 70), rng.randf_range(80, 220)), any(), basis)
	door(Vector3(0, 0, -2302), 190, 85, HAZARD, BURN)
	hazard(Vector3(0, 165, -2303), Vector3(210, 0, 0), Vector3(0, 30, 0), Vector3.FORWARD, 16)
	hazard(Vector3(0, -165, -2303), Vector3(210, 0, 0), Vector3(0, 30, 0), Vector3.FORWARD, 16)
	# The great wheel: thirteen wrecks chained end to end.
	ring_part()
	var n := 13
	var radius := 1600.0
	for i in n:
		var a := TAU * i / n
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var basis := Basis(out, Vector3(0, 0, 1), side)
		var mid := out * radius + Vector3(0, 0, -150 + rng.randf_range(-70, 70))
		var half := radius * PI / n * 0.86
		var r := rng.randf_range(110, 170)
		var col := any()
		var rings := []
		for s: Array in [[-1.0, 0.4], [-0.72, 1.0], [0.6, 1.0], [1.0, 0.5]]:
			var rr := []
			for k in 8:
				var b := TAU * (k + 0.5) / 8.0
				rr.append(mid + basis * Vector3(cos(b) * r * s[1], sin(b) * r * 1.15 * s[1], s[0] * half))
			rings.append(rr)
		loft(rings, func(_i: int, _k: int) -> Color: return col if rng.randf() > 0.3 else any())
		for j in 46:
			var face := 1.0 if j % 2 == 0 else -1.0
			pane(mid + side * rng.randf_range(-half, half) * 0.6 + out * rng.randf_range(-r * 0.3, r * 0.3)
				+ Vector3(0, 0, face * (r * 1.1)), side * 9.0, out * 11.0, Vector3(0, 0, face), LAMP)
		for j in 3:
			box(mid + out * (r + 25) + side * rng.randf_range(-half, half) * 0.6, Vector3(rng.randf_range(40, 110), rng.randf_range(40, 130), rng.randf_range(60, 130)), any(), Basis(Vector3(side), out, Vector3(0, 0, 1)))
		# Chain to the next wreck.
		var b2 := TAU * (i + 0.5) / n
		truss(Vector3(cos(b2), sin(b2), 0) * radius + side * -110 + Vector3(0, 0, -150),
			Vector3(cos(b2), sin(b2), 0) * radius + Vector3(-sin(b2), cos(b2), 0) * 120 + Vector3(0, 0, -150), 60, SOOT)
		lamp(out * (radius + r + 110) + Vector3(0, 0, -150), [LAMP, GREEN, BURN][i % 3], 45)
	for i in 5:
		var a := PI / 2.0 + TAU * i / 5.0
		truss(Vector3(cos(a), sin(a), 0) * 320 + Vector3(0, 0, -150), Vector3(cos(a), sin(a), 0) * (radius - 90) + Vector3(0, 0, -150), 90, STEEL)
	ring_part()
	# Patchwork sails at the back.
	for i in 4:
		var a := PI / 4.0 + PI / 2.0 * i
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var reach := 1500.0 if i % 2 == 0 else 1250.0
		truss(out * 400 + Vector3(0, 0, 1150), out * (600 + reach) + Vector3(0, 0, 1150), 60)
		sail(out * 620 + side * -330 + Vector3(0, 0, 1190), side * 660, out * reach, 5, 8)
		pennant(out * 500 + Vector3(0, 0, 500), 330, [RUST, HAZARD, TEAL, BONE][i])
	for s in [-1.0, 1.0]:
		burner(Vector3(s * 170, 0, 1720), 120.0)
	return finish()


# ---------------------------------------------------------------- mining

## Gopher rock-breaker, about 110 m: one huge old drill, a crane and a netted haul.
func miner() -> Node3D:
	uv_scale = 13.0
	hull([[-22, 10, 8, 9], [-12, 12, 10, 10], [6, 11, 9, 10], [12, 7, 6, 6]], OCHRE, 0, 0, 8, 0.35)
	bubble_glass(Vector3(0, 11, -8), 5, 4, 12)
	# The drill off some planetside quarry.
	tube(0, -1, [[-60, 0.3], [-50, 4.5], [-49, 3.6], [-42, 7.5], [-41, 6.2], [-33, 10.0], [-32, 8.4], [-26, 11.5], [-22, 8.0]],
		func(i: int, k: int) -> Color: return HAZARD if i % 2 == 0 and k % 3 == 0 else STEEL if i % 2 == 0 else SOOT, 10)
	truss(Vector3(0, 0, 10), Vector3(0, 0, 46), 5.0)
	# Crane reaching over the top with a claw.
	var root := Vector3(-8, 10, 2)
	var knee := Vector3(-22, 26, -16)
	var wrist := Vector3(-14, 16, -44)
	_beam(root, knee, 3.0, HAZARD)
	_beam(knee, wrist, 2.4, HAZARD)
	for d: Vector3 in [Vector3(5, -6, -5), Vector3(-6, -6, -4), Vector3(0, -8, 4)]:
		_beam(wrist, wrist + d, 1.3, SOOT)
	# The haul, lashed to the spine.
	for i in 4:
		var at := Vector3(11 if i % 2 == 0 else -11, -1 + (i % 3) * 2, 18 + i * 8)
		rock(at, Vector3(8, 7, 7), 20 + i)
		_beam(Vector3(0, 0, at.z), at, 0.8, SOOT)
		_beam(at + Vector3(0, 8, -3), Vector3(0, 3, at.z + 4), 0.4, BONE)
	hull([[46, 9, 8, 8], [50, 12, 10, 10], [58, 12, 10, 10], [62, 8, 7, 7]], RUST, 0, 0, 8, 0.4)
	for s in [-1.0, 1.0]:
		burner(Vector3(s * 7, 0, 68), 4.2, STEEL if s < 0 else BONE)
		tank(Vector3(s * 13, 2, -6), 3.4, 22, TEAL if s < 0 else RUST)
	hazard(Vector3(0, 9.6, 54), Vector3(7, 0, 0), Vector3(0, 0, 2), Vector3.UP, 10)
	rig(Vector3(0, 10.5, 53), 3.4, 1)
	scraps(Vector3(0, 0, -8), Vector3(11, 9, 12), 20, 4.0)
	ports(12.2, 2.0, -16, 0, 8, 0.9, 0.9)
	pennant(Vector3(5, 10, 50), 11, RUST)
	_nav(18, 30, 1.8)
	return finish()
