## The nearest station as you see it: its faction's design around a lit hangar, with
## ships, trucks and people. Every ship that flies is one of Traffic's.
class_name StationView
extends Node3D

const PEOPLE := 320
const TRUCKS := 24
const JUMP_FLASH := 0.6    ## seconds of light when a ship's drive takes it away or brings it

var field := MeshInstance3D.new()      ## the glow across the entrance
var guides := Node3D.new()             ## frames to fly through on the way in
var interior: Node3D                   ## the hangar, only drawn when it can be seen
var shell: Node3D                      ## the hangar's walls, which show from outside too
var ship_nodes: Array[Node3D] = []

var _docking: Docking
var _rng := RandomNumberGenerator.new()
var _people := MultiMesh.new()
var _trucks := MultiMesh.new()
var _walkers: Array = []
var _drivers: Array = []
var _engines: Array[Node3D] = []
var _trails: Array[Node3D] = []
var _looks: Array[String] = []   ## what each ship is drawn as
var _shadows: Array[MeshInstance3D] = []
var _design: Port
var _outside: Node3D             ## the model
var _wheel: Node3D
var _drum: Node3D
var _title := Docking.NAME
var _owner := "MERIDIAN COMBINE"
var _states: Array[int] = []
var _jumps: Array = []           ## [halo, seconds left]
var _field_mat := StandardMaterial3D.new()
var _pad_lamps: Node3D
var _time := 0.0


func setup(docking: Docking) -> void:
	_docking = docking
	position = docking.mouth()
	_build(docking.shape())
	update(0.0)


## Puts up another station. The meshes are shared, so only the first of a kind costs.
func _build(design: Port) -> void:
	_design = design
	_rng.seed = 23
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_signs.clear()
	_walkers.clear()
	_drivers.clear()
	_engines.clear()
	_trails.clear()
	_states.clear()
	_looks.clear()
	_shadows.clear()
	_jumps.clear()
	ship_nodes.clear()
	_drum = null
	_people = MultiMesh.new()
	_trucks = MultiMesh.new()
	field = MeshInstance3D.new()
	guides = Node3D.new()
	_outside = design.node()
	add_child(_outside)
	_wheel = _outside.get_node_or_null("Model/Wheel")
	_beacons(design.bounds)
	interior = Node3D.new()
	add_child(interior)
	shell = Node3D.new()
	add_child(shell)
	if design.hub():
		_build_drum()
	else:
		_build_hangar()
		_build_life()
	_build_entrance()
	_build_ships()


## Lights that blink on the far corners, to be seen from a long way off.
func _beacons(box: AABB) -> void:
	var c := box.get_center()
	var h := box.size / 2.0 * 1.02
	var at := [[Vector3(0, h.y, 0), Color("#ff3a30"), 0.0], [Vector3(0, -h.y, 0), Color("#ff3a30"), 0.5],
		[Vector3(-h.x, 0, 0), Color("#ff3a30"), 0.25], [Vector3(h.x, 0, 0), Color("#40ff70"), 0.25],
		[Vector3(0, 0, h.z), Color("#ffffff"), 0.7], [Vector3(-h.x, h.y * 0.5, -h.z), Color("#ffffff"), 0.1],
		[Vector3(h.x, h.y * 0.5, -h.z), Color("#ffffff"), 0.1]]
	for b: Array in at:
		Beacon.add(_outside, b[1], c + b[0], b[2])


var _signs := []                ## [painted name of the station, its colour]
var _banner: MeshInstance3D


## Paints the new owner's and station's names over the old ones.
func rename(station: String, owner: String) -> void:
	_title = station
	_owner = owner
	for entry in _signs:
		_repaint(entry[0], station, entry[1])
	_repaint(_banner, owner, Color("#ff9a30"))


func _repaint(sign: MeshInstance3D, words: String, color: Color) -> void:
	var quad := sign.mesh as QuadMesh
	var scale := quad.size.y / 7.0
	var fresh := _painted(words, color, scale, sign.get_parent())
	sign.mesh = fresh.mesh
	sign.material_override = fresh.material_override
	fresh.free()


