## The Tharn as drawn: pyramids, and pyramids made of pyramids, lit like every hull
## with a sickly green at the seams. Also what is left behind them.
class_name TharnModels
extends RefCounted

const Kit := preload("res://scripts/models/ship_kit.gd")

const HULL := Color("#8c94a8")
const BASE := Color("#4c5548")
const TRIM := Color("#a4aeae")
const SEAM := Color("#60a034")
const GREEN := Color("#aaff5a")

const LENGTH := [18.0, 140.0, 290.0]
const LAYERS := [1, 3, 4]          ## 1, 14 and 30 small pyramids
const WIDE := [11.0, 24.0, 35.0]   ## of one of them

static var _ships := {}


## One four sided pyramid, apex towards -Z, glowing at its base.
static func _pyramid(kit: RefCounted, at: Vector3, w: float, h: float, core: bool, turn := Basis.IDENTITY) -> void:
	var apex := at + turn * Vector3(0, 0, -h * 0.6)
	var base: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		base.append(at + turn * Vector3(c.x * w / 2.0, c.y * w / 2.0, h * 0.4))
	for i in 4:
		kit.tri(apex, base[i], base[(i + 1) % 4], HULL, at)
	kit.quad(base[0], base[1], base[2], base[3], BASE, at)
	if core:
		var inner: Array[Vector3] = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			inner.append(at + turn * Vector3(c.x * w * 0.18, c.y * w * 0.18, h * 0.41))
		kit.quad(inner[0], inner[1], inner[2], inner[3], GREEN, at, "glow")
	for i in 4:
		kit._beam(apex, base[i], w * 0.035, TRIM)
		kit._beam(base[i], base[(i + 1) % 4], w * 0.07, SEAM, "glow")


## {mesh, stern}: a single pyramid (0), or the locked ships (1 and 2).
static func ship(size: int) -> Dictionary:
	if not _ships.has(size):
		var kit := Kit.new()
		var layers: int = LAYERS[size]
		var w: float = WIDE[size]
		var h: float = LENGTH[size] / (0.82 * (layers - 1) + 1.0)
		for k in range(1, layers + 1):
			for i in k:
				for j in k:
					var at := Vector3((i - (k - 1) / 2.0) * w, (j - (k - 1) / 2.0) * w, (k - 1 - (layers - 1) / 2.0) * h * 0.82 + h * 0.1)
					_pyramid(kit, at, w * 0.96, h, k == layers)
		var node: Node3D = kit.assemble([])
		var mesh := ArrayMesh.new()
		for mi: MeshInstance3D in node.get_children():
			var st := SurfaceTool.new()
			st.append_from(mi.mesh, 0, Transform3D.IDENTITY)
			st.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mi.material_override)
		node.free()
		_ships[size] = {"mesh": mesh, "stern": LENGTH[size] / 2.0}
	return _ships[size]


## A ship for the fight, with the nodes the view looks for on any ship.
static func node(size: int) -> Node3D:
	var out := Node3D.new()
	var baked := ship(size)
	var model := MeshInstance3D.new()
	model.mesh = baked.mesh
	out.add_child(model)
	var glow := Node3D.new()
	glow.name = "Drive"
	glow.position.z = baked.stern
	Glow.add(glow, Color(0.67, 1.0, 0.35, 0.75), [11.0, 70.0, 130.0][size])
	if size > 0:
		out.add_child(glow)
	else:
		for flame in ["Flame-2", "Flame2"]:
			var f := Node3D.new()
			f.name = flame
			model.add_child(f)
		model.get_node("Flame2").add_child(glow)
		glow.position.z = baked.stern
		Trail.add(glow, Color(0.55, 0.95, 0.3), 1.4, 45.0)
	return out


## Where a locked ship's guns sit: turrets over its faces, then the stern, then a side.
static func mounts(size: int, turrets: int) -> Array:
	var long: float = LENGTH[size]
	var half: float = WIDE[size] * LAYERS[size] / 2.0
	var out: Array = []
	for i in turrets:
		var z := lerpf(-0.15, 0.38, float(i / 4) / maxf((turrets - 1) / 4, 1.0)) * long
		var reach := half * clampf(z / long + 0.55, 0.15, 1.0)
		var way: Vector3 = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT][i % 4]
		out.append(way * reach + Vector3(0, 0, z))
	out.append(Vector3(0, 0, long * 0.46))
	out.append(Vector3(half * 0.5, 0, 0))
	return out


