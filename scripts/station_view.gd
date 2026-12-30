## Kestrel Station as you see it: an enormous hull around a lit hangar, with ships,
## trucks and people. Every ship that flies is one of Traffic's, solid where you see it.
class_name StationView
extends Node3D

const SHIP_SCALE := 1.7
const PEOPLE := 320
const TRUCKS := 24
const JUMP_FLASH := 0.6    ## seconds of light when a ship's drive takes it away or brings it

var field := MeshInstance3D.new()      ## the glow across the entrance
var guides := Node3D.new()             ## frames to fly through on the way in
var ring := Node3D.new()
var ship_nodes: Array[Node3D] = []

var _docking: Docking
var _rng := RandomNumberGenerator.new()
var _people := MultiMesh.new()
var _trucks := MultiMesh.new()
var _walkers: Array = []
var _drivers: Array = []
var _engines: Array[Node3D] = []
var _states: Array[int] = []
var _jumps: Array = []           ## [halo, seconds left]
var _field_mat := StandardMaterial3D.new()
var _pad_lamps: Node3D
var _time := 0.0


func setup(docking: Docking) -> void:
	_docking = docking
	position = docking.mouth()
	_rng.seed = 23
	_build_hull()
	_build_hangar()
	_build_pads()
	_build_entrance()
	_build_ships()
	_build_life()
	update(0.0)


var _signs := []                ## [painted name of the station, its colour]
var _banner: MeshInstance3D


## Paints the new owner's and station's names over the old ones.
func rename(station: String, owner: String) -> void:
	for entry in _signs:
		_repaint(entry[0], station, entry[1])
	_repaint(_banner, owner, Color("#ff9a30"))


func _repaint(sign: MeshInstance3D, words: String, color: Color) -> void:
	var quad := sign.mesh as QuadMesh
	var scale := quad.size.y / 7.0
	var fresh := _painted(words, color, scale)
	sign.mesh = fresh.mesh
	sign.material_override = fresh.material_override
	fresh.queue_free()