## Rows of little windows painted on a wall.
func _windows(wall: Color, lit: Array, share: float, size: int = 64) -> ImageTexture:
	# See-through marks which dots are lit, and so take no shade.
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, Color(wall * _rng.randf_range(0.86, 1.06), 0.0))
	for y in range(3, size - 2, 8):
		for x in range(2, size - 2, 5):
			var color: Color = lit[_rng.randi() % lit.size()] if _rng.randf() < share else Color(wall.darkened(0.55), 0.0)
			for dx in 3:
				for dy in 2:
					img.set_pixel(x + dx, y + dy, color)
	# Plate seams.
	for i in size:
		img.set_pixel(i, 0, Color(wall.darkened(0.45), 0.0))
		img.set_pixel(0, i, Color(wall.darkened(0.45), 0.0))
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


## The walls, decks, town and cargo of a hangar, as [shape, paint, whether it is shell].
func _hangar_shapes() -> Array:
	# Small stations are slimmer than their hangar, so its walls stick out of the
	# hull and are drawn from everywhere. What is in it is not.
	var lamplight := HangarLight.station.bind(_design.tunnel)
	var walls := MeshKit.new(34.0, lamplight, 17.0)
	var outer := MeshKit.new(34.0)
	var deck := MeshKit.new(16.0, lamplight, 14.0)
	var ceiling := MeshKit.new(20.0, lamplight, 40.0)
	var town := MeshKit.new(34.0, lamplight, 24.0)
	var trim := MeshKit.new(20.0, lamplight, 40.0)
	var glow := MeshKit.new()
	var wall := Color("#aab4cc")
	var half := Port.HALL_HALF
	var floor := Port.FLOOR
	var top := Port.CEILING
	var start := _design.tunnel
	var end := Port.HALL_END
	var door := _design.door

	# The way in.
	for x in [-door.x, door.x]:
		ceiling.quad(Vector3(x, -door.y, 0), Vector3(x, door.y, 0), Vector3(x, door.y, start), Vector3(x, -door.y, start),
			Color("#8a96b0"), Vector3(-signf(x), 0, 0))
	for y in [-door.y, door.y]:
		ceiling.quad(Vector3(-door.x, y, 0), Vector3(door.x, y, 0), Vector3(door.x, y, start), Vector3(-door.x, y, start),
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
	ceiling.quad(Vector3(-half, top, start), Vector3(half, top, start), Vector3(half, top, end), Vector3(-half, top, end),
		Color("#707c9c"), Vector3.DOWN)

	# Where the box shows outside, it is windowed all round and lit from space,
	# just outside the faces the hangar lights.
	var skin := 0.6
	for y in [floor - skin, top + skin]:
		outer.quad(Vector3(-half, y, start), Vector3(half, y, start), Vector3(half, y, end), Vector3(-half, y, end),
			wall, Vector3.UP if y > 0.0 else Vector3.DOWN)
	for x in [-half - skin, half + skin]:
		outer.quad(Vector3(x, floor, start), Vector3(x, top, start), Vector3(x, top, end), Vector3(x, floor, end),
			wall, Vector3(signf(x), 0, 0))
	outer.quad(Vector3(-half, floor, end + skin), Vector3(half, floor, end + skin), Vector3(half, top, end + skin),
		Vector3(-half, top, end + skin), wall, Vector3.BACK)
	_holed(outer, start - skin, Vector2(-half, floor), Vector2(half, top), door, wall, Vector3.FORWARD)
	# The floodlamps the light on the deck comes from.
	for x: float in HangarLight.LAMPS_X:
		for z: float in HangarLight.LAMPS_Z:
			glow.box(Vector3(x, top - 6.0, z), Vector3(13, 1.0, 13), Color("#fff0cc"))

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
				town.box(Vector3(x, floor + tall / 2.0, z + into), Vector3(18, tall, deep), Color("#c0c6dc"))
				glow.box(Vector3(x, floor + tall + 0.6, z + into), Vector3(18.4, 1.0, deep + 0.4),
					Color("#ffb340") if i % 2 else Color("#58d6ff"))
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

	var lit := HangarLight.windows(_windows(Color("#3d4566"), [Color("#ffd58a"), Color("#fff0c8"), Color("#9fe8ff"), Color("#ffa060")], 0.55))
	var metal := MeshKit.material(_plates(Color("#e0e4ee")))
	return [
		[walls.mesh(), lit, true],
		[outer.mesh(), lit, true],
		[deck.mesh(), MeshKit.material(_plates(Color("#9aa0b0"))), true],
		[ceiling.mesh(), metal, true],
		[town.mesh(), lit, false],
		[trim.mesh(), metal, false],
		[glow.mesh(), MeshKit.material(), false],
	]


## The names, boards and lamps of a hangar, which go up afresh with each station.
func _dress_hangar() -> void:
	var half := Port.HALL_HALF
	var floor := Port.FLOOR
	var top := Port.CEILING
	var start := _design.tunnel
	var end := Port.HALL_END
	for x: float in HangarLight.LAMPS_X:
		for z: float in HangarLight.LAMPS_Z:
			Glow.add(interior, Color(1.0, 0.85, 0.6, 0.35), 34.0, Vector3(x, top - 8.0, z))
	var title := _painted(_owner, Color("#ff9a30"), 2.0, interior)
	_banner = title
	title.position = Vector3(0, 58, end - 7.0)
	title.rotation.y = PI
	var welcome := _painted(_title, Color("#8fdcff"), 1.4, interior)
	_signs.append([welcome, Color("#8fdcff")])
	welcome.position = Vector3(0, 45, start + 1.0)
	for i in 5:
		for side in [-1.0, 1.0]:
			var board := _painted(["FUEL", "PARTS", "BAR", "MARKET", "CUSTOMS"][i], [Color("#6eeb5a"), Color("#ffb340"), Color("#ff7ac0"), Color("#60d6ff"), Color("#ff6a5c")][i], 0.9, interior)
			board.position = Vector3(side * (half - 6.5), floor + 45.0, start + 70.0 + i * 110.0)
			board.rotation.y = -side * PI / 2.0
	# Soft haze lamps, so the far end reads as a long way off.
	for z in [200.0, 380.0, 560.0]:
		for x in [-115.0, 115.0]:
			Glow.add(interior, Color(1.0, 0.82, 0.55, 0.16), 60.0, Vector3(x, top - 10.0, z))


## Lighting the walls and pads corner by corner takes long enough to feel, so each
## design's are worked out once and shared.
static var _made := {}          ## design -> [shapes, what the dice read afterwards]


func _build_hangar() -> void:
	if not _made.has(_design):
		var shapes := _hangar_shapes()
		shapes.append_array(_pad_shapes())
		_made[_design] = [shapes, _rng.state]
	for row: Array in _made[_design][0]:
		var view := MeshInstance3D.new()
		view.mesh = row[0]
		view.material_override = row[1]
		(shell if row[2] else interior).add_child(view)
	_rng.state = _made[_design][1]
	_dress_hangar()


## Works a design's shapes out ahead of time, while nobody is watching.
static func warm(design: Port) -> void:
	if design.hub():
		var all := []
		for k in Port.Drum.FACES:
			for row in Port.Drum.PAD_Z.size():
				all.append([k, row])
		Port.Drum.new().build(all).free()
	elif not _made.has(design):
		var view := StationView.new()
		view._design = design
		view._rng.seed = 23
		var shapes := view._hangar_shapes()
		shapes.append_array(view._pad_shapes())
		_made[design] = [shapes, view._rng.state]
		view.free()


func _pad_shapes() -> Array:
	var paint := MeshKit.new(1.0, HangarLight.station.bind(_design.tunnel), 14.0)
	var glow := MeshKit.new()
	for i in _design.pad_count():
		var at := _design.pad_at(i)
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
		paint.box(Vector3(x, Port.FLOOR + 0.2, 390), Vector3(1.2, 0.2, 590), Color("#e8b040"))
	return [[paint.mesh(), MeshKit.material(), false], [glow.mesh(), MeshKit.material(), false]]


## The hub's drum of landing pads, the still way in to it, and the name over the far end.
func _build_drum() -> void:
	var all := []
	for k in Port.Drum.FACES:
		for row in Port.Drum.PAD_Z.size():
			all.append([k, row])
	_drum = Port.Drum.new().build(all)
	_drum.position = Vector3(0, 0, Port.HUB_DOOR)
	interior.add_child(_drum)

	var door := _design.door
	var deep := _design.tunnel
	var walls := MeshKit.new(34.0, _drum_light, 40.0)
	var glow := MeshKit.new()
	for x in [-door.x, door.x]:
		walls.quad(Vector3(x, -door.y, 0), Vector3(x, door.y, 0), Vector3(x, door.y, deep), Vector3(x, -door.y, deep),
			Color("#4a5266"), Vector3(-signf(x), 0, 0))
	for y in [-door.y, door.y]:
		walls.quad(Vector3(-door.x, y, 0), Vector3(door.x, y, 0), Vector3(door.x, y, deep), Vector3(-door.x, y, deep),
			Color("#3a4152"), Vector3(0, -signf(y), 0))
	var z := 30.0
	while z < deep:
		for x in [-door.x + 1.0, door.x - 1.0]:
			glow.box(Vector3(x, 0, z), Vector3(1.0, door.y * 1.7, 3.0), Color("#58d6ff") if int(z / 30.0) % 2 else Color("#ffb340"))
		z += 30.0
	walls.add_to(interior, MeshKit.material())
	glow.add_to(interior, MeshKit.material())
	_build_hub_wall()
	var title := _painted(_owner, Color("#ff9a30"), 4.0, interior)
	_banner = title
	title.position = Vector3(0, 90, Port.HUB_END - 8.0)
	title.rotation.y = PI
	var welcome := _painted(_title, Color("#8fdcff"), 3.0, interior)
	_signs.append([welcome, Color("#8fdcff")])
	welcome.position = Vector3(0, -90, Port.HUB_END - 8.0)
	welcome.rotation.y = PI


## The drum's light, on the still parts round its way in.
func _drum_light(p: Vector3, n: Vector3) -> Color:
	return HangarLight.drum(p - Vector3(0, 0, Port.HUB_DOOR), n)


## The drum's front wall has a round opening far bigger than the way in. This still
## wall fills the rest of it.
func _build_hub_wall() -> void:
	var door := _design.door
	var z := _design.tunnel + 0.5
	var rim := Port.Drum.HOLE + 4.0
	var corner := door.angle()
	var turns := [corner, PI - corner, PI + corner, TAU - corner]
	for i in 48:
		turns.append(TAU * i / 48.0)
	turns.sort()
	var plates := MeshKit.new(90.0, _drum_light, 30.0)
	var frame := MeshKit.new()
	for i in turns.size():
		var a := Vector2.from_angle(turns[i])
		var b := Vector2.from_angle(turns[(i + 1) % turns.size()])
		# Where each ray leaves the doorway.
		var in_a := a * minf(door.x / maxf(absf(a.x), 0.0001), door.y / maxf(absf(a.y), 0.0001))
		var in_b := b * minf(door.x / maxf(absf(b.x), 0.0001), door.y / maxf(absf(b.y), 0.0001))
		var mid := fposmod(turns[i] + 0.001 + PI / 2.0 + PI / Port.Drum.FACES, TAU)
		var shade := Color("#8d94a3") if int(mid / TAU * Port.Drum.FACES) % 2 == 0 else Color("#a3a9b6")
		plates.quad(Vector3(in_a.x, in_a.y, z), Vector3(a.x * rim, a.y * rim, z), Vector3(b.x * rim, b.y * rim, z),
			Vector3(in_b.x, in_b.y, z), shade, Vector3.BACK)
	# A lit frame round the way out.
	for s in [-1.0, 1.0]:
		frame.box(Vector3(0, s * (door.y + 5.0), z + 2.0), Vector3(door.x * 2.0 + 20.0, 10, 4), Color("#6f9ce0"))
		frame.box(Vector3(s * (door.x + 5.0), 0, z + 2.0), Vector3(10, door.y * 2.0, 4), Color("#6f9ce0"))
	plates.add_to(interior, MeshKit.material(Port.Drum._panel_texture()))
	frame.add_to(interior, MeshKit.material())


func _build_entrance() -> void:
	var frame := MeshKit.new()
	var door := _design.door
	var thick := 10.0 if not _design.hub() else 16.0
	for s in [-1.0, 1.0]:
		frame.box(Vector3(0, s * (door.y + thick / 2.0), -6), Vector3(door.x * 2 + thick * 2, thick, 12), Color("#6f9ce0"))
		frame.box(Vector3(s * (door.x + thick / 2.0), 0, -6), Vector3(thick, door.y * 2, 12), Color("#6f9ce0"))
		for i in 9:
			var x := -door.x + 4.0 + i * (door.x * 2.0 - 8.0) / 8.0
			frame.box(Vector3(x, s * (door.y + 2.0), -12.6), Vector3(3, 3, 1), Color("#ffc060"))
			if i % 2 == 0:
				Glow.add(self, Color(1.0, 0.65, 0.2, 0.55), 12.0, Vector3(x, s * (door.y + 2.0), -14))
	frame.add_to(self, MeshKit.material())

	# The name over the door.
	var big := 6.0 if _design.hub() else 2.0
	var sign := _painted(_title, Color("#60d6ff"), big)
	_signs.append([sign, Color("#60d6ff")])
	sign.position = Vector3(0, _design.face.y * 1.25 + 4.0 * big, -20)
	sign.rotation.y = PI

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


func _build_ships() -> void:
	for ship in _docking.traffic.ships:
		var node := MeshInstance3D.new()
		add_child(node)
		_engines.append(Glow.add(node, Color(1.0, 0.7, 0.3, 0.7), 7.0 if ship.kind < 2 else 12.0))
		_trails.append(Trail.add(node, Color(1.0, 0.6, 0.25), 2.4 if ship.kind < 2 else 4.0, 110.0))
		ship_nodes.append(node)
		if not _design.hub():
			var under := HangarLight.shadow()
			under.visible = false
			interior.add_child(under)
			_shadows.append(under)
		_states.append(ship.state)
		_looks.append("")


## The dark patch under a ship in the hall, fainter and wider the higher it is.
func _shade(i: int, node: Node3D) -> void:
	var under := _shadows[i]
	var at := node.position
	var height := at.y - Port.FLOOR
	under.visible = node.visible and at.z > _design.tunnel and height < 45.0 \
		and absf(at.x) < Port.HALL_HALF and height > 0.0
	if not under.visible:
		return
	var mesh := (node as MeshInstance3D).mesh
	var size: Vector3 = mesh.get_aabb().size if mesh != null else Vector3(20, 8, 20)
	var wide := 1.0 + height / 40.0
	under.position = Vector3(at.x, Port.FLOOR + 0.95, at.z)
	under.rotation.y = node.basis.get_euler().y
	under.scale = Vector3(size.x * 1.25 * wide, 1.0, size.z * 1.25 * wide)
	under.transparency = clampf((height - 10.0) / 35.0, 0.0, 1.0)


## Another caller, or another system's: draw it as what it now is.
func _dress_ship(i: int, ship: Traffic.Ship) -> void:
	var look := "%d/%d/%s" % [ship.faction, ship.kind, ship.miner]
	if _looks[i] == look:
		return
	_looks[i] = look
	var baked := Designs.caller(ship.faction, ship.kind, i, ship.miner)
	(ship_nodes[i] as MeshInstance3D).mesh = baked.mesh
	_engines[i].position = Vector3(0, 0, baked.stern)
	_trails[i].position = Vector3(0, 0, baked.stern)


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
	interior.add_child(mmi)


func _build_life() -> void:
	var half := Port.HALL_HALF
	var floor := Port.FLOOR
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
func _painted(words: String, color: Color, scale: float, parent: Node3D = null) -> MeshInstance3D:
	var img := Image.create(maxi(int(Pixel.width(words, 1)), 1), 7, false, Image.FORMAT_RGBA8)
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
	(parent if parent != null else self).add_child(mi)
	return mi


func update(delta: float) -> void:
	if _docking.shape() != _design:
		_build(_docking.shape())
	_time += delta
	if _wheel != null:
		_wheel.rotation.z = _docking.ring
	if _drum != null:
		_drum.rotation.z = _docking.spin
	# From beside or behind there is no looking in, so the hangar is not drawn.
	var eye := Vector3(0, 0, -1)
	if is_inside_tree() and get_viewport().get_camera_3d() != null:
		eye = get_viewport().get_camera_3d().global_position - global_position
	interior.visible = _docking.inside or eye.z < _design.tunnel
	guides.visible = _docking.cleared and not _docking.inside
	var open := _docking.cleared or _docking.leaving or _docking.inside
	var tint := Color("#40e070") if open else Color("#4070ff")
	_field_mat.albedo_color = Color(tint, 0.07 + 0.03 * sin(_time * 3.0))

	var ships := _docking.traffic.ships
	for i in ships.size():
		var ship := ships[i]
		var node := ship_nodes[i]
		_dress_ship(i, ship)
		node.visible = ship.state != Traffic.State.AWAY and (interior.visible or ship.at.z < _design.tunnel)
		node.position = ship.position
		node.basis = ship.basis
		if not _design.hub():
			_shade(i, node)
		var engine := _engines[i]
		engine.visible = ship.state != Traffic.State.PARKED
		_trails[i].visible = engine.visible and ship.at.z < -40.0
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
	var run := Port.HALL_END - _design.tunnel - 30.0
	for i in _drivers.size():
		var d: Array = _drivers[i]
		var z := _design.tunnel + 15.0 + fposmod(d[1] + _time * d[2], run)
		_trucks.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(d[0], Port.FLOOR + 1.4, z)))