## The nest: a hive asleep, pyramids of pyramids round a dim heart, with the old
## warning beacons blinking round it. The relic sits out in front.
static func nest() -> Node3D:
	var out := Node3D.new()
	var big := ship(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for row: Array in [[Vector3(0, 0, 0), 2.6], [Vector3(-620, 140, -260), 1.2], [Vector3(580, -190, -420), 1.5],
			[Vector3(330, 300, -700), 0.8], [Vector3(-400, -280, -600), 0.7]]:
		var mi := MeshInstance3D.new()
		mi.mesh = big.mesh
		# Standing on their bases, points to every side.
		var up := Basis(Vector3.RIGHT, PI / 2.0)
		mi.transform = Transform3D(up.scaled(Vector3.ONE * float(row[1])), row[0])
		out.add_child(mi)
		var under := MeshInstance3D.new()
		under.mesh = big.mesh
		under.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * float(row[1]) * 0.6), (row[0] as Vector3) + Vector3(0, -250, 0) * float(row[1]))
		out.add_child(under)
		Glow.add(out, Color(0.4, 0.8, 0.25, 0.3), 320.0 * float(row[1]), (row[0] as Vector3) + Vector3(0, -80, 0) * float(row[1]))
	var kit := MeshKit.new()
	for i in 10:
		var at := Vector3(cos(TAU * i / 10.0) * 900.0, rng.randf_range(-90, 90), sin(TAU * i / 10.0) * 900.0 + 300.0)
		kit.box(at, Vector3(8, 26, 8), Color("#8a8f9c"))
		Glow.add(out, Color(1.0, 0.25, 0.15, 0.9), 45.0, at + Vector3(0, 20, 0))
	kit.add_to(out, MeshKit.material())
	var relic := MeshInstance3D.new()
	relic.name = "Relic"
	relic.mesh = ship(0).mesh
	relic.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3.ONE * 0.7), Vector3(0, 0, RELIC_OUT))
	Glow.add(out, Color(0.8, 1.0, 0.5, 0.9), 40.0, Vector3(0, 0, RELIC_OUT))
	out.add_child(relic)
	return out


const RELIC_OUT := 700.0     ## how far in front of the hive it drifts


## A hive in a taken system: a shell of pyramid towers about an open, burning heart.
## The middle is the model's origin, and there is room to fly in.
static func hive() -> Node3D:
	var out := Node3D.new()
	var big := ship(2)
	var small := ship(1)
	# Six great towers, points inward, and twice as many lesser ones between them.
	var ways: Array = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	for i in ways.size():
		_tower(out, big.mesh, ways[i], 480.0, 1.3 if i < 2 else 1.0)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for way: Vector3 in [Vector3(x, y, 0), Vector3(x, 0, y), Vector3(0, x, y)]:
				_tower(out, small.mesh, way.normalized(), 420.0, 1.1)
	var core := MeshInstance3D.new()
	core.mesh = ship(0).mesh
	core.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3.ONE * 3.0), Vector3(0, 10, 0))
	out.add_child(core)
	var under := MeshInstance3D.new()
	under.mesh = ship(0).mesh
	under.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * 3.0), Vector3(0, -10, 0))
	out.add_child(under)
	Glow.add(out, Color(0.75, 1.0, 0.35, 0.95), 90.0)
	Glow.add(out, Color(0.4, 0.8, 0.25, 0.35), 420.0)
	return out


static func _tower(out: Node3D, mesh: Mesh, way: Vector3, far: float, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var up := Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT
	# Apex is towards -Z: looking at the middle turns it inward.
	mi.transform = Transform3D(Basis.looking_at(-way, up).scaled(Vector3.ONE * size), way * far)
	out.add_child(mi)


## What is left of a ship the Tharn got: pieces with three clean edges.
static func wreck(number: int) -> Node3D:
	var out := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var kit := Kit.new()
	# Lit on all sides, so that it reads whichever way the sun is.
	kit.sunlit = false
	var hull := Color("#c4c9d6")
	for i in 34:
		var at := Vector3(rng.randfn(0, 1.0), rng.randfn(0, 0.5), rng.randfn(0, 1.4)) * (14.0 if i < 12 else 44.0)
		var size := rng.randf_range(18.0, 34.0) if i < 12 else rng.randf_range(4.0, 11.0)
		var turn := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		var a := at + turn * Vector3(0, size, 0)
		var b := at + turn * Vector3(-size * 0.87, -size * 0.5, 0)
		var c := at + turn * Vector3(size * 0.87, -size * 0.5, 0)
		var d := at + turn * Vector3(0, 0, size * 0.3)
		var tint := hull.darkened(rng.randf() * 0.45)
		kit.tri(a, b, c, tint, d)
		kit.tri(a, b, d, tint.darkened(0.2), c)
		kit.tri(b, c, d, tint.darkened(0.3), a)
		kit.tri(c, a, d, tint.darkened(0.1), b)
		if i % 3 == 0:
			kit._beam(a, b, 1.2, Color("#ff8a30"), "glow")
	var pieces: Node3D = kit.assemble([])
	out.add_child(pieces)
	Glow.add(out, Color(1.0, 0.3, 0.2, 0.9), 26.0, Vector3(0, 40, 0))
	Glow.add(out, Color(1.0, 0.55, 0.2, 0.35), 110.0)
	return out