## Rows of little windows painted on a wall.
func _windows(wall: Color, lit: Array, share: float, size: int = 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, wall * _rng.randf_range(0.86, 1.06))
	for y in range(3, size - 2, 8):
		for x in range(2, size - 2, 5):
			var color: Color = lit[_rng.randi() % lit.size()] if _rng.randf() < share else wall.darkened(0.55)
			for dx in 3:
				for dy in 2:
					img.set_pixel(x + dx, y + dy, color)
	# Plate seams.
	for i in size:
		img.set_pixel(i, 0, wall.darkened(0.45))
		img.set_pixel(0, i, wall.darkened(0.45))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _plates(base: Color, size: int = 32) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var edge := x == 0 or y == 0
			img.set_pixel(x, y, base.darkened(0.35) if edge else base * _rng.randf_range(0.85, 1.1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A flat wall in the Z direction with a rectangular hole in the middle of it.
func _holed(kit: MeshKit, z: float, low: Vector2, high: Vector2, hole: Vector2, color: Color, normal: Vector3) -> void:
	var parts := [
		[Vector2(low.x, hole.y), Vector2(high.x, high.y)],
		[Vector2(low.x, low.y), Vector2(high.x, -hole.y)],
		[Vector2(low.x, -hole.y), Vector2(-hole.x, hole.y)],
		[Vector2(hole.x, -hole.y), Vector2(high.x, hole.y)],
	]
	for p in parts:
		var a: Vector2 = p[0]
		var b: Vector2 = p[1]
		kit.quad(Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z), color, normal)


## A patchwork of hull plates, mostly grey with the odd green or rust one.
func _patchwork(size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var paints := [Color("#aab0bc"), Color("#aab0bc"), Color("#aab0bc"), Color("#9aa1b0"), Color("#9aa1b0"),
		Color("#9aa1b0"), Color("#c2c4c8"), Color("#c2c4c8"), Color("#769082"), Color("#98594e"), Color("#5a6072")]
	img.fill(paints[0])
	for i in 260:
		var w := _rng.randi_range(2, 8) * 4
		var h := _rng.randi_range(2, 5) * 4
		var at := Vector2i(_rng.randi_range(0, size / 4 - 1) * 4, _rng.randi_range(0, size / 4 - 1) * 4)
		var paint: Color = paints[_rng.randi() % paints.size()]
		for y in h:
			for x in w:
				var seam := x == 0 or y == 0
				img.set_pixel((at.x + x) % size, (at.y + y) % size, paint.darkened(0.45) if seam else paint * _rng.randf_range(0.92, 1.05))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A point on the round hull: how far round from the front, and round the axis.
static func _on_hull(tilt: float, turn: float, lift := 0.0) -> Vector3:
	var r := Docking.HULL_RADIUS + lift
	return Docking.HULL_AT + Vector3(sin(tilt) * cos(turn), sin(tilt) * sin(turn), -cos(tilt)) * r


## A belt of faces round the hull between two angles from the front.
func _belt(kit: MeshKit, from: float, to: float, color: Color, lift := 0.0, sides := 32, first := 0, step := 1) -> void:
	for i in range(first, sides, step):
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := [_on_hull(from, a, lift), _on_hull(from, b, lift), _on_hull(to, b, lift), _on_hull(to, a, lift)]
		var normal: Vector3 = ((p[0] + p[2]) / 2.0 - Docking.HULL_AT).normalized()
		kit.quad(p[0], p[1], p[2], p[3], color, normal)


## A flat or tubular band about the axis, between two radii and depths.
func _band(kit: MeshKit, r0: float, z0: float, r1: float, z1: float, color: Color, normal_out: float, sides := 32) -> void:
	for i in sides:
		var a := Vector3(cos(TAU * i / sides), sin(TAU * i / sides), 0)
		var b := Vector3(cos(TAU * (i + 1) / sides), sin(TAU * (i + 1) / sides), 0)
		var mid := (a + b).normalized()
		var normal := (mid * normal_out + Vector3.FORWARD * (1.0 - absf(normal_out))).normalized()
		kit.quad(a * r0 + Vector3(0, 0, z0), b * r0 + Vector3(0, 0, z0), b * r1 + Vector3(0, 0, z1), a * r1 + Vector3(0, 0, z1), color, normal)


func _build_hull() -> void:
	var skin := MeshKit.new(170.0)
	var trim := MeshKit.new(24.0)
	var glow := MeshKit.new()
	var grey := Color("#e4e8f0")
	var steel := Color("#8a94ac")
	var dark := Color("#40465a")
	var amber := Color("#ff8a2c")
	var red := Color("#ff4038")
	var white := Color("#eef4ff")
	var radius := Docking.HULL_RADIUS
	var cut := asin(sqrt(radius * radius - pow(Docking.HULL_AT.z - Docking.HULL_CUT, 2.0)) / radius)
	var front := Docking.HULL_CUT

	# The round hull, in belts from the front to the back, with a dark waist.
	var tilts := [cut, 0.72, 0.9, 1.08, 1.27, 1.45, 1.54, 1.72, 1.81, 2.0, 2.2, 2.45, 2.75, PI]
	for i in tilts.size() - 1:
		var waist := i == 6
		_belt(skin, tilts[i], tilts[i + 1], dark if waist else grey, -10.0 if waist else 0.0)
	# Big dark panels, as on a hull that has been patched for a century.
	_belt(trim, 0.95, 1.24, dark, 1.5, 32, 1, 4)
	_belt(trim, 1.86, 2.14, dark, 1.5, 32, 3, 4)
	# Lit bands either side of the waist, and machinery in it.
	for tilt in [1.45, 1.81]:
		_belt(trim, tilt - 0.05, tilt + 0.01, steel, 5.0)
		_belt(glow, tilt - 0.035, tilt - 0.005, amber, 7.0, 64, 0, 2)
		_belt(glow, tilt - 0.035, tilt - 0.005, Color("#ffb350"), 7.0, 64, 1, 2)
	for i in 110:
		var turn := _rng.randf() * TAU
		var tilt := _rng.randf_range(1.56, 1.70)
		var out := (_on_hull(tilt, turn) - Docking.HULL_AT).normalized()
		var basis := Basis(Quaternion(Vector3.UP, out))
		trim.box(_on_hull(tilt, turn, -4.0), Vector3(_rng.randf_range(10, 30), _rng.randf_range(6, 16), _rng.randf_range(10, 30)), steel, basis)
		if i % 3 == 0:
			glow.box(_on_hull(tilt, turn, 8.0), Vector3(3, 3, 3), white if i % 2 else amber, basis)
	# Rows of windows: what makes it read as a town.
	for tilt in [0.66, 0.8, 1.0, 1.16, 1.36, 1.92, 2.08, 2.3]:
		for i in 150:
			if _rng.randf() < 0.45:
				continue
			var turn := TAU * i / 150.0
			var out := (_on_hull(tilt, turn) - Docking.HULL_AT).normalized()
			glow.box(_on_hull(tilt, turn, 1.5), Vector3(7, 2, 3.5), Color("#ffd58a") if i % 5 else Color("#9fe4ff"),
				Basis(Quaternion(Vector3.UP, out)))

	# The docking collar: stepped rings round the way in, as in a great iris.
	var rim := Docking.COLLAR
	_band(skin, rim, front + 6.0, rim, 0.0, grey, 1.0)
	_band(trim, rim + 14.0, 30.0, rim + 14.0, 14.0, steel, 1.0)
	_band(trim, rim, 14.0, rim + 14.0, 14.0, steel, 0.0)
	var steps := [[rim, 176.0, 0.0, steel], [176.0, 150.0, -12.0, dark], [150.0, 126.0, -3.0, steel], [126.0, 104.0, -9.0, dark]]
	for s in steps:
		_band(trim, s[0], s[2], s[1], s[2], s[3], 0.0)
		_band(trim, s[0], 0.0, s[0], s[2], s[3].darkened(0.2), 1.0)
		_band(trim, s[1], s[2], s[1], 0.0, s[3].darkened(0.2), -1.0)
	_entrance_face(skin, 104.0, grey)
	for i in 36:
		var a := TAU * (i + 0.5) / 36.0
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3.BACK, a)
		glow.box(out * 163.0 + Vector3(0, 0, -13), Vector3(9, 4, 2), white, basis)
		glow.box(out * 115.0 + Vector3(0, 0, -10), Vector3(5, 9, 2), red, basis)
		# Struts across the steps.
		trim.box(out * 193.0 + Vector3(0, 0, -5), Vector3(34, 5, 6), steel.darkened(0.15), basis)
		if i % 3 == 0:
			trim.box(out * (rim + 30.0) + Vector3(0, 0, 4), Vector3(34, 9, 9), steel, basis)
			glow.box(out * (rim + 49.0) + Vector3(0, 0, 4), Vector3(5, 5, 5), red, basis)
	for a in [0.6, 2.5, 3.8, 5.7]:
		var at := Vector3(cos(a), sin(a), 0) * 190.0
		trim.box(at + Vector3(0, 0, -45), Vector3(3, 3, 90), steel)
		glow.box(at + Vector3(0, 0, -91), Vector3(5, 5, 5), red)
		Glow.add(self, Color(1.0, 0.25, 0.2, 0.8), 24.0, at + Vector3(0, 0, -93))

	# The shaft out of the back, its works, masts and dark solar vanes.
	var back := Docking.HULL_AT.z + radius
	trim.box(Vector3(0, 0, (back - 20.0 + Docking.SHAFT_END) / 2.0), Vector3(46, 46, Docking.SHAFT_END - back + 20.0), steel)
	for i in 7:
		var z := back + 20.0 + i * 78.0
		_band(trim, 46.0, z, 46.0, z + 16.0, steel, 1.0, 12)
		_band(glow, 47.0, z + 6.0, 47.0, z + 9.0, amber, 1.0, 12)
	var pod := Docking.POD_AT
	for i in 3:
		_band(skin, 80.0 - i * 6.0, pod.z - 90.0 + i * 62.0, 80.0 - i * 6.0, pod.z - 40.0 + i * 62.0, grey, 1.0, 12)
		_band(trim, 0.0, pod.z - 90.0 + i * 62.0, 80.0 - i * 6.0, pod.z - 90.0 + i * 62.0, dark, 0.0, 12)
		_band(trim, 0.0, pod.z - 40.0 + i * 62.0, 80.0 - i * 6.0, pod.z - 40.0 + i * 62.0, dark, 0.0, 12)
	for i in 4:
		var a := PI / 4.0 + PI / 2.0 * i
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3.BACK, a)
		trim.box(out * 250.0 + Vector3(0, 0, 1470), Vector3(380, 5, 5), steel, basis)
		for k in 3:
			trim.box(out * (190.0 + k * 100.0) + Vector3(0, 0, 1470), Vector3(84, 56, 2), Color("#27324c"), basis)
		glow.box(out * 442.0 + Vector3(0, 0, 1470), Vector3(8, 8, 8), red, basis)

	skin.add_to(self, MeshKit.material(_patchwork()))
	trim.add_to(self, MeshKit.material(_plates(Color("#d8deea"))))
	glow.add_to(self, MeshKit.material())
	_build_ring()
	var sign := _painted(Docking.NAME, Color("#60d6ff"), 1.5)
	_signs.append([sign, Color("#60d6ff")])
	sign.position = Vector3(0, 64.0, -5)
	sign.rotation.y = PI


