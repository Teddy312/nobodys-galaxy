## The great hub station, from Jessie's station sketch: a long still tube with the
## entrance in its end, a spoked wheel spinning round its root, and a works block
## behind with four solar arms. One unit is a metre. Entrance towards -Z.
extends "res://scripts/models/ship_kit.gd"

const Hangar := preload("res://scripts/models/hub_hangar.gd")
const CELL := Color("#24508c")
const CELL2 := Color("#2f66a8")
const WARM := Color("#ffd58a")
const COOL := Color("#aee4ff")

const MOUTH_Z := -2300.0        ## the entrance end of the tube
const MOUTH := Vector2(190, 85) ## half width and height of the way in
const TUBE := 390.0
const WHEEL := 1550.0           ## radius to the middle of the rim
const SPOKES := 6
const SIDES := 12               ## the still tube
const PANEL_REACH := 1750.0

var _rng := RandomNumberGenerator.new()


## A ring of points about the Z axis, with a flat at the top and bottom.
func _round(z: float, r: float, sides := SIDES) -> Array:
	var out := []
	for k in sides:
		var a := TAU * (k + 0.5) / sides
		out.append(Vector3(cos(a) * r, sin(a) * r, z))
	return out


## A tube about the Z axis through [z, radius] stations; colours[i] for each stretch.
func _drum(stations: Array, colours: Array, sides := SIDES) -> void:
	var rings := []
	for s: Array in stations:
		rings.append(_round(s[0], s[1], sides))
	loft(rings, func(i: int, _k: int) -> Color: return colours[mini(i, colours.size() - 1)])


## A block with its own axes.
func _slab(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, kind := "panel") -> void:
	var h := size / 2.0
	var rings := []
	for z in [-h.z, h.z]:
		var r := []
		for c: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
			r.append(at + basis * Vector3(c.x, c.y, z))
		rings.append(r)
	loft(rings, flat_colour(color), kind)


## Rows of small lit windows on the flats of a drum, from z0 to z1.
func _windows(z0: float, z1: float, r: float, rows: int, share: float, sides := SIDES) -> void:
	var flat := r * cos(PI / sides)
	var half := r * sin(PI / sides)
	for k in sides:
		var a := TAU * (k + 1.0) / sides
		var out := Vector3(cos(a), sin(a), 0)
		var along := Vector3(-out.y, out.x, 0)
		for row in rows:
			var u := lerpf(-half, half, (row + 1.0) / (rows + 1.0))
			var z := z0
			while z < z1:
				if _rng.randf() < share:
					var at := out * (flat + 1.5) + along * u + Vector3(0, 0, z)
					_pane(at, along * 6.0, Vector3(0, 0, 10.0), out, WARM if _rng.randf() < 0.7 else COOL)
				z += 34.0


func _pane(at: Vector3, u: Vector3, v: Vector3, out: Vector3, color: Color) -> void:
	quad(at - u - v, at + u - v, at + u + v, at - u + v, color, at - out, "glow")


## Low boxes and tanks bolted to the flats of the tube.
func _clutter(z0: float, z1: float, r: float, count: int) -> void:
	for i in count:
		var k := _rng.randi_range(0, SIDES - 1)
		var a := TAU * (k + 1.0) / SIDES
		var b := Basis(Vector3(0, 0, 1), a - PI / 2.0)
		var size := Vector3(_rng.randf_range(30, 90), _rng.randf_range(12, 34), _rng.randf_range(50, 190))
		var at := b * Vector3(_rng.randf_range(-45, 45), r * cos(PI / SIDES) + size.y * 0.4,
			_rng.randf_range(z0, z1))
		_slab(at, size, [HULL2, DARK, HULL][_rng.randi_range(0, 2)], b)


func _mast(from: Vector3, to: Vector3, lamp: Color) -> void:
	_beam(from, to, 9.0, DARK)
	_beam(to - Vector3(18, 0, 0), to + Vector3(18, 0, 0), 4.0, HULL2)
	_lamps.append([to, lamp, 34.0])


var _lamps := []
var hangar := true      ## the game builds its own, so that it can turn


