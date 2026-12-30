## The heavy single seat fighter, from Jessie's second ship sketch: about five times
## as long as the starter. A blunt head with two tall blades, a narrow neck, the
## cockpit on the stern and one fin underneath. Not used by the game yet.
extends "ship_kit.gd"

const RED := Color("#b8453a")


func _box(at: Vector3, size: Vector3, color: Color, kind := "panel") -> void:
	var h := size / 2.0
	var rings := []
	for z in [-h.z, h.z]:
		rings.append([at + Vector3(-h.x, -h.y, z), at + Vector3(h.x, -h.y, z),
			at + Vector3(h.x, h.y, z), at + Vector3(-h.x, h.y, z)])
	loft(rings, flat_colour(color), kind)


## A gun pointing forward, its muzzle "length" ahead of its root.
func _gun(at: Vector3, length: float, r: float) -> void:
	tube(at.x, at.y, [[at.z - length, r * 0.8], [at.z - length + 1.2, r * 0.8]], flat_colour(FRAME), 6)
	tube(at.x, at.y, [[at.z - length + 1.2, r * 0.5], [at.z - length * 0.45, r * 0.5]], flat_colour(HULL2), 6)
	tube(at.x, at.y, [[at.z - length * 0.45, r], [at.z, r]], flat_colour(DARK), 6)


## A small twin turret sitting on a deck.
func _turret(at: Vector3) -> void:
	var base := []
	for s: Array in [[0.0, 2.6], [1.2, 2.2], [2.2, 1.2]]:
		var r := []
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			r.append(at + Vector3(cos(a) * s[1], s[0], sin(a) * s[1]))
		base.append(r)
	loft(base, func(i: int, _k: int) -> Color: return DARK if i == 0 else HULL)
	for x in [-0.8, 0.8]:
		_gun(at + Vector3(x, 1.3, -0.8), 5.0, 0.4)


