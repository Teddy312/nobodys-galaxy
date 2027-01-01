## The seven new station types, laid out once. Each faction's file supplies the
## parts (hull, column, tank, strut, gate, gun...), so a type reads the same
## whoever built it: columns and tanks refine, glowing mouths and a belt make
## things, a slip with half a ship is a yard. One unit is a metre, way in at -Z.
extends RefCounted

const TYPES := ["refinery", "factory", "shipyard", "wharf", "equipment_dock", "trading", "defence"]


static func build(s, kind: String) -> Node3D:
	s.rng.seed = 11
	s.uv_scale = 110.0
	var extra: Array = []
	match kind:
		"refinery": _refinery(s)
		"factory": _factory(s)
		"shipyard": _shipyard(s, extra)
		"wharf": _wharf(s, extra)
		"equipment_dock": _equipment(s, extra)
		"trading": _trading(s, extra)
		"defence": _defence(s)
	var node: Node3D = s.finish()
	for e: Array in extra:
		var ship: Node3D = e[0]
		ship.transform = e[1]
		node.add_child(ship)
	return node


static func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for c in node.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh:
			var b: AABB = c.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


static func _at(pos: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), pos)


static func _refinery(s) -> void:
	s.gate(-330.0, 70.0, 32.0)
	s.core(-240.0, 300.0, 85.0, -40.0)
	s.deck(Vector3(0, -130, 100), Vector3(640, 26, 520))
	s.strut(Vector3(0, -130, 100), Vector3(0, -40, 100), 60.0)
	# Cracking towers: the tall banded columns.
	for c: Array in [[-200.0, -20.0, 520.0, 46.0], [-90.0, 130.0, 420.0, 38.0], [110.0, 40.0, 470.0, 42.0], [220.0, 190.0, 340.0, 34.0]]:
		var base := Vector3(c[0], -118, c[1])
		s.column(base, c[3], c[2])
		for k in 4:
			s.trim(base + Vector3(0, c[2] * (0.22 + k * 0.2), 0), c[3] * 1.18)
		s.strut(base + Vector3(0, c[2] * 0.55, 0), Vector3(0, 40, c[1]), 12.0)
		s.light(base + Vector3(0, c[2] + 30, 0), 18.0)
	# Tank farm along both edges.
	for side in [-1.0, 1.0]:
		for i in 3:
			var at := Vector3(side * 270, -45, -80 + i * 165.0)
			s.store(at, 70.0, i)
			s.strut(at, Vector3(0, -50, at.z), 14.0)
	# Flare boom burning off the waste.
	var tip := Vector3(-520, 240, 330)
	s.strut(Vector3(-280, -120, 320), tip, 18.0)
	_fire(s, tip, 150.0)
	s.flame(tip + Vector3(0, 60, 0), 90.0)
	# Ore hopper at the back, mouth full of rock.
	s.column(Vector3(0, -90, 390), 120.0, 130.0)
	for i in 14:
		var p := Vector3(s.rng.randf_range(-80, 80), 55 + s.rng.randf_range(0, 60), 390 + s.rng.randf_range(-70, 70))
		s.rock(p, Vector3.ONE * s.rng.randf_range(20, 38), i + 3)
	s.flourish(Vector3(0, 55, -150), 60.0)


## A real tongue of flame on the flare, not only its glow.
static func _fire(s, at: Vector3, h: float) -> void:
	var cols: Array = s.fire_colours()
	for layer: Array in [[1.0, cols[0]], [0.62, cols[1]]]:
		var rings := []
		for p: Array in [[0.0, 0.08], [0.22, 0.24], [0.5, 0.17], [1.0, 0.01]]:
			var k: float = layer[0]
			var r: float = h * p[1] * k
			rings.append([at + Vector3(r, h * p[0] * k, 0), at + Vector3(0, h * p[0] * k, r),
				at + Vector3(-r, h * p[0] * k, 0), at + Vector3(0, h * p[0] * k, -r)])
		s.loft(rings, s.flat_colour(layer[1]), "glow")