## The end face of the tube with the slot cut in it, and the lit way in.
func _entrance() -> void:
	var z := MOUTH_Z
	var outer := []
	var inner := []
	var n := 48
	for k in n:
		var a := TAU * k / n
		var d := Vector2(cos(a), sin(a))
		var t := minf(MOUTH.x / maxf(absf(d.x), 0.0001), MOUTH.y / maxf(absf(d.y), 0.0001))
		inner.append(Vector3(d.x * t, d.y * t, z))
		outer.append(Vector3(d.x * 420.0, d.y * 420.0, z))
	for k in n:
		var j := (k + 1) % n
		quad(inner[k], outer[k], outer[j], inner[j], HULL2, Vector3(0, 0, z + 200))
	# A raised rim and rows of windows, so the end is not blank.
	for k in 48:
		var a := TAU * (k + 0.5) / 48.0
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3(-out.y, out.x, 0), out, Vector3(0, 0, 1))
		_slab(out * 397 + Vector3(0, 0, z - 9), Vector3(53, 34, 18), HULL if k % 6 != 0 else TRIM, basis)
	for r: float in [272.0, 358.0]:
		for i in 150:
			var a := TAU * i / 150.0
			var out := Vector3(cos(a), sin(a), 0)
			if _rng.randf() < 0.5 and absf(out.x) * r > 70.0:
				_pane(out * r + Vector3(0, 0, z - 2), Vector3(-out.y, out.x, 0) * 4.0, out * 3.0, Vector3(0, 0, -1),
					WARM if _rng.randf() < 0.7 else COOL)
	# The frame round the slot: orange, proud of the face.
	for s in [-1.0, 1.0]:
		_slab(Vector3(0, s * (MOUTH.y + 14), z - 14), Vector3(MOUTH.x * 2 + 56, 28, 28), TRIM)
		_slab(Vector3(s * (MOUTH.x + 14), 0, z - 14), Vector3(28, MOUTH.y * 2, 28), TRIM)
		# Green one side, red the other, so you know which way up to come in.
		for y in [-60.0, -20.0, 20.0, 60.0]:
			_lamps.append([Vector3(s * (MOUTH.x + 16), y, z - 34), Color("#ff5a4a") if s < 0 else Color("#5cff8a"), 26.0])
	# Heavy buffers above and below, and chevrons pointing in.
	for s in [-1.0, 1.0]:
		_slab(Vector3(0, s * 210, z - 22), Vector3(330, 90, 44), DARK)
		for i in 7:
			_pane(Vector3((i - 3) * 44.0, s * 135, z - 3), Vector3(12, 0, 0), Vector3(0, 10, 0), Vector3(0, 0, -1), WARM)
	# The tunnel.
	var deep := 300.0
	var walls := [
		[Vector3(-MOUTH.x, -MOUTH.y, 0), Vector3(MOUTH.x, -MOUTH.y, 0), Color("#434a59")],
		[Vector3(MOUTH.x, -MOUTH.y, 0), Vector3(MOUTH.x, MOUTH.y, 0), Color("#343a47")],
		[Vector3(MOUTH.x, MOUTH.y, 0), Vector3(-MOUTH.x, MOUTH.y, 0), Color("#262b36")],
		[Vector3(-MOUTH.x, MOUTH.y, 0), Vector3(-MOUTH.x, -MOUTH.y, 0), Color("#343a47")],
	]
	for w: Array in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		var mid := (a + b) / 2.0
		quad(a + Vector3(0, 0, z), b + Vector3(0, 0, z), b + Vector3(0, 0, z + deep), a + Vector3(0, 0, z + deep),
			w[2], mid * 3.0 + Vector3(0, 0, z + deep / 2.0), "glow")
		var inward := -mid.normalized()
		for i in 3:
			var at := mid + inward * 2.0 + Vector3(0, 0, z + 60 + i * 95.0)
			_pane(at, (b - a) * 0.3, Vector3(0, 0, 5), inward, Color("#ffb45a") if i % 2 == 0 else COOL)
	# Ribs down the tunnel give it depth.
	for i in 3:
		var rz := z + 60 + i * 90.0
		for side in [-1.0, 1.0]:
			_slab(Vector3(side * (MOUTH.x - 7), 0, rz), Vector3(14, MOUTH.y * 2, 16), HULL2)
			_slab(Vector3(0, side * (MOUTH.y - 6), rz), Vector3(MOUTH.x * 2, 12, 16), HULL2 if side < 0 else DARK)
	# The still bulkhead at the end of the way in, closing the gap to the drum.
	for k in n:
		var j := (k + 1) % n
		var back := Vector3(0, 0, deep)
		var i0: Vector3 = inner[k] + back
		var i1: Vector3 = inner[j] + back
		var o0: Vector3 = Vector3(outer[k].x, outer[k].y, 0).normalized() * 240.0 + Vector3(0, 0, z + deep)
		var o1: Vector3 = Vector3(outer[j].x, outer[j].y, 0).normalized() * 240.0 + Vector3(0, 0, z + deep)
		quad(i0, o0, o1, i1, DARK, Vector3(0, 0, z + deep - 100))