## The face with the way in cut through it: from the rectangle out to the circle.
func _entrance_face(kit: MeshKit, radius: float, color: Color) -> void:
	var door := Docking.MOUTH
	var turns := []
	for i in 40:
		turns.append(TAU * i / 40.0)
	for corner in [door, Vector2(-door.x, door.y), -door, Vector2(door.x, -door.y)]:
		turns.append(fposmod(corner.angle(), TAU))
	turns.sort()
	var edge := func(a: float) -> Vector3:
		var d := Vector2.from_angle(a)
		var reach := minf(door.x / maxf(absf(d.x), 0.0001), door.y / maxf(absf(d.y), 0.0001))
		return Vector3(d.x * reach, d.y * reach, 0)
	for i in turns.size():
		var a: float = turns[i]
		var b: float = turns[(i + 1) % turns.size()]
		kit.quad(edge.call(a), edge.call(b), Vector3(cos(b), sin(b), 0) * radius, Vector3(cos(a), sin(a), 0) * radius,
			color, Vector3.FORWARD)


## The great ring and its spokes, built about its own middle so it can turn.
func _build_ring() -> void:
	var skin := MeshKit.new(170.0)
	var trim := MeshKit.new(24.0)
	var glow := MeshKit.new()
	var steel := Color("#8a94ac")
	var radius := Docking.RING_RADIUS
	var tube := Docking.RING_TUBE
	var sides := 48
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3.BACK, a)
		var chord := TAU * radius / sides + 3.0
		skin.box(out * radius, Vector3(tube * 1.5, chord, tube * 1.5), Color("#dfe3ec"), basis)
		trim.box(out * radius, Vector3(tube * 1.7, chord * 0.14, tube * 1.7), steel, basis)
		# A green belt under glass on the inside, and lights on the outside.
		glow.box(out * (radius - tube * 0.77), Vector3(2, chord - 8.0, tube * 0.7), Color("#4f9a66") if i % 4 else Color("#9fe4ff"), basis)
		glow.box(out * (radius + tube * 0.87), Vector3(4, 6, 10), Color("#ff8a2c") if i % 2 else Color("#eef4ff"), basis)
		for side in [-1.0, 1.0]:
			for k in [-1, 0, 1]:
				var turned: float = a + k * 0.035
				glow.box(Vector3(cos(turned), sin(turned), 0) * radius + Vector3(0, 0, side * (tube * 0.75 + 0.8)),
					Vector3(14, 8, 1), Color("#ffd58a") if (i + k) % 3 else Color("#9fe4ff"), Basis(Vector3.BACK, turned))
	for i in Docking.SPOKES:
		var a := TAU * i / Docking.SPOKES
		var out := Vector3(cos(a), sin(a), 0)
		var basis := Basis(Vector3.BACK, a)
		trim.box(out * radius / 2.0, Vector3(radius - tube, 20, 20), steel, basis)
		for k in 8:
			trim.box(out * (80.0 + k * 58.0), Vector3(12, 28, 28), steel.darkened(0.25), basis)
			glow.box(out * (100.0 + k * 58.0) + Vector3(0, 0, -11), Vector3(5, 3, 2), Color("#ffd58a"), basis)
	trim.box(Vector3.ZERO, Vector3(96, 96, 60), steel)
	ring.position = Vector3(0, 0, Docking.RING_Z)
	add_child(ring)
	skin.add_to(ring, MeshKit.material(_patchwork()))
	trim.add_to(ring, MeshKit.material(_plates(Color("#d8deea"))))
	glow.add_to(ring, MeshKit.material())


