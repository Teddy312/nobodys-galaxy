## Shared parts for the faction designs, on top of the house style in ship_kit.
## One unit is a metre. Nose or entrance towards -Z. The game loads these through Port and Designs.
extends "res://scripts/models/ship_kit.gd"

var lamps := []          ## [position, colour, size]
var rng := RandomNumberGenerator.new()
var open := Vector2.ZERO   ## a real way in of this half size, for the game's own hangar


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
var _spare_tools := {}
var _spare_lamps := []
var _in_ring := false


## Call before and after building a hub's rings: what is built in between becomes
## its "Wheel", a part of its own that the station can turn.
func ring_part() -> void:
	var tools := _tools
	_tools = _spare_tools
	_spare_tools = tools
	var lit := lamps
	lamps = _spare_lamps
	_spare_lamps = lit
	_in_ring = not _in_ring


func finish() -> Node3D:
	assert(not _in_ring)
	var node := _lit()
	if not _spare_tools.is_empty():
		ring_part()
		var wheel := _lit()
		wheel.name = "Wheel"
		node.add_child(wheel)
		_in_ring = false
		_spare_tools = {}
	return node


func _lit() -> Node3D:
	var node := assemble([])
	for l: Array in lamps:
		var c: Color = l[1]
		Glow.add(node, Color(c.r, c.g, c.b, 0.45), l[2] * 1.6, l[0])
		Glow.add(node, Color(1, 1, 1, 0.75).lerp(c, 0.5), l[2] * 0.45, l[0])
	lamps.clear()
	_tools = {}
	return node


## The way in: a lit slot on a face looking -Z, wide "w" by high "h" (half sizes).
func door(at: Vector3, w: float, h: float, trim: Color, light: Color) -> void:
	# A lit tunnel drawn in forced perspective, so it reads as a way in.
	var outer := [Vector3(-w, -h, -1), Vector3(w, -h, -1), Vector3(w, h, -1), Vector3(-w, h, -1)]
	var inner := []
	for p: Vector3 in outer:
		if open == Vector2.ZERO:
			inner.append(Vector3(p.x * 0.45, p.y * 0.4, -1.2))
		else:
			inner.append(Vector3(signf(p.x) * open.x, signf(p.y) * open.y, -1.0))
	var shades := [Color("#4a4550"), Color("#322e3a"), Color("#1d1a24"), Color("#322e3a")]
	for k in 4:
		var j := (k + 1) % 4
		quad(at + outer[k], at + outer[j], at + inner[j], at + inner[k], shades[k], at + Vector3(0, 0, 10), "glow")
		if open != Vector2.ZERO:
			continue
		var lit_a: Vector3 = (outer[k] as Vector3).lerp(inner[k], 0.5)
		var lit_b: Vector3 = (outer[j] as Vector3).lerp(inner[j], 0.5)
		_beam(at + lit_a + Vector3(0, 0, -1), at + lit_b + Vector3(0, 0, -1), h * 0.045, light, "glow")
	if open == Vector2.ZERO:
		quad(at + inner[0], at + inner[1], at + inner[2], at + inner[3], light.darkened(0.2), at + Vector3(0, 0, 10), "glow")
	var t := h * 0.22
	for s in [-1.0, 1.0]:
		box(at + Vector3(0, s * (h + t / 2.0), -t / 2.0), Vector3(w * 2 + t * 2, t, t), trim)
		box(at + Vector3(s * (w + t / 2.0), 0, -t / 2.0), Vector3(t, h * 2, t), trim)
		for y in [-0.6, 0.0, 0.6]:
			lamp(at + Vector3(s * (w + t / 2.0), h * y, -t - 2), Color("#ff5a4a") if s < 0 else Color("#5cff8a"), h * 0.16)


## A lumpy rock, flat shaded.
func rock(at: Vector3, r: Vector3, seed_value: int, base := Color("#7a6a5c")) -> void:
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
			var col := base.darkened(rng.randf_range(0.0, 0.28))
			tri(pts[i][k], pts[i][j], pts[i + 1][j], col, at)
			tri(pts[i][k], pts[i + 1][j], pts[i + 1][k], col.darkened(0.06), at)
