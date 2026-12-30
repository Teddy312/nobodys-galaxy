## The starter fighter/explorer, from Jessie's first ship sketch. Flat shaded low
## poly with a small pixel panel texture. Nose towards -Z, about 24 units long.
## Not used by the game yet.
extends "ship_kit.gd"


func _engine(x: float, y: float, front: float, back: float, r: float, flames: Array) -> void:
	tube(x, y, [[front, r * 0.62], [front + 0.5, r], [front + 1.6, r], [front + 2.0, r * 0.9],
		[back - 1.4, r * 0.9], [back - 1.0, r * 1.06], [back, r * 0.94]],
		func(i: int, _k: int) -> Color: return [DARK, HULL, TRIM, HULL2, DARK, DARK][i])
	# Dark intake ahead, hot core behind.
	tube(x, y, [[front - 0.04, r * 0.45], [front + 0.02, r * 0.45]], flat_colour(FRAME))
	tube(x, y, [[back, r * 0.68], [back + 0.06, r * 0.68]], flat_colour(Color("#3fbfff")), 8, "glow")
	tube(x, y, [[back + 0.06, r * 0.4], [back + 0.12, r * 0.4]], flat_colour(Color("#e8fbff")), 8, "glow")
	flames.append([Vector3(x, y, back + 0.5), r])


