## The designed ships as game meshes: each is built once and shared by every ship
## that looks like it. All fly towards -Z.
class_name Designs
extends RefCounted

const FACTIONS := ["mandate", "meridian", "clans", "choir", "verdant"]
## Places in each faction's MODELS list.
const SMALL := 0
const MEDIUM := 2
const LARGE := 4
const CAPITAL := 6
const STATION := 8
const ROCK_OUTPOST := 10
const MOON_OUTPOST := 11
const MINER := 13

## Station traffic: shuttle, fighter, freighter, hauler. Sized to fit a landing pad.
const TRAFFIC := [SMALL + 1, SMALL, MEDIUM, MEDIUM + 1]
const LENGTHS := [18.0, 22.0, 34.0, 38.0]

static var _kits := {}
static var _ships := {}


static func kit(faction: int) -> GDScript:
	if not _kits.has(faction):
		_kits[faction] = load("res://scripts/models/%s.gd" % FACTIONS[faction])
	return _kits[faction]


## Which model a shipyard hull wears. The miner came after the stations.
static func hull_model(hull: int) -> int:
	return MINER if hull == Shipyard.MINER else hull


## A faction's model, as designed, one unit a metre.
static func model(faction: int, index: int) -> Node3D:
	var build: RefCounted = kit(faction).new()
	build.rng.seed = 11
	return build.call(kit(faction).MODELS[index])


## {mesh, stern}: one ship squeezed into a single mesh of a given length.
static func ship(faction: int, index: int, length: float) -> Dictionary:
	var key := "%d/%d/%d" % [faction, index, roundi(length)]
	if not _ships.has(key):
		_ships[key] = _bake(model(faction, index), length)
	return _ships[key]


## The two fighters drawn first, which independent pilots fly.
static func fighter(heavy: bool) -> Dictionary:
	var key := "heavy" if heavy else "starter"
	if not _ships.has(key):
		var script := preload("res://scripts/models/heavy_fighter.gd") if heavy else preload("res://scripts/models/starter_fighter.gd")
		_ships[key] = _bake(script.new().build(), 26.0 if heavy else 18.0)
	return _ships[key]


## One station traffic ship. A few callers are independents in their own fighters.
static func caller(faction: int, kind: int, number: int, miner := false) -> Dictionary:
	if miner:
		return ship(faction, MINER, LENGTHS[2])
	if kind == 0 and number % 11 == 4:
		return fighter(false)
	if kind == 1 and number % 11 == 5:
		return fighter(true)
	return ship(faction, TRAFFIC[kind], LENGTHS[kind])


static func _bake(node: Node3D, length: float) -> Dictionary:
	var parts := []
	var box := AABB()
	for child in node.get_children():
		var mi := child as MeshInstance3D
		if mi != null and mi.mesh is ArrayMesh:
			box = mi.mesh.get_aabb() if parts.is_empty() else box.merge(mi.mesh.get_aabb())
			parts.append(mi)
	var scale := length / box.size.z
	var xf := Transform3D(Basis.from_scale(Vector3.ONE * scale), -box.get_center() * scale)
	var mesh := ArrayMesh.new()
	for mi: MeshInstance3D in parts:
		var st := SurfaceTool.new()
		st.append_from(mi.mesh, 0, xf)
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mi.material_override)
	node.free()
	return {"mesh": mesh, "stern": length / 2.0}

static var _mounts := {}


## Where a big ship's turrets, its engines and its hangar sit, found on the hull as
## drawn: `turrets` places along the deck and the keel, then the stern, then the
## belly. Nose towards -Z, from the middle of the ship.
static func mounts(faction: int, size: int, length: float, turrets: int) -> Array:
	var key := "%d/%d" % [faction, size]
	if not _mounts.has(key):
		var baked := ship(faction, LARGE if size == 1 else CAPITAL, length)
		var points := PackedVector3Array()
		for i in baked.mesh.get_surface_count():
			points.append_array(baked.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		var out: Array = []
		for i in turrets:
			var top := i % 2 == 0
			var z := lerpf(-0.32, 0.3, float(i / 2) / maxf(turrets / 2 - 1, 1.0)) * length
			var y := 0.0
			for v in points:
				if absf(v.z - z) < length * 0.08 and absf(v.x) < length * 0.08:
					y = maxf(y, v.y) if top else minf(y, v.y)
			out.append(Vector3(0, y, z))
		out.append(Vector3(0, 0, length * 0.46))
		var belly := 0.0
		for v in points:
			if absf(v.z) < length * 0.1 and absf(v.x) > length * 0.03:
				belly = maxf(belly, v.x)
		out.append(Vector3(belly, 0, 0))
		_mounts[key] = out
	return _mounts[key]


static var _halves := {}


## The two ends of a big ship that has broken apart.
static func halves(faction: int, size: int, length: float) -> Array:
	var key := "%d/%d" % [faction, size]
	if not _halves.has(key):
		var whole: ArrayMesh = ship(faction, LARGE if size == 1 else CAPITAL, length).mesh
		var out := [ArrayMesh.new(), ArrayMesh.new()]
		for i in whole.get_surface_count():
			var arrays := whole.surface_get_arrays(i)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var list: PackedInt32Array = index if index != null and not index.is_empty() else PackedInt32Array(range(verts.size()))
			var picked := [PackedInt32Array(), PackedInt32Array()]
			for t in range(0, list.size() - 2, 3):
				var z := (verts[list[t]].z + verts[list[t + 1]].z + verts[list[t + 2]].z) / 3.0
				# A ragged break.
				var cut := sin(verts[list[t]].x * 0.4) * length * 0.04
				picked[0 if z < cut else 1].append_array(PackedInt32Array([list[t], list[t + 1], list[t + 2]]))
			for half in 2:
				if picked[half].is_empty():
					continue
				var part := arrays.duplicate()
				part[Mesh.ARRAY_INDEX] = picked[half]
				out[half].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
				out[half].surface_set_material(out[half].get_surface_count() - 1, whole.surface_get_material(i))
		_halves[key] = out
	return _halves[key]
