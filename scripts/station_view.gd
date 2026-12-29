## Kestrel Station as you see it: an enormous hull around a lit hangar, with ships,
## trucks, people and far off traffic. Far away things are painted or are plain lights.
class_name StationView
extends Node3D

const SHIP_SCALE := 1.7
const PEOPLE := 320
const TRUCKS := 24
const FAR_LIGHTS := 220

var field := MeshInstance3D.new()      ## the glow across the entrance
var guides := Node3D.new()             ## frames to fly through on the way in
var ship_nodes: Array[Node3D] = []

var _docking: Docking
var _rng := RandomNumberGenerator.new()
var _people := MultiMesh.new()
var _trucks := MultiMesh.new()
var _lights := MultiMesh.new()
var _walkers: Array = []
var _drivers: Array = []
var _streams: Array = []
var _field_mat := StandardMaterial3D.new()
var _pad_lamps: Node3D
var _time := 0.0


func setup(docking: Docking) -> void:
	_docking = docking
	position = Docking.MOUTH_AT
	_rng.seed = 23
	_build_hull()
	_build_hangar()
	_build_pads()
	_build_entrance()
	_build_ships()
	_build_life()
	update(0.0)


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


func _build_hull() -> void:
	var skin := MeshKit.new(56.0)
	var trim := MeshKit.new(24.0)
	var glow := MeshKit.new()
	var grey := Color("#c3cbe0")
	var blue := Color("#5f8fd0")
	var low := Docking.BODY.position
	var high := Docking.BODY.end
	_holed(skin, 0.0, Vector2(low.x, low.y), Vector2(high.x, high.y), Docking.MOUTH, grey, Vector3.FORWARD)
	for x in [low.x, high.x]:
		skin.quad(Vector3(x, low.y, 0), Vector3(x, high.y, 0), Vector3(x, high.y, high.z), Vector3(x, low.y, high.z),
			grey, Vector3(signf(x), 0, 0))
	for y in [low.y, high.y]:
		skin.quad(Vector3(low.x, y, 0), Vector3(high.x, y, 0), Vector3(high.x, y, high.z), Vector3(low.x, y, high.z),
			grey, Vector3(0, signf(y), 0))
	skin.quad(Vector3(low.x, low.y, high.z), Vector3(high.x, low.y, high.z), Vector3(high.x, high.y, high.z),
		Vector3(low.x, high.y, high.z), grey, Vector3.BACK)
	for box: AABB in Docking.TOWERS:
		skin.box(box.get_center(), box.size, grey)
		trim.box(box.get_center(), box.size * Vector3(1.04, 0.12, 0.7), blue)
		if box.position.z < 0.0:
			for i in int(box.size.x * box.size.y / 500.0):
				var at := Vector3(_rng.randf_range(box.position.x + 5, box.end.x - 5), _rng.randf_range(box.position.y + 4, box.end.y - 4), box.position.z - 0.6)
				glow.box(at, Vector3(_rng.randf_range(3, 9), 1.4, 0.4), [Color("#ffd58a"), Color("#9fe4ff")][i % 2])
	# Ribs and ledges across the front, which give the eye something to measure by.
	for x in [-330.0, -220.0, -110.0, 110.0, 220.0, 330.0]:
		trim.box(Vector3(x, 0, -4), Vector3(10, 600, 8), blue)
	for y in [-210.0, -120.0, 120.0, 210.0]:
		trim.box(Vector3(0, y, -3), Vector3(840, 7, 6), blue.darkened(0.25))
	for y in [-210.0, 210.0]:
		for i in 40:
			glow.box(Vector3(-400 + i * 20.5, y, -7), Vector3(2.5, 2.5, 1), Color("#ffd58a"))
	# Aerials and tanks.
	for i in 26:
		var x := _rng.randf_range(-400, 400)
		var z := _rng.randf_range(30, 970)
		var tall := _rng.randf_range(20, 90)
		if absf(x) < 180.0 and z > 150.0 and z < 700.0:
			continue
		trim.box(Vector3(x, high.y + tall / 2.0, z), Vector3(4, tall, 4), grey)
		glow.box(Vector3(x, high.y + tall + 2.0, z), Vector3(5, 5, 5), Color("#ff6a5c"))
	skin.add_to(self, MeshKit.material(_windows(Color("#626b88"), [Color("#ffe8ac"), Color("#aaeaff")], 0.4)))
	trim.add_to(self, MeshKit.material(_plates(Color("#c8d0e0"))))
	glow.add_to(self, MeshKit.material())
	for at in [Vector3(0, 635, 450), Vector3(-520, 120, 260), Vector3(520, 120, 260)]:
		Glow.add(self, Color(1.0, 0.3, 0.25, 0.8), 45.0, at)
	var sign := _painted(Docking.NAME, Color("#60d6ff"), 2.4)
	sign.position = Vector3(0, Docking.MOUTH.y + 34.0, -9)
	sign.rotation.y = PI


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
	title.position = Vector3(0, 58, end - 7.0)
	title.rotation.y = PI
	var welcome := _painted(Docking.NAME, Color("#8fdcff"), 1.4)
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
		engine.name = "Engine"
		ship_nodes.append(node)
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
	# Far off traffic is only lights: high in the roof, and streams past the hull.
	_multi(_lights, Vector3(1.0, 1.0, 3.0), FAR_LIGHTS)
	for i in FAR_LIGHTS:
		var indoors := i % 4 == 0
		var from: Vector3
		var span: float
		if indoors:
			from = Vector3(_rng.randf_range(-150, 150), _rng.randf_range(58, 76), Docking.TUNNEL + 10.0)
			span = Docking.HALL_END - Docking.TUNNEL - 20.0
		else:
			var lane := i % 3
			from = [Vector3(-640, 120, -90), Vector3(520, -340, -160), Vector3(-80, 340, -120)][lane]
			from += Vector3(_rng.randf_range(-30, 30), _rng.randf_range(-20, 20), _rng.randf_range(-30, 30))
			span = 1400.0
		_streams.append([from, span, _rng.randf() * span, _rng.randf_range(14, 45), indoors, i % 2 == 0])
		_lights.set_instance_color(i, Color("#ffd080") if i % 2 == 0 else Color("#8fdcff"))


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
		(node.get_node("Engine") as Node3D).visible = ship.state != Traffic.State.PARKED

	for i in _walkers.size():
		var w: Array = _walkers[i]
		var swing := sin(_time * w[2] + w[3])
		_people.set_instance_transform(i, Transform3D(Basis.IDENTITY, w[0] + Vector3(0, 0, swing * w[1])))
	var run := Docking.HALL_END - Docking.TUNNEL - 30.0
	for i in _drivers.size():
		var d: Array = _drivers[i]
		var z := Docking.TUNNEL + 15.0 + fposmod(d[1] + _time * d[2], run)
		_trucks.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(d[0], Docking.FLOOR + 1.4, z)))
	var small := Basis.from_scale(Vector3(0.7, 0.7, 0.7))
	var big := Basis.from_scale(Vector3(3.0, 3.0, 4.0))
	var across := Basis(Vector3.UP, PI / 2.0)
	for i in _streams.size():
		var s: Array = _streams[i]
		var way := 1.0 if s[5] else -1.0
		var along := fposmod(s[2] + _time * s[3] * way, s[1])
		var from: Vector3 = s[0]
		if s[4]:
			_lights.set_instance_transform(i, Transform3D(small, from + Vector3(0, 0, along)))
		elif from.x < -400.0 or from.x > 400.0:
			_lights.set_instance_transform(i, Transform3D(big, from + Vector3(0, 0, along)))
		else:
			_lights.set_instance_transform(i, Transform3D(across * big, from + Vector3(along - s[1] / 2.0, 0, 0)))