func build() -> Node3D:
	var flames := []

	# Body: a slim neck under the canopy that swells into broad shoulders.
	var body := []
	for s: Array in [[-10.5, 0.25, 0.15, 0.2, -0.3], [-8.6, 1.15, 0.45, 0.8, -0.2], [-4.0, 1.9, 0.7, 1.45, 0.0],
			[-0.5, 2.05, 1.25, 1.55, 0.0], [2.0, 2.8, 1.35, 1.6, 0.0], [5.0, 3.25, 1.2, 1.4, 0.0],
			[8.0, 2.5, 0.95, 1.1, 0.0], [9.4, 1.3, 0.7, 0.7, 0.0]]:
		body.append(ring(Vector3(0, s[4], s[0]), s[1], s[2], s[3]))
	loft(body, func(i: int, k: int) -> Color:
		if k >= 4:
			return DARK if k in [5, 6] else HULL2
		return TRIM if i == 3 and k in [0, 2] else HULL)

	# The long rounded cockpit.
	var glass := []
	for s: Array in [[-10.0, 0.25, 0.15, 0.1], [-9.0, 0.95, 0.75, 0.25], [-7.4, 1.45, 1.35, 0.5],
			[-5.4, 1.65, 1.75, 0.7], [-3.4, 1.55, 1.7, 0.9], [-1.6, 1.15, 1.2, 1.05], [-0.4, 0.55, 0.5, 1.1]]:
		glass.append(ring(Vector3(0, s[3], s[0]), s[1], s[2], 0.3, 10))
	loft(glass, func(i: int, k: int) -> Color:
		if i >= 5:
			return HULL
		return GLASS2 if i >= 1 and i <= 2 and k in [2, 3] else GLASS, "glass")
	# Canopy frames.
	for i in [1, 3, 5]:
		for k in 5:
			_beam(glass[i][k] * 1.0, glass[i][k + 1] * 1.0, 0.11, FRAME)
	for k in [1, 4]:
		for i in range(0, 5):
			_beam(glass[i][k], glass[i + 1][k], 0.11, FRAME)

	# Spine from the cockpit to the tail, with the main drive at its end.
	var spine := []
	for s: Array in [[-0.6, 0.55, 2.1], [1.0, 0.85, 2.2], [7.2, 0.85, 2.0], [9.0, 0.7, 1.5]]:
		spine.append([Vector3(-s[1], 0.8, s[0]), Vector3(s[1], 0.8, s[0]),
			Vector3(s[1] * 0.7, s[2], s[0]), Vector3(-s[1] * 0.7, s[2], s[0])])
	loft(spine, func(i: int, k: int) -> Color: return TRIM if k == 2 and i == 1 else HULL2)
	_engine(0.0, 0.45, 7.6, 10.2, 0.85, flames)

	# Sensor dome under the chin: the explorer's eye.
	var dome := []
	for s: Array in [[0.0, 1.45], [-0.6, 1.35], [-1.15, 1.0], [-1.5, 0.45]]:
		var r := []
		for k in 8:
			var a := TAU * k / 8.0
			r.append(Vector3(cos(a) * s[1], -1.05 + s[0], -5.6 + sin(a) * s[1] * 1.25))
		dome.append(r)
	loft(dome, func(i: int, _k: int) -> Color: return TRIM if i == 0 else Color("#7fe0f0"), "glass")

	for side in [-1.0, 1.0]:
		var m := Vector3(side, 1, 1)
		# Prong under the nose, with a rounded tip.
		tube(side * 1.15, -0.95, [[-14.2, 0.1], [-13.9, 0.32], [-13.2, 0.42], [-7.0, 0.55], [-4.6, 0.55]],
			func(i: int, _k: int) -> Color: return [DARK, DARK, HULL, HULL2][i], 6)
		# Forward strake out to a tip, with the little upright rod.
		plate([Vector3(1.0, -0.55, -9.4) * m, Vector3(6.6, -0.8, -1.2) * m, Vector3(6.6, -0.8, -0.2) * m,
			Vector3(1.6, -0.55, 0.6) * m], Vector3(0, 0.28, 0), HULL, TRIM)
		tube(side * 6.6, -0.8, [[-2.6, 0.08], [-2.0, 0.26], [0.0, 0.26], [0.3, 0.14]], flat_colour(DARK), 6)
		_beam(Vector3(6.6 * side, -1.7, -0.5), Vector3(6.6 * side, 0.55, -0.5), 0.16, HULL2)
		# Engine pylon, then two engines stacked.
		plate([Vector3(2.4, -0.2, 2.6) * m, Vector3(4.6, -0.2, 3.6) * m, Vector3(4.6, -0.2, 8.0) * m,
			Vector3(2.4, -0.2, 7.6) * m], Vector3(0, 0.7, 0), HULL2, DARK)
		_engine(side * 4.7, 0.75, 1.9, 9.4, 0.95, flames)
		_engine(side * 4.7, -1.15, 2.6, 9.8, 0.95, flames)
		# Tall tail fin rising from the engines.
		var fin := [Vector3(4.55, 1.5, 3.6) * m, Vector3(5.9, 6.6, 7.4) * m, Vector3(5.9, 6.6, 9.6) * m,
			Vector3(4.55, 1.5, 8.6) * m]
		plate(fin, Vector3(0.32, -0.08 * side, 0), HULL, DARK)
		plate([fin[0].lerp(fin[1], 0.72), fin[1], fin[2], fin[3].lerp(fin[2], 0.72)],
			Vector3(0.38, -0.1 * side, 0), TRIM, TRIM)
		# Rear wing, angled out and down.
		var wing := [Vector3(5.2, -1.4, 4.6) * m, Vector3(9.4, -3.3, 7.6) * m, Vector3(9.4, -3.3, 9.8) * m,
			Vector3(5.2, -1.4, 8.6) * m]
		plate(wing, Vector3(0, 0.3, 0), HULL, DARK)
		plate([wing[0].lerp(wing[1], 0.78), wing[1], wing[2], wing[3].lerp(wing[2], 0.78)],
			Vector3(0, 0.36, 0), TRIM, TRIM)
		# Running lights: red to port, green to starboard.
		var lamp := Color("#ff4048") if side < 0 else Color("#40ff80")
		_beam(Vector3(9.4 * side, -3.3, 7.7), Vector3(9.4 * side, -3.3, 8.2), 0.34, lamp, "glow")

	return assemble(flames)