static func _factory(s) -> void:
	s.gate(-470.0, 70.0, 32.0)
	s.core(-380.0, 420.0, 130.0, 0.0)
	# Furnace mouths down both flanks.
	for side in [-1.0, 1.0]:
		for i in 4:
			s.mouth(Vector3(side * 138, -10, -220 + i * 150.0), 46.0, 44.0, Vector3(side, 0, 0))
	# Stacks, smoking.
	for i in 3:
		var base := Vector3(50, 100, 40 + i * 140.0)
		var h := 330.0 - i * 40.0
		s.column(base, 40.0, h)
		s.trim(base + Vector3(0, h * 0.9, 0), 48.0)
		s.smoke(base + Vector3(0, h + 40, 0), 45.0)
	# The belt carrying finished goods out to the stacks.
	var a := Vector3(-130, -110, -60)
	var b := Vector3(-560, -110, -60)
	s.strut(a + Vector3(0, 0, -45), b + Vector3(0, 0, -45), 16.0)
	s.strut(a + Vector3(0, 0, 45), b + Vector3(0, 0, 45), 16.0)
	s.deck((a + b) / 2.0 + Vector3(0, -8, 0), Vector3(430, 8, 70))
	for i in 6:
		s.crate(a.lerp(b, (i + 0.6) / 6.5) + Vector3(0, 24, 0), Vector3(40, 38, 48), i)
	# The stockyard at the end of it.
	s.deck(Vector3(-660, -130, -20), Vector3(200, 20, 270))
	for i in 3:
		for j in 4:
			for k in (3 - (i + j) % 3):
				s.crate(Vector3(-725 + i * 65.0, -96 + k * 46.0, -110 + j * 62.0), Vector3(58, 42, 54), i + j + k)
	# A gantry crane over the belt.
	for z: float in [-140.0, 20.0]:
		s.strut(Vector3(-400, -110, z), Vector3(-400, 90, z), 14.0)
	s.strut(Vector3(-400, 90, -150), Vector3(-400, 90, 30), 20.0)
	s.strut(Vector3(-400, 90, -60), Vector3(-400, -30, -60), 5.0)
	s.crate(Vector3(-400, -50, -60), Vector3(46, 40, 50), 2)
	s.flourish(Vector3(0, 135, -250), 80.0)