## The still part: entrance head, long tube, bearing, neck, works block.
func _core() -> void:
	# The head round the entrance stands a little wider than the tube.
	var rings := [_round(MOUTH_Z, 420), _round(MOUTH_Z + 80, 450), _round(MOUTH_Z + 260, 450),
		_round(MOUTH_Z + 340, TUBE)]
	for i in 3:
		for k in SIDES:
			var j := (k + 1) % SIDES
			quad(rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k],
				[HULL, TRIM, HULL2][i], Vector3(0, 0, (rings[i][k].z + rings[i + 1][k].z) / 2.0))
	_entrance()
	var z := MOUTH_Z + 340
	_drum_open([[z, TUBE], [-1500, TUBE], [-1470, 410], [-1390, 410], [-1360, TUBE], [-650, TUBE],
		[-620, 430], [-520, 430], [-480, TUBE], [-260, TUBE]],
		[HULL, DARK, HULL2, DARK, HULL, DARK, TRIM, DARK, HULL2])
	_windows(MOUTH_Z + 400, -1520, TUBE, 4, 0.45)
	_windows(-1330, -690, TUBE, 4, 0.45)
	_windows(MOUTH_Z + 100, MOUTH_Z + 250, 450, 3, 0.6)
	_clutter(-1850, -1600, TUBE, 22)
	_clutter(-1250, -800, TUBE, 34)
	# Bearing the wheel turns on.
	_drum([[-260, 440], [-200, 520], [200, 520], [260, 440]], [HULL2, DARK, HULL2])
	_drum([[260, 210], [620, 210]], [DARK])
	# Works block for the power plant.
	_drum([[600, 250], [680, 400], [800, 400], [830, 420], [890, 420], [920, 400], [1150, 400], [1300, 220]],
		[HULL2, HULL, DARK, TRIM, DARK, HULL, HULL2])
	_windows(940, 1130, 400, 3, 0.35)
	_drum([[1300, 150], [1420, 180], [1460, 110]], [DARK, HULL2])
	for s in [-1.0, 1.0]:
		_mast(Vector3(s * 100, 370, MOUTH_Z + 160), Vector3(s * 100, 640, MOUTH_Z + 160), Color("#ff5a4a"))
	_mast(Vector3(0, 0, 1450), Vector3(0, 0, 1800), Color("#ffffff"))


## A drum with no end caps, so nothing covers the slot.
func _drum_open(stations: Array, colours: Array) -> void:
	for i in stations.size() - 1:
		var a := _round(stations[i][0], stations[i][1])
		var b := _round(stations[i + 1][0], stations[i + 1][1])
		for k in SIDES:
			var j := (k + 1) % SIDES
			quad(a[k], a[j], b[j], b[k], colours[i], Vector3(0, 0, (a[k].z + b[k].z) / 2.0))


func _solar() -> void:
	for i in 4:
		var a := PI / 4.0 + PI / 2.0 * i
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var basis := Basis(side, out, Vector3(0, 0, 1))
		_beam(out * 350 + Vector3(0, 0, 980), out * PANEL_REACH + Vector3(0, 0, 980), 46.0, HULL2)
		_slab(out * 470 + Vector3(0, 0, 980), Vector3(110, 120, 110), DARK, basis)
		var at := 620.0
		while at < PANEL_REACH - 100:
			for s in [-1.0, 1.0]:
				var mid: Vector3 = out * (at + 130) + side * (s * 125) + Vector3(0, 0, 980)
				_slab(mid, Vector3(200, 250, 8), HULL2, basis)
				for cx in 3:
					for cy in 4:
						var c: Vector3 = mid + side * ((cx - 1) * 62.0) + out * ((cy - 1.5) * 59.0)
						for face in [-1.0, 1.0]:
							_pane(c + Vector3(0, 0, face * 6.0), side * 28.0, out * 26.5, Vector3(0, 0, face),
								CELL2 if (cx + cy) % 3 == 0 else CELL)
			at += 280.0
		_lamps.append([out * (PANEL_REACH + 30) + Vector3(0, 0, 980), Color("#ffffff"), 40.0])