func _build_hangar() -> void:
	var walls := MeshKit.new(34.0)
	var deck := MeshKit.new(16.0)
	var trim := MeshKit.new(20.0)
	var glow := MeshKit.new()
	var wall := Color("#aab4cc")
	var half := Docking.HALL_HALF
	var floor := Docking.FLOOR
	var top := Docking.CEILING
	var start := Docking.TUNNEL
	var end := Docking.HALL_END
	var door := Docking.MOUTH

	# The way in.
	for x in [-door.x, door.x]:
		trim.quad(Vector3(x, -door.y, 0), Vector3(x, door.y, 0), Vector3(x, door.y, start), Vector3(x, -door.y, start),
			Color("#8a96b0"), Vector3(-signf(x), 0, 0))
	for y in [-door.y, door.y]:
		trim.quad(Vector3(-door.x, y, 0), Vector3(door.x, y, 0), Vector3(door.x, y, start), Vector3(-door.x, y, start),
			Color("#8a96b0"), Vector3(0, -signf(y), 0))
	for i in 8:
		var z := 6.0 + i * 11.0
		for x in [-door.x + 0.6, door.x - 0.6]:
			glow.box(Vector3(x, 0, z), Vector3(0.6, door.y * 1.7, 1.2), Color("#58d6ff") if i % 2 else Color("#ffb340"))

	_holed(walls, start, Vector2(-half, floor), Vector2(half, top), door, wall, Vector3.BACK)
	walls.quad(Vector3(-half, floor, end), Vector3(half, floor, end), Vector3(half, top, end), Vector3(-half, top, end),
		wall, Vector3.FORWARD)
	for x in [-half, half]:
		walls.quad(Vector3(x, floor, start), Vector3(x, top, start), Vector3(x, top, end), Vector3(x, floor, end),
			wall, Vector3(-signf(x), 0, 0))
	deck.quad(Vector3(-half, floor, start), Vector3(half, floor, start), Vector3(half, floor, end), Vector3(-half, floor, end),
		Color("#a89c92"), Vector3.UP)
	trim.quad(Vector3(-half, top, start), Vector3(half, top, start), Vector3(half, top, end), Vector3(-half, top, end),
		Color("#707c9c"), Vector3.DOWN)

	# Decks of galleries round the walls, where the people of the station look out.
	var length := end - start
	var middle := (start + end) / 2.0
	for y in [floor + 30.0, floor + 62.0, floor + 96.0, floor + 128.0]:
		for x in [-half, half]:
			var inward := -signf(x)
			trim.box(Vector3(x + inward * 3.0, y, middle), Vector3(6, 2, length), Color("#97a3bd"))
			glow.box(Vector3(x + inward * 6.1, y - 0.3, middle), Vector3(0.3, 0.5, length),
				Color("#ffb340") if y < floor + 50.0 else Color("#4f9fd8"))
		trim.box(Vector3(0, y, end - 3.0), Vector3(half * 2.0, 2, 6), Color("#97a3bd"))
		glow.box(Vector3(0, y - 0.3, end - 6.1), Vector3(half * 2.0, 0.5, 0.3), Color("#4f9fd8"))
	# Pillars, and girders overhead.
	for i in 9:
		var z := start + 30.0 + i * 70.0
		for x in [-half + 4.0, half - 4.0]:
			trim.box(Vector3(x, (floor + top) / 2.0, z), Vector3(8, top - floor, 6), Color("#8793ae"))
		trim.box(Vector3(0, top - 4.0, z), Vector3(half * 2.0, 4, 3), Color("#6b7896"))
		for x in [-115.0, -40.0, 40.0, 115.0]:
			glow.box(Vector3(x, top - 6.4, z), Vector3(16, 0.6, 2.4), Color("#eef4ff"))
	# Whole blocks of the town built out from the two end walls, each with lit rows.
	for side in [-1.0, 1.0]:
		for i in 5:
			var x: float = side * (66.0 + i * 22.0)
			for z in [start, end]:
				var tall := _rng.randf_range(34, 118)
				var deep := _rng.randf_range(6, 14)
				var into := deep / 2.0 if z == start else -deep / 2.0
				walls.box(Vector3(x, floor + tall / 2.0, z + into), Vector3(18, tall, deep), Color("#c0c6dc"))
				glow.box(Vector3(x, floor + tall + 0.6, z + into), Vector3(18.4, 1.0, deep + 0.4),
					Color("#ffb340") if i % 2 else Color("#58d6ff"))
	# Pools of light on the deck.
	for z in [215.0, 365.0, 515.0, 665.0]:
		for x in [-91.0, 0.0, 91.0]:
			_pool(Vector3(x, floor + 0.9, z), 66.0)
	# Stacked cargo along both sides.
	var paints := [Color("#c8702c"), Color("#3f7fb8"), Color("#8a9a52"), Color("#b0483c"), Color("#9aa0ac")]
	for x in [-half + 18.0, half - 18.0]:
		var z := start + 16.0
		while z < end - 20.0:
			for k in _rng.randi_range(0, 3):
				trim.box(Vector3(x + _rng.randf_range(-1, 1), floor + 3.0 + k * 6.0, z), Vector3(9, 5.8, 13), paints[_rng.randi() % paints.size()])
			z += 15.0
	# Cranes hanging over the far end.
	for z in [260.0, 520.0]:
		trim.box(Vector3(0, top - 12.0, z), Vector3(half * 1.9, 3, 5), Color("#d89a30"))
		for x in [-92.0, 92.0]:
			trim.box(Vector3(x, top - 22.0, z), Vector3(1, 20, 1), Color("#5c6478"))
			trim.box(Vector3(x, top - 34.0, z), Vector3(9, 5.8, 13), paints[_rng.randi() % paints.size()])

	walls.add_to(self, MeshKit.material(_windows(Color("#3d4566"), [Color("#ffd58a"), Color("#fff0c8"), Color("#9fe8ff"), Color("#ffa060")], 0.55)))
	deck.add_to(self, MeshKit.material(_plates(Color("#9aa0b0"))))
	trim.add_to(self, MeshKit.material(_plates(Color("#e0e4ee"))))
	glow.add_to(self, MeshKit.material())

	var title := _painted("MERIDIAN COMBINE", Color("#ff9a30"), 2.0)
	_banner = title
	title.position = Vector3(0, 58, end - 7.0)
	title.rotation.y = PI
	var welcome := _painted(Docking.NAME, Color("#8fdcff"), 1.4)
	_signs.append([welcome, Color("#8fdcff")])
	welcome.position = Vector3(0, 45, start + 1.0)
	for i in 5:
		for side in [-1.0, 1.0]:
			var board := _painted(["FUEL", "PARTS", "BAR", "MARKET", "CUSTOMS"][i], [Color("#6eeb5a"), Color("#ffb340"), Color("#ff7ac0"), Color("#60d6ff"), Color("#ff6a5c")][i], 0.9)
			board.position = Vector3(side * (half - 6.5), floor + 45.0, start + 70.0 + i * 110.0)
			board.rotation.y = -side * PI / 2.0
	# Soft haze lamps, so the far end reads as a long way off.
	for z in [200.0, 380.0, 560.0]:
		for x in [-115.0, 115.0]:
			Glow.add(self, Color(1.0, 0.82, 0.55, 0.16), 60.0, Vector3(x, top - 10.0, z))


