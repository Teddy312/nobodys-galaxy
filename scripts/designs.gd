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

## Station traffic: shuttle, fighter, freighter, hauler. Sized to fit a landing pad.
const TRAFFIC := [SMALL + 1, SMALL, MEDIUM, MEDIUM + 1]
const LENGTHS := [18.0, 22.0, 34.0, 38.0]

static var _kits := {}
static var _ships := {}


static func kit(faction: int) -> GDScript:
	if not _kits.has(faction):
		_kits[faction] = load("res://scripts/models/%s.gd" % FACTIONS[faction])
	return _kits[faction]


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
static func caller(faction: int, kind: int, number: int) -> Dictionary:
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