func build() -> Node3D:
	uv_scale = 7.0
	var flames := []

	# Head: the blunt, faceted front block.
	var front := []
	for s: Array in [[-50.0, 9.0, 3.5, 6.0], [-42.0, 12.0, 7.5, 9.0], [-28.0, 12.5, 9.0, 10.0],
			[-18.0, 8.0, 6.0, 7.0]]:
		front.append(ring(Vector3(0, 0, s[0]), s[1], s[2], s[3]))
	loft(front, func(i: int, k: int) -> Color:
		if k >= 4:
			return DARK if k in [5, 6] else HULL2
		return RED if i == 1 and k in [0, 2] else HULL)
	# The recessed face between the blades, with its big central cannon.
	_box(Vector3(0, -1.5, -50.3), Vector3(13, 7, 1.0), FRAME)
	_box(Vector3(0, -1.5, -51.5), Vector3(3.2, 9, 2.6), HULL2)
	_gun(Vector3(0, -3.5, -50.0), 14.0, 1.5)

	for side in [-1.0, 1.0]:
		var x: float = 15.0 * side
		# The tall rounded blade on each side of the head.
		var blade := []
		for s: Array in [[-60.0, 1.0, 10.0, -3.0], [-58.0, 2.3, 12.5, -3.0], [-46.0, 3.0, 13.0, -3.0],
				[-33.0, 3.0, 10.0, -1.5], [-22.0, 2.0, 5.0, 0.0]]:
			var z: float = s[0]
			var w: float = s[1]
			var h: float = s[2]
			var y: float = s[3]
			blade.append([Vector3(x - w, y - h + w, z), Vector3(x - w * 0.45, y - h, z),
				Vector3(x + w * 0.45, y - h, z), Vector3(x + w, y - h + w, z), Vector3(x + w, y + h - w, z),
				Vector3(x + w * 0.45, y + h, z), Vector3(x - w * 0.45, y + h, z), Vector3(x - w, y + h - w, z)])
		loft(blade, func(i: int, k: int) -> Color:
			if i == 0:
				return DARK
			if i == 1 and k in [3, 7]:
				return RED
			return HULL if k in [3, 4, 5, 7] else HULL2)
		_box(Vector3(12.0 * side, -2.0, -38.0), Vector3(5, 5, 14), DARK)
		# Two heavy cannons in each blade.
		for y in [3.0, -9.0]:
			_gun(Vector3(x, y, -56.0), 12.0, 1.1)
		# Missile hatches on the head's shoulders.
		for i in 4:
			_box(Vector3(7.3 * side, 7.6, -39.0 + i * 3.6), Vector3(3.0, 1.2, 2.6), FRAME)
			_box(Vector3(7.3 * side, 8.3, -39.0 + i * 3.6), Vector3(1.6, 0.3, 1.2), RED)
		_beam(Vector3(x, 10.2, -46.0), Vector3(x, 10.2, -44.5), 1.0,
			Color("#ff4048") if side < 0 else Color("#40ff80"), "glow")

		# Rails along the stern, with rounded noses.
		tube(12.3 * side, -0.5, [[4.0, 0.6], [6.0, 2.0], [10.0, 2.2], [46.0, 2.2], [50.0, 1.2]],
			func(i: int, _k: int) -> Color: return [DARK, HULL, HULL2, DARK][i], 8)
		_gun(Vector3(12.3 * side, -2.8, 18.0), 16.0, 0.8)
		# Side drive housings on the neck, pipes running to the stern.
		tube(6.8 * side, -2.0, [[-18.0, 0.9], [9.0, 0.9]], flat_colour(DARK), 6)
		tube(6.4 * side, 1.8, [[-18.0, 0.55], [9.0, 0.55]], flat_colour(HULL2), 6)

	# Narrow neck with armour ribs.
	var neck := []
	for s: Array in [[-18.0, 6.0, 5.0, 6.0], [8.0, 6.0, 5.0, 6.0]]:
		neck.append(ring(Vector3(0, 0, s[0]), s[1], s[2], s[3]))
	loft(neck, func(_i: int, k: int) -> Color: return DARK if k >= 4 else HULL2)
	for z in [-13.0, -5.0, 3.0]:
		var rib := []
		for dz in [0.0, 2.4]:
			rib.append(ring(Vector3(0, 0, z + dz), 7.0, 5.9, 6.9))
		loft(rib, func(_i: int, k: int) -> Color: return HULL2 if k >= 4 else HULL)

	# Collar, then the stern hull.
	var stern := []
	for s: Array in [[7.0, 7.0, 5.5, 6.5], [9.0, 10.0, 7.5, 8.5], [13.0, 11.0, 7.0, 8.0],
			[44.0, 11.0, 7.0, 8.0], [52.0, 8.0, 6.5, 7.0]]:
		stern.append(ring(Vector3(0, 0, s[0]), s[1], s[2], s[3]))
	loft(stern, func(i: int, k: int) -> Color:
		if i == 0:
			return DARK
		if k >= 4:
			return DARK if k in [5, 6] else HULL2
		return RED if i == 1 else HULL)

	# The one seat: a canopy small against the ship, in an armoured surround.
	var glass := []
	for s: Array in [[10.0, 0.8, 0.5, 6.6], [12.5, 3.0, 3.2, 6.6], [16.5, 3.6, 4.8, 6.8],
			[21.0, 3.4, 4.6, 7.0], [23.5, 2.4, 3.0, 7.0]]:
		glass.append(ring(Vector3(0, s[3], s[0]), s[1], s[2], 0.4, 10))
	loft(glass, func(i: int, k: int) -> Color: return GLASS2 if i == 1 and k in [2, 3] else GLASS, "glass")
	for i in [1, 2, 3, 4]:
		for k in 5:
			_beam(glass[i][k], glass[i][k + 1], 0.3, FRAME)
	for k in [1, 4]:
		for i in range(0, 4):
			_beam(glass[i][k], glass[i + 1][k], 0.3, FRAME)
	for x in [-5.0, 5.0]:
		_box(Vector3(x, 7.6, 18.0), Vector3(2.0, 2.4, 12.0), HULL)

	# Raised deck behind the cockpit.
	var deck := []
	for s: Array in [[23.5, 5.0, 10.6], [27.0, 6.0, 13.0], [49.0, 6.0, 13.0], [52.0, 4.5, 11.0]]:
		deck.append([Vector3(-s[1], 5.0, s[0]), Vector3(s[1], 5.0, s[0]),
			Vector3(s[1] * 0.75, s[2], s[0]), Vector3(-s[1] * 0.75, s[2], s[0])])
	loft(deck, func(i: int, k: int) -> Color: return RED if i == 1 and k == 2 else HULL2)

	# Turrets: two on the head, two on the neck, one aft.
	for side in [-1.0, 1.0]:
		_turret(Vector3(3.6 * side, 8.6, -30.0))
	_turret(Vector3(0, 5.0, -9.0))
	_turret(Vector3(0, 5.0, -1.0))
	_turret(Vector3(0, 12.8, 40.0))

	# The single big drive.
	tube(0.0, 1.0, [[50.0, 6.5], [53.0, 7.8], [57.0, 7.2], [58.5, 7.9], [62.0, 6.8]],
		func(i: int, _k: int) -> Color: return [DARK, HULL2, DARK, DARK][i], 10)
	tube(0.0, 1.0, [[62.0, 5.2], [62.3, 5.2]], flat_colour(Color("#3fbfff")), 10, "glow")
	tube(0.0, 1.0, [[62.3, 3.1], [62.6, 3.1]], flat_colour(Color("#e8fbff")), 10, "glow")
	flames.append([Vector3(0, 1.0, 64.0), 6.0])

	# One fin underneath, sweeping up to a point behind the drive.
	var upper := [[14.0, -7.0], [28.0, -7.0], [40.0, -7.0], [50.0, -7.0], [58.0, -7.6], [66.0, -4.0]]
	var lower := [[11.0, -29.0], [28.0, -25.0], [40.0, -20.0], [50.0, -15.0], [58.0, -10.5], [67.0, -3.5]]
	for i in upper.size() - 1:
		plate([Vector3(0, upper[i][1], upper[i][0]), Vector3(0, upper[i + 1][1], upper[i + 1][0]),
			Vector3(0, lower[i + 1][1], lower[i + 1][0]), Vector3(0, lower[i][1], lower[i][0])],
			Vector3(1.6, 0, 0), HULL, DARK)
		_beam(Vector3(0, lower[i][1], lower[i][0]), Vector3(0, lower[i + 1][1], lower[i + 1][0]), 2.0, RED)

	return assemble(flames)