## A warm circle of light lying on the deck.
func _pool(at: Vector3, across: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * across
	quad.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := Glow.material(Color(1.0, 0.82, 0.55, 0.2)).duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mi.material_override = m
	mi.position = at
	add_child(mi)


func _build_pads() -> void:
	var paint := MeshKit.new()
	var glow := MeshKit.new()
	for i in Docking.pad_count():
		var at := Docking.pad_at(i)
		paint.box(at + Vector3(0, 0.15, 0), Vector3(40, 0.3, 40), Color("#4a5268"))
		paint.box(at + Vector3(0, 0.45, 0), Vector3(30, 0.2, 30), Color("#353c52"))
		for s in [-1.0, 1.0]:
			paint.box(at + Vector3(s * 17.5, 0.55, 0), Vector3(1.4, 0.2, 36), Color("#e8b040"))
			paint.box(at + Vector3(0, 0.55, s * 17.5), Vector3(36, 0.2, 1.4), Color("#e8b040"))
			for t in [-1.0, 1.0]:
				glow.box(at + Vector3(s * 20.0, 1.0, t * 20.0), Vector3(1.2, 1.2, 1.2), Color("#6eeb5a"))
		# The number, readable as you face the way out.
		var words := "%02d" % (i + 1)
		for c in words.length():
			var rows: Array = Pixel.GLYPHS[words[c]]
			for y in rows.size():
				for x in 5:
					if rows[y] & (16 >> x):
						paint.box(at + Vector3(7.0 - (c * 6 + x) * 1.3, 0.7, 13.0 - y * 1.3), Vector3(1.3, 0.2, 1.3), Color("#cdd4ea"))
	# Guide lines down the middle of the deck.
	for x in [-24.0, 24.0]:
		paint.box(Vector3(x, Docking.FLOOR + 0.2, 390), Vector3(1.2, 0.2, 590), Color("#e8b040"))
	paint.add_to(self, MeshKit.material())
	glow.add_to(self, MeshKit.material())


func _build_entrance() -> void:
	var frame := MeshKit.new()
	var door := Docking.MOUTH
	for s in [-1.0, 1.0]:
		frame.box(Vector3(0, s * (door.y + 5.0), -6), Vector3(door.x * 2 + 20, 10, 12), Color("#6f9ce0"))
		frame.box(Vector3(s * (door.x + 5.0), 0, -6), Vector3(10, door.y * 2, 12), Color("#6f9ce0"))
		for i in 9:
			var x := -door.x + 4.0 + i * (door.x * 2.0 - 8.0) / 8.0
			frame.box(Vector3(x, s * (door.y + 2.0), -12.6), Vector3(3, 3, 1), Color("#ffc060"))
			if i % 2 == 0:
				Glow.add(self, Color(1.0, 0.65, 0.2, 0.55), 12.0, Vector3(x, s * (door.y + 2.0), -14))
	frame.add_to(self, MeshKit.material())

	var pane := QuadMesh.new()
	pane.size = door * 2.0
	field.mesh = pane
	_field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_field_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	field.material_override = _field_mat
	add_child(field)

	add_child(guides)
	var kit := MeshKit.new()
	for i in 4:
		var z := -40.0 - i * 50.0
		for s in [-1.0, 1.0]:
			kit.box(Vector3(0, s * door.y * 0.8, z), Vector3(door.x * 1.6, 0.8, 0.8), Color("#8cff70"))
			kit.box(Vector3(s * door.x * 0.8, 0, z), Vector3(0.8, door.y * 1.6, 0.8), Color("#8cff70"))
	kit.add_to(guides, MeshKit.material())


## One mesh for each kind of ship, shared by all of them. They fly towards -Z.
static func ship_mesh(kind: int) -> ArrayMesh:
	var k := MeshKit.new()
	var glass := Color("#8fe8ff")
	var dark := Color("#3c4258")
	var burn := Color("#ffd080")
	match kind:
		0:  # shuttle
			k.box(Vector3(0, 0, 0.5), Vector3(4, 2.6, 6), Color("#e8e4d8"))
			k.box(Vector3(0, -0.3, -3.2), Vector3(3, 1.6, 1.8), Color("#e8e4d8"))
			k.box(Vector3(0, 0.6, -3.3), Vector3(2.4, 0.7, 1.7), glass)
			k.box(Vector3(0, -0.4, 1.0), Vector3(7, 0.5, 3), Color("#d8782c"))
			k.box(Vector3(0, 2.0, 2.6), Vector3(0.4, 1.8, 1.6), Color("#d8782c"))
			for x in [-1.1, 1.1]:
				k.box(Vector3(x, 0, 3.7), Vector3(1.2, 1.2, 0.6), burn)
		1:  # fighter
			k.box(Vector3(0, 0, 0), Vector3(1.8, 1.4, 7), Color("#aebbd6"))
			k.box(Vector3(0, 0.9, -1.0), Vector3(1.1, 0.7, 2.2), glass)
			for x in [-1.0, 1.0]:
				k.box(Vector3(x * 2.8, -0.2, 1.4), Vector3(4.4, 0.35, 2.4), Color("#4f86c8"), Basis(Vector3.UP, -x * 0.45))
				k.box(Vector3(x * 4.6, 0, 1.6), Vector3(0.6, 0.6, 4.2), dark)
				k.box(Vector3(x * 0.6, 0, 3.7), Vector3(0.8, 0.8, 0.5), burn)
		2:  # freighter
			k.box(Vector3(0, 0, -6.5), Vector3(5, 4, 4), Color("#c8ccd8"))
			k.box(Vector3(0, 0.8, -8.6), Vector3(4, 1.2, 0.4), glass)
			k.box(Vector3(0, -1.0, 0.5), Vector3(1.6, 1.6, 11), dark)
			var paints := [Color("#c8702c"), Color("#3f7fb8"), Color("#8a9a52")]
			for i in 3:
				for x in [-2.4, 2.4]:
					k.box(Vector3(x, -0.6, -2.6 + i * 3.5), Vector3(3.2, 3.6, 3.2), paints[(i + int(x > 0)) % 3])
			k.box(Vector3(0, 0, 8.0), Vector3(7, 4.4, 3.4), Color("#8f98ae"))
			for x in [-2.0, 2.0]:
				k.box(Vector3(x, 0, 9.9), Vector3(2.2, 2.2, 0.6), burn)
		_:  # hauler
			k.box(Vector3(0, 0, 1), Vector3(9, 6, 15), Color("#9c8f7c"))
			k.box(Vector3(0, -0.5, -8.5), Vector3(6.5, 4, 4), Color("#9c8f7c"))
			k.box(Vector3(0, 0.6, -10.6), Vector3(5, 1.0, 0.4), glass)
			k.box(Vector3(0, 3.6, 3), Vector3(5, 1.2, 9), dark)
			for x in [-5.6, 5.6]:
				k.box(Vector3(x, -1.0, 4), Vector3(2.4, 2.8, 9), Color("#b0483c"))
				k.box(Vector3(x, -1.0, 8.9), Vector3(1.8, 2.0, 0.6), burn)
			for i in 7:
				k.box(Vector3(4.6, 0.8, -4.0 + i * 1.8), Vector3(0.2, 0.7, 0.8), Color("#ffe9b0"))
				k.box(Vector3(-4.6, 0.8, -4.0 + i * 1.8), Vector3(0.2, 0.7, 0.8), Color("#ffe9b0"))
	return k.mesh()


func _build_ships() -> void:
	var meshes := []
	for kind in Traffic.KINDS:
		meshes.append(ship_mesh(kind))
	var mat := MeshKit.material()
	for ship in _docking.traffic.ships:
		var node := MeshInstance3D.new()
		node.mesh = meshes[ship.kind]
		node.material_override = mat
		add_child(node)
		var engine := Glow.add(node, Color(1.0, 0.7, 0.3, 0.7), 7.0 if ship.kind < 2 else 12.0,
			Vector3(0, 0, [5.0, 5.0, 11.0, 10.5][ship.kind]))
		_engines.append(engine)
		ship_nodes.append(node)
		_states.append(ship.state)
	# Two giants berthed high against the far wall.
	for x in [-90.0, 90.0]:
		var giant := MeshInstance3D.new()
		giant.mesh = meshes[3]
		giant.material_override = mat
		add_child(giant)
		giant.position = Vector3(x, 14, Docking.HALL_END - 36.0)
		giant.rotation.y = PI / 2.0
		giant.scale = Vector3.ONE * 3.4


func _multi(mm: MultiMesh, size: Vector3, count: int) -> void:
	var cube := BoxMesh.new()
	cube.size = size
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = cube
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshKit.material()
	mmi.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	add_child(mmi)


func _build_life() -> void:
	var half := Docking.HALL_HALF
	var floor := Docking.FLOOR
	_multi(_people, Vector3(0.7, 1.8, 0.7), PEOPLE)
	var coats := [Color("#ffb340"), Color("#e8ecff"), Color("#60d6ff"), Color("#ff7a5c"), Color("#9aa860")]
	for i in PEOPLE:
		var at: Vector3
		if i % 2:
			# Up on the galleries.
			var x := (half - 3.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var deck: float = [30.0, 62.0, 96.0][_rng.randi() % 3]
			at = Vector3(x, floor + deck + 1.9, _rng.randf_range(110, 670))
		else:
			# On the deck, in the walkways between the pads.
			var x: float = [-145.0, -91.0, -33.0, 33.0, 91.0, 145.0][_rng.randi() % 6]
			at = Vector3(x + _rng.randf_range(-3, 3), floor + 0.9, _rng.randf_range(110, 670))
		_walkers.append([at, _rng.randf_range(4, 30), _rng.randf_range(0.04, 0.2), _rng.randf() * TAU])
		_people.set_instance_color(i, coats[_rng.randi() % coats.size()])
	_multi(_trucks, Vector3(3.0, 2.0, 5.5), TRUCKS)
	for i in TRUCKS:
		var x: float = [-91.0, -30.0, 30.0, 91.0][i % 4]
		_drivers.append([x + _rng.randf_range(-1.5, 1.5), _rng.randf() * 1000.0, _rng.randf_range(7, 15) * (1.0 if i % 2 else -1.0)])
		_trucks.set_instance_color(i, Color("#e8b040") if i % 3 else Color("#d8dce8"))
func _painted(words: String, color: Color, scale: float) -> MeshInstance3D:
	var img := Image.create(int(Pixel.width(words, 1)), 7, false, Image.FORMAT_RGBA8)
	for i in words.length():
		var rows: Array = Pixel.GLYPHS.get(words[i], [])
		for y in rows.size():
			for x in 5:
				if rows[y] & (16 >> x):
					img.set_pixel(i * 6 + x, y, color)
	var quad := QuadMesh.new()
	quad.size = Vector2(img.get_width(), img.get_height()) * scale
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = m
	add_child(mi)
	return mi


func update(delta: float) -> void:
	_time += delta
	ring.rotation.z = _docking.spin
	guides.visible = _docking.cleared and not _docking.inside
	var open := _docking.cleared or _docking.leaving or _docking.inside
	var tint := Color("#40e070") if open else Color("#4070ff")
	_field_mat.albedo_color = Color(tint, 0.07 + 0.03 * sin(_time * 3.0))

	var ships := _docking.traffic.ships
	for i in ships.size():
		var ship := ships[i]
		var node := ship_nodes[i]
		node.visible = ship.state != Traffic.State.AWAY
		node.position = ship.position
		node.basis = ship.basis.scaled_local(Vector3.ONE * SHIP_SCALE)
		var engine := _engines[i]
		engine.visible = ship.state != Traffic.State.PARKED
		# Far off, the burn is what you see of a ship.
		var far := 0.0
		if is_inside_tree() and get_viewport().get_camera_3d() != null:
			far = get_viewport().get_camera_3d().global_position.distance_to(node.global_position)
		engine.scale = Vector3.ONE * maxf(7.0 if ship.kind < 2 else 12.0, far * 0.012)
		var was := _states[i]
		_states[i] = ship.state
		if was != ship.state and (was == Traffic.State.AWAY or ship.state == Traffic.State.AWAY):
			_jumps.append([Glow.add(self, Color(0.6, 0.85, 1.0, 0.95), 1.0, ship.position), JUMP_FLASH])
	for k in range(_jumps.size() - 1, -1, -1):
		var jump: Array = _jumps[k]
		jump[1] -= delta
		if jump[1] <= 0.0:
			jump[0].queue_free()
			_jumps.remove_at(k)
		else:
			jump[0].scale = Vector3.ONE * 120.0 * jump[1] / JUMP_FLASH

	for i in _walkers.size():
		var w: Array = _walkers[i]
		var swing := sin(_time * w[2] + w[3])
		_people.set_instance_transform(i, Transform3D(Basis.IDENTITY, w[0] + Vector3(0, 0, swing * w[1])))
	var run := Docking.HALL_END - Docking.TUNNEL - 30.0
	for i in _drivers.size():
		var d: Array = _drivers[i]
		var z := Docking.TUNNEL + 15.0 + fposmod(d[1] + _time * d[2], run)
		_trucks.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(d[0], Docking.FLOOR + 1.4, z)))