## The wheel, built about the origin so that it can spin.
func _wheel() -> void:
	var segs := 60
	# Cross section: a chunky eight sided rim, wider along Z than it is deep.
	var section := [Vector2(-120, -70), Vector2(-70, -110), Vector2(70, -110), Vector2(120, -70),
		Vector2(120, 70), Vector2(70, 110), Vector2(-70, 110), Vector2(-120, 70)]  # (z, out)
	var rings := []
	for i in segs + 1:
		var a := TAU * i / segs
		var out := Vector3(cos(a), sin(a), 0)
		var r := []
		for p: Vector2 in section:
			r.append(out * (WHEEL + p.y) + Vector3(0, 0, p.x))
		rings.append(r)
	for i in segs:
		var centre: Vector3 = Vector3(cos(TAU * (i + 0.5) / segs), sin(TAU * (i + 0.5) / segs), 0) * WHEEL
		for k in 8:
			var j := (k + 1) % 8
			var col := HULL
			if k in [1]:
				col = HULL2
			elif k in [5]:
				col = HULL
			elif k in [0, 2, 4, 6]:
				col = HULL2
			elif i % 10 in [4, 5]:
				col = TRIM
			quad(rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k], col, centre)
	# Windows on both faces and round the outside.
	for i in 420:
		var a := TAU * i / 420.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		for face in [-1.0, 1.0]:
			for up in [-40.0, 0.0, 40.0]:
				if _rng.randf() < 0.45:
					_pane(out * (WHEEL + up) + Vector3(0, 0, face * 122.0), side * 6.0, out * 8.0,
						Vector3(0, 0, face), WARM if _rng.randf() < 0.7 else COOL)
		for z in [-40.0, 40.0]:
			if _rng.randf() < 0.35:
				_pane(out * (WHEEL + 112) + Vector3(0, 0, z), side * 7.0, Vector3(0, 0, 10), out, WARM)
	for i in SPOKES:
		var a := PI / 2.0 + TAU * i / SPOKES
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var basis := Basis(side, out, Vector3(0, 0, 1))
		_slab(out * ((500 + WHEEL) / 2.0), Vector3(110, WHEEL - 560, 90), HULL, basis)
		_slab(out * 600, Vector3(190, 170, 170), DARK, basis)
		_slab(out * (WHEEL - 150), Vector3(230, 130, 190), HULL2, basis)
		_slab(out * (WHEEL - 165), Vector3(238, 40, 196), TRIM, basis)
		for s in [-1.0, 1.0]:
			_beam(out * 540 + side * (s * 90), out * (WHEEL - 190) + side * (s * 90), 22.0, DARK)
		var at := 720.0
		while at < WHEEL - 260:
			for face in [-1.0, 1.0]:
				_pane(out * at + Vector3(0, 0, face * 47.0), side * 8.0, out * 12.0, Vector3(0, 0, face), COOL)
			at += 70.0
		# A block of habitat riding the rim between the spokes.
		var b := a + PI / SPOKES
		var o2 := Vector3(cos(b), sin(b), 0)
		var basis2 := Basis(Vector3(-o2.y, o2.x, 0), o2, Vector3(0, 0, 1))
		_slab(o2 * (WHEEL + 120), Vector3(280, 60, 180), HULL2, basis2)
		_slab(o2 * (WHEEL + 165), Vector3(150, 40, 120), DARK, basis2)
		_lamps.append([o2 * (WHEEL + 200), Color("#ff5a4a") if i % 2 == 0 else Color("#5cff8a"), 40.0])


func _light_up(node: Node3D) -> void:
	for l: Array in _lamps:
		var c: Color = l[1]
		Glow.add(node, Color(c.r, c.g, c.b, 0.55), l[2] * 1.8, l[0])
		Glow.add(node, Color(1, 1, 1, 0.8).lerp(c, 0.5), l[2] * 0.5, l[0])
	_lamps.clear()


func build(empty_pads := []) -> Node3D:
	_rng.seed = 11
	uv_scale = 260.0
	_core()
	_solar()
	var station := assemble([])
	_light_up(station)
	_tools = {}
	_wheel()
	var wheel := assemble([])
	wheel.name = "Wheel"
	_light_up(wheel)
	station.add_child(wheel)
	if hangar:
		station.add_child(Hangar.new().build(empty_pads))
	return station
