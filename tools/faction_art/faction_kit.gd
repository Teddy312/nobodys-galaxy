## Shared parts for the faction designs, on top of the house style in ship_kit.
## One unit is a metre. Nose or entrance towards -Z. Not used by the game yet.
extends "res://tools/ship_art/ship_kit.gd"

var lamps := []          ## [position, colour, size]
var rng := RandomNumberGenerator.new()


## A block with its own axes.
func box(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, kind := "panel") -> void:
	var h := size / 2.0
	var rings := []
	for z in [-h.z, h.z]:
		var r := []
		for c: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
			r.append(at + basis * Vector3(c.x, c.y, z))
		rings.append(r)
	loft(rings, flat_colour(color), kind)


## Both sides at once: x is mirrored.
func pair(at: Vector3, size: Vector3, color: Color, kind := "panel") -> void:
	for s in [-1.0, 1.0]:
		box(at * Vector3(s, 1, 1), size, color, Basis.IDENTITY, kind)


func pane(at: Vector3, u: Vector3, v: Vector3, out: Vector3, color: Color) -> void:
	quad(at - u - v, at + u - v, at + u + v, at - u + v, color, at - out, "glow")


## A row of lit windows from a to b on a face looking "out".
func windows(a: Vector3, b: Vector3, count: int, w: float, h: float, out: Vector3, color: Color, share := 0.7) -> void:
	var along := (b - a).normalized()
	var up := out.cross(along).normalized()
	for i in count:
		if rng.randf() < share:
			pane(a.lerp(b, (i + 0.5) / count) + out * 0.04 * h, along * w / 2.0, up * h / 2.0, out, color)


func lamp(at: Vector3, color: Color, size: float) -> void:
	lamps.append([at, color, size])


## A drive at the stern: nozzle, hot core and glow.
func drive(at: Vector3, r: float, length: float, shell: Color, band: Color, hot: Color) -> void:
	var z := at.z
	tube(at.x, at.y, [[z - length, r * 0.75], [z - length * 0.7, r], [z - length * 0.25, r], [z, r * 1.12]],
		func(i: int, _k: int) -> Color: return [shell, band, DARK][i])
	tube(at.x, at.y, [[z, r * 0.8], [z + r * 0.06, r * 0.8]], flat_colour(hot), 8, "glow")
	tube(at.x, at.y, [[z + r * 0.06, r * 0.45], [z + r * 0.12, r * 0.45]], flat_colour(Color("#fff6e0")), 8, "glow")
	lamps.append([at + Vector3(0, 0, r * 0.6), hot, r * 2.6])


## The finished model, with its glows.
func finish() -> Node3D:
	var node := assemble([])
	for l: Array in lamps:
		var c: Color = l[1]
		Glow.add(node, Color(c.r, c.g, c.b, 0.45), l[2] * 1.6, l[0])
		Glow.add(node, Color(1, 1, 1, 0.75).lerp(c, 0.5), l[2] * 0.45, l[0])
	lamps.clear()
	_tools = {}
	return node