## A large ship half built inside an open frame.
static func _shipyard(s, extra: Array) -> void:
	var probe: Node3D = s.ship(s.big_ship())
	var size := _bounds(probe)
	probe.free()
	var mid := size.get_center()
	var split: float = mid.z + size.size.z * 0.04
	var half: Node3D = s.ship(s.big_ship(), AABB(Vector3(-2000, -2000, split), Vector3(4000, 4000, 4000)))
	extra.append([half, _at(-mid)])
	var w := size.size.x / 2.0 + 45.0
	var h := size.size.y / 2.0 + 25.0
	var l := size.size.z / 2.0 + 30.0
	# The slip: a wall of posts on the far side, open above and towards you.
	s.strut(Vector3(w, h, -l), Vector3(w, h, l), 26.0)
	s.strut(Vector3(w, -h, -l), Vector3(w, -h, l), 26.0)
	s.strut(Vector3(-w, -h, -l), Vector3(-w, -h, l), 26.0)
	for i in 5:
		var z := lerpf(-l, l, i / 4.0)
		s.strut(Vector3(w, -h, z), Vector3(w, h, z), 22.0)
		s.light(Vector3(w + 20, h + 20, z), 20.0)
		s.strut(Vector3(-w, -h, z), Vector3(w, -h, z), 22.0)
		s.strut(Vector3(-w, -h, z), Vector3(-w, -h * 0.45, z), 14.0)
		s.light(Vector3(-w, -h * 0.4, z), 14.0)
	# An arch at each end ties the walls together.
	for z: float in [-l, l]:
		s.strut(Vector3(-w, -h * 0.45, z), Vector3(-w, h, z), 14.0)
		s.strut(Vector3(-w, h, z), Vector3(w, h, z), 22.0)
	# Bare ribs and keel where the plating has not reached yet.
	var rx := size.size.x * 0.2
	var ry := size.size.y * 0.16
	var z0: float = split - mid.z
	var z1 := size.size.z / 2.0 - 20.0
	for i in 8:
		var z := lerpf(z0 + 8, z1, i / 7.0)
		for k in 10:
			var a := TAU * k / 10.0
			var b := TAU * (k + 1) / 10.0
			s.rib(Vector3(cos(a) * rx, sin(a) * ry, z), Vector3(cos(b) * rx, sin(b) * ry, z), 7.0)
	for p: Vector2 in [Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
		s.rib(Vector3(p.x * rx, p.y * ry, z0), Vector3(p.x * rx, p.y * ry, z1), 9.0)
	# Cranes reaching in, welders at work.
	for c: Array in [[1.0, 0.25], [1.0, 0.55], [1.0, 0.8]]:
		var z := lerpf(z0, z1, c[1])
		var shoulder := Vector3(c[0] * w, h, z)
		var elbow := Vector3(c[0] * w * 0.55, h * 0.75, z)
		var hand := Vector3(c[0] * rx * 0.75, ry + 14, z)
		s.strut(shoulder, elbow, 24.0)
		s.strut(elbow, hand, 19.0)
		s.spark(hand, 30.0)
	# Dock house under the slip, with the way in, and plate stock beside it.
	s.core(-l, -l + 260.0, 60.0, -h - 90.0)
	s.gate(-l - 80.0, 55.0, 25.0, -h - 90.0)
	s.strut(Vector3(0, -h - 60, -l + 130), Vector3(0, -h, -l + 130), 40.0)
	s.deck(Vector3(-w - 110, -h, 60), Vector3(180, 18, 300))
	for i in 5:
		for j in 2:
			s.crate(Vector3(-w - 150 + j * 80.0, -h + 34, -50 + i * 55.0), Vector3(64, 44, 44), i + j)
	s.strut(Vector3(-w - 40, -h, 60), Vector3(-w, -h, 60), 20.0)
	s.flourish(Vector3(0, h + 14, -l), 70.0)


## A comb of berths for small and medium ships.
static func _wharf(s, extra: Array) -> void:
	var probe: Node3D = s.ship(s.medium_ship())
	var wide := maxf(_bounds(probe).size.x + 35.0, 95.0)
	probe.free()
	s.gate(-wide * 1.5 - 150.0, 34.0, 16.0)
	s.core(-wide * 1.5 - 70.0, wide * 1.5 + 50.0, 28.0, 0.0)
	var medium: Node3D = s.ship(s.medium_ship())
	var size := _bounds(medium)
	medium.free()
	var long := size.size.z
	var bay := wide
	var reach := long + 80.0
	for side in [-1.0, 1.0]:
		for i in 4:
			var z := -bay * 1.5 + i * bay
			var from := Vector3(side * 45, -40, z)
			var to := Vector3(side * (reach + 45), -40, z)
			s.strut(from, to, 24.0)
			s.strut(to, to + Vector3(0, 95, 0), 10.0)
			s.light(to + Vector3(0, 110, 0), 16.0)
		for i in 3:
			var z := -bay + i * bay
			var at := Vector3(side * (long / 2.0 + 55), 0, z)
			var yaw: float = -side * PI / 2.0
			# The middle berth on one side and the end one on the other hold fighters.
			if (side < 0 and i == 2) or (side > 0 and i == 0):
				for k in 3:
					extra.append([s.ship(s.small_ship()), _at(Vector3(side * (60 + k * 45.0), -12, z), yaw)])
					s.deck(Vector3(side * (60 + k * 45.0), -36, z), Vector3(52, 6, 70))
				s.strut(Vector3(side * 45, -40, z), Vector3(side * 180, -40, z), 10.0)
			elif side > 0 and i == 1:
				# One on the stocks: front half only.
				var split := size.get_center().z
				extra.append([s.ship(s.medium_ship(), AABB(Vector3(-2000, -2000, split), Vector3(4000, 4000, 4000))), _at(at, yaw)])
				for k in 5:
					var x: float = side * (long / 2.0 + 50 - k * long * 0.11)
					var r: float = size.size.x * 0.2
					for q in 8:
						var a := TAU * q / 8.0
						var b := TAU * (q + 1) / 8.0
						s.rib(Vector3(x, sin(a) * r * 0.7, z + cos(a) * r), Vector3(x, sin(b) * r * 0.7, z + cos(b) * r), 3.0)
				s.spark(Vector3(side * (long / 2.0 + 50), 20, z), 22.0)
			else:
				extra.append([s.ship(s.medium_ship()), _at(at, yaw)])
			# A crane arm over each berth.
			s.strut(Vector3(side * 40, 45, z - bay * 0.25), Vector3(side * (long * 0.45 + 60), 95, z - bay * 0.25), 9.0)
			s.strut(Vector3(side * (long * 0.45 + 60), 95, z - bay * 0.25), Vector3(side * (long * 0.45 + 60), 45, z), 5.0)
	s.flourish(Vector3(0, 30, -bay * 1.5), 28.0)


## One ship in a cradle, arms fitting guns to it.
static func _equipment(s, extra: Array) -> void:
	var probe: Node3D = s.ship(s.medium_ship())
	var size := _bounds(probe)
	var mid := size.get_center()
	probe.free()
	extra.append([s.ship(s.medium_ship()), _at(-mid)])
	var w := size.size.x / 2.0 + 35.0
	var h := size.size.y / 2.0 + 25.0
	var l := size.size.z / 2.0
	var floor_y := -h - 40.0
	s.strut(Vector3(0, floor_y, -l), Vector3(0, floor_y, l + 120), 34.0)
	for z: float in [-l * 0.55, l * 0.05, l * 0.65]:
		for side in [-1.0, 1.0]:
			s.strut(Vector3(0, floor_y, z), Vector3(side * w, floor_y, z), 16.0)
			# The near side stays low so the ship can be seen.
			var y: float = 0.0 if side > 0 else floor_y * 0.55
			s.strut(Vector3(side * w, floor_y, z), Vector3(side * w, y, z), 12.0)
			s.strut(Vector3(side * w, y, z), Vector3(side * size.size.x * 0.32, y, z), 6.0)
			s.light(Vector3(side * w, y + 8, z), 9.0)
	# Gantry above with robot arms, each holding something to bolt on.
	var top := h + 90.0
	s.strut(Vector3(w, 0, l * 0.65), Vector3(w, top, l * 0.65), 14.0)
	s.strut(Vector3(w, 0, -l * 0.55), Vector3(w, top, -l * 0.55), 14.0)
	s.strut(Vector3(w, top, -l * 0.55), Vector3(w, top, l * 0.65), 14.0)
	for c: Array in [[-1.0, -0.45], [0.6, -0.05], [-0.4, 0.4]]:
		var z: float = l * c[1]
		var elbow := Vector3(c[0] * w * 0.35, top + 25, z)
		var hand := Vector3(c[0] * w * 0.1, h + 30, z)
		s.strut(Vector3(w, top, z), elbow, 8.0)
		s.strut(elbow, hand, 7.0)
		s.mount(hand + Vector3(0, -16, 0), 14.0, 1.0)
		s.spark(hand + Vector3(0, -22, 0), 16.0)
	# Racks of spare turrets and missiles.
	var rx := -w - 100.0
	s.deck(Vector3(rx, floor_y, 0), Vector3(110, 12, l * 1.7))
	s.strut(Vector3(-w, floor_y, 0), Vector3(rx, floor_y, 0), 16.0)
	for i in 5:
		var z := lerpf(-l * 0.7, l * 0.7, i / 4.0)
		s.mount(Vector3(rx - 20, floor_y + 8, z), 22.0, 1.0)
		for k in 3:
			s.rib(Vector3(rx + 22 + k * 13.0, floor_y + 12, z - 24), Vector3(rx + 22 + k * 13.0, floor_y + 12, z + 24), 8.0)
	# The fitting house behind, with the way in below.
	s.core(l + 90.0, l + 220.0, 38.0, floor_y + 30.0)
	s.gate(-l - 130.0, 34.0, 15.0, floor_y - 25.0)
	s.strut(Vector3(0, floor_y - 20, -l - 60), Vector3(0, floor_y, -l), 22.0)
	s.flourish(Vector3(0, floor_y + 85, l + 140), 28.0)


## A hub of stalls and container racks: everyone's goods in everyone's colours.
static func _trading(s, extra: Array) -> void:
	s.column(Vector3(0, -330, 0), 60.0, 130.0)
	s.column(Vector3(0, -200, 0), 125.0, 250.0)
	s.column(Vector3(0, 50, 0), 70.0, 190.0)
	for y: float in [-200.0, -75.0, 50.0]:
		s.trim(Vector3(0, y, 0), 140.0)
	s.gate(-300.0, 66.0, 30.0, -80.0)
	s.core(-220.0, -60.0, 60.0, -80.0)
	for i in 5:
		var a: float = [PI, -0.0, PI / 2.0, PI * 0.78, PI * 0.22][i]
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var y: float = [-80.0, -80.0, -80.0, 120.0, 120.0][i]
		s.strut(out * 80 + Vector3(0, y, 0), out * 520 + Vector3(0, y, 0), 28.0)
		for j in 5:
			for k in [-1.0, 1.0]:
				for m in [-1.0, 1.0]:
					if s.rng.randf() < 0.82:
						var at: Vector3 = out * (200 + j * 72.0) + side * k * 38.0 + Vector3(0, y + m * 34.0, 0)
						s.crate(at, Vector3(62, 46, 58) if absf(out.x) > 0.7 else Vector3(58, 46, 62), s.rng.randi_range(0, 7))
		s.light(out * 540 + Vector3(0, y, 0), 26.0)
	var freighter: Node3D = s.ship(s.hauler())
	var size := _bounds(freighter)
	var berth := Vector3(-430 - size.size.x / 2.0, -170, -120)
	extra.append([freighter, _at(berth - size.get_center(), 0.0)])
	s.strut(Vector3(-100, -170, -50), Vector3(berth.x + size.size.x * 0.45, -170, -120), 18.0)
	s.flourish(Vector3(0, 250, 0), 95.0)


## A small hard fortress: guns all round, a shield ring, nothing to steal.
static func _defence(s) -> void:
	s.column(Vector3(0, -210, 0), 80.0, 110.0)
	s.column(Vector3(0, -100, 0), 190.0, 180.0)
	s.column(Vector3(0, 80, 0), 100.0, 110.0)
	s.trim(Vector3(0, -55, 0), 200.0)
	s.trim(Vector3(0, 35, 0), 200.0)
	s.gate(-270.0, 55.0, 25.0, -10.0)
	s.core(-200.0, -120.0, 55.0, -10.0)
	for i in 6:
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		var pad := out * 340 + Vector3(0, -40, 0)
		if out.z > -0.5:
			s.strut(out * 160 + Vector3(0, -40, 0), pad, 44.0)
		else:
			s.strut(out * 160 + Vector3(0, -80, 0), pad, 30.0)
		s.deck(pad, Vector3(120, 34, 120))
		s.mount(pad + Vector3(0, 20, 0), 56.0, 1.0, out)
	s.mount(Vector3(0, 190, 0), 62.0, 1.0, Vector3.FORWARD)
	s.mount(Vector3(0, -215, 0), 44.0, -1.0, Vector3.FORWARD)
	# Shield emitters on their own ring.
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		var p := Vector3(cos(a) * 520, -40, sin(a) * 520)
		s.rib(p, Vector3(cos(b) * 520, -40, sin(b) * 520), 12.0)
		if i % 2 == 0:
			s.emitter(p, 34.0)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		s.strut(out * 180 + Vector3(0, -40, 0), out * 520 + Vector3(0, -40, 0), 14.0)
	s.strut(Vector3(0, 190, 60), Vector3(0, 380, 60), 12.0)
	s.light(Vector3(0, 390, 60), 36.0)
	s.flourish(Vector3(0, 100, -110), 55.0)
