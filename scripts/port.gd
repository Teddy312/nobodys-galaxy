## One design of station, hub or outpost: what it looks like, where its way in and
## pads are, and what is solid. Built once and shared by every place that uses it.
##
## A station or hub is measured from the middle of its entrance with +Z leading
## inside; an outpost from the middle of its landing deck.
class_name Port
extends RefCounted

const Drum := preload("res://scripts/models/hub_hangar.gd")
const FirstHub := preload("res://scripts/models/hub_station.gd")
## The station types with a part of their own to play. A variant from TYPED up is one.
const TYPES := ["refinery", "factory", "shipyard", "wharf", "equipment_dock", "trading", "defence"]
const TYPED := 2

enum Kind { STATION, HUB, OUTPOST }

const STATION_SCALE := 1.5           ## room behind the door for the hangar
const HALL_HALF := 170.0             ## half width of a station's hangar
const FLOOR := -60.0
const CEILING := 90.0
const HALL_END := 690.0
const PAD_COLUMNS := [-120.0, -62.0, 62.0, 120.0]
const PAD_ROWS := [180.0, 255.0, 330.0, 405.0, 480.0, 555.0, 630.0]
## A hub's drum, as its model has it: the door is this far in front of the middle.
const HUB_DOOR := 2300.0
const HUB_TUNNEL := Drum.FRONT + HUB_DOOR
const HUB_END := Drum.BACK + HUB_DOOR
const WHEEL_MARGIN := 3.0
const OUTPOST_SIZE := 320.0          ## the longest side of an outpost beside its deck
const OUTPOST_TOP := 90.0            ## how high above the deck it stands
const OUTPOST_GAP := 60.0            ## from the deck's middle to the outpost's face

static var _cache := {}

var kind := Kind.STATION
var faction := -1                    ## -1 is the first hub, which is nobody's
var door := Vector2(48, 24)          ## half width and height of the entrance
var tunnel := 90.0
var bounds := AABB(Vector3(-200, -150, 0), Vector3(400, 300, 700))
var face := Vector2(105, 51)         ## the designed doorway, for the name over it

var _template: Node3D
var _tris := PackedVector3Array()    ## everything solid, three corners each
var _grid := {}
var _wheel_tris := PackedVector3Array()  ## a hub's rings, which turn
var _wheel_grid := {}
var _cell := 40.0


## The station, hub or outpost of a faction. "variant" picks between its two designs.
static func of(kind: Kind, faction: int, variant := 0) -> Port:
	var key := "%d/%d/%d" % [kind, faction, variant]
	if not _cache.has(key):
		var port := Port.new()
		port.kind = kind
		port.faction = faction
		port._build(variant)
		_cache[key] = port
	return _cache[key]


## A station of one of the TYPES, in a faction's style.
static func typed(faction: int, type: String) -> Port:
	return of(Kind.STATION, faction, TYPED + TYPES.find(type))


## What is kept clear of a station model for the way in and the hall behind a door
## at "at", in the model's own measurements.
static func hangar_cuts(at: Vector3) -> Array:
	var way := Port.new().door + Vector2.ONE
	var deep := Port.new().tunnel
	return [_box(at, STATION_SCALE, -way.x, way.x, -way.y, way.y, -2.5, deep),
		_box(at, STATION_SCALE, -HALL_HALF - 1.0, HALL_HALF + 1.0, FLOOR - 1.0, CEILING + 1.0, deep - 1.0, HALL_END + 1.0)]


## What a place looks like when nothing has said.
static func usual(outpost: bool) -> Port:
	return of(Kind.OUTPOST, Faction.Culture.CLANS) if outpost else of(Kind.STATION, Faction.Culture.COMBINE)


func hub() -> bool:
	return kind == Kind.HUB


## A fresh copy to put in the world. The meshes are shared.
func node() -> Node3D:
	return _template.duplicate()


func _build(variant: int) -> void:
	_template = Node3D.new()
	if kind == Kind.OUTPOST:
		_build_outpost(variant)
		return
	if kind == Kind.STATION and variant >= TYPED:
		_build_typed(TYPES[variant - TYPED])
		return
	if hub():
		door = FirstHub.MOUTH
		tunnel = HUB_TUNNEL
	var scale := 1.0 if hub() else STATION_SCALE
	var build: RefCounted
	var name := ""
	if faction < 0:
		build = FirstHub.new()
		build.hangar = false
	else:
		build = Designs.kit(faction).new()
		build.rng.seed = 11
		build.open = door / scale
		name = build.HUB if hub() else build.MODELS[Designs.STATION + variant]
	# The way in is at a different spot on each design: find it, then cut it open.
	var at := Vector3(0, 0, -HUB_DOOR) if hub() else _door_of(faction, name)
	var wide := door + Vector2.ONE
	# The Verdant hub's gate stands a little out in front of where its door is.
	var out := -40.0 if hub() else -2.5
	build.cuts = [_box(at, scale, -wide.x, wide.x, -wide.y, wide.y, out, tunnel)]
	if hub():
		# Inside the drum, only the drum.
		build.cuts.append(_box(at, scale, -230, 230, -230, 230, tunnel - 1.0, HUB_END))
	else:
		build.cuts.append(_box(at, scale, -HALL_HALF - 1.0, HALL_HALF + 1.0, FLOOR - 1.0, CEILING + 1.0, tunnel - 1.0, HALL_END + 1.0))
	var model: Node3D = build.build() if faction < 0 else build.call(name)
	model.name = "Model"
	model.scale = Vector3.ONE * scale
	model.position = -at * scale
	_template.add_child(model)
	bounds = model.transform * _bounds_of(model)
	face = _face_of(faction, name) * scale
	_collect(model, model.transform)
	_cell = 80.0 if hub() else 40.0
	if not hub():
		_wall_in_hangar()
	_batch(_template)


## One of the station types: its parts and any ships in its berths, as one model.
func _build_typed(type: String) -> void:
	# Loaded late: the layouts know about this file.
	var layouts: GDScript = load("res://scripts/models/stations/layouts.gd")
	var build: RefCounted = load("res://scripts/models/stations/%s.gd" % Designs.FACTIONS[faction]).new()
	build.set_meta("game", true)
	if build.get("kind") != null:
		build.kind = type
	var model: Node3D = layouts.build(build, type)
	var at: Vector3 = build.get_meta("door")
	model.name = "Model"
	model.scale = Vector3.ONE * STATION_SCALE
	model.position = -at * STATION_SCALE
	_template.add_child(model)
	bounds = model.transform * _bounds_of(model)
	face = (build.get_meta("face") as Vector2) * STATION_SCALE
	_collect(model, model.transform)
	_cell = 80.0
	_wall_in_hangar()
	_merge(model)
	_batch(_template)


## Every surface of one sort in one mesh: a berth full of ships costs a phone no
## more draw calls than an empty one.
static func _merge(model: Node3D) -> void:
	var tools := {}
	var materials := {}
	var parts: Array = []
	var glows: Array = []
	_gather(model, Transform3D.IDENTITY, parts, glows)
	for part: Array in parts:
		var mi: MeshInstance3D = part[0]
		var material := mi.material_override
		var key := "plain"
		if material is ShaderMaterial:
			key = "hull %s %s" % [material.get_shader_parameter("panel") != null, material.get_shader_parameter("glint")]
		elif material is StandardMaterial3D:
			key = "flat %s" % [material.albedo_texture != null]
		if not tools.has(key):
			tools[key] = SurfaceTool.new()
			materials[key] = material
		for i in mi.mesh.get_surface_count():
			tools[key].append_from(mi.mesh, i, part[1])
	for glow: Array in glows:
		var mi: MeshInstance3D = glow[0]
		mi.get_parent().remove_child(mi)
		mi.transform = glow[1]
		model.add_child(mi)
	for part: Array in parts:
		(part[0] as Node).free()
	# The ships' own nodes are left empty.
	for child in model.get_children():
		if not child is MeshInstance3D:
			child.free()
	for key: String in tools:
		var whole := MeshInstance3D.new()
		whole.mesh = tools[key].commit()
		whole.material_override = materials[key]
		model.add_child(whole)


static func _gather(node: Node3D, xf: Transform3D, parts: Array, glows: Array) -> void:
	for child in node.get_children():
		var t: Transform3D = xf * (child as Node3D).transform
		var mi := child as MeshInstance3D
		if mi != null and mi.mesh is ArrayMesh:
			parts.append([mi, t])
		elif mi != null and mi.mesh is QuadMesh:
			glows.append([mi, t])
		_gather(child, t, parts, glows)


## The hangar's walls can stick out of a small station's hull, so they are solid
## from outside too. Indoors, held() keeps ships off them.
func _wall_in_hangar() -> void:
	var low := Vector3(-HALL_HALF, FLOOR, tunnel)
	var high := Vector3(HALL_HALF, CEILING, HALL_END)
	# The four sides and the far end.
	for face: Array in [[0, low.x], [0, high.x], [1, low.y], [1, high.y], [2, high.z]]:
		var axis: int = face[0]
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var corners := []
		for pick: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var at := Vector3.ZERO
			at[axis] = face[1]
			at[u] = high[u] if pick.x else low[u]
			at[v] = high[v] if pick.y else low[v]
			corners.append(at)
		_tris.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
	# The front, round the way in.
	for part: Array in [[Vector2(low.x, door.y), Vector2(high.x, high.y)], [Vector2(low.x, low.y), Vector2(high.x, -door.y)],
			[Vector2(low.x, -door.y), Vector2(-door.x, door.y)], [Vector2(door.x, -door.y), Vector2(high.x, door.y)]]:
		var a: Vector2 = part[0]
		var b: Vector2 = part[1]
		var p := [Vector3(a.x, a.y, tunnel), Vector3(b.x, a.y, tunnel), Vector3(b.x, b.y, tunnel), Vector3(a.x, b.y, tunnel)]
		_tris.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])


## The outpost stands off the landing deck with its door towards whoever lands.
func _build_outpost(variant: int) -> void:
	var build: RefCounted = Designs.kit(faction).new()
	build.rng.seed = 11
	var model: Node3D = build.call(build.MODELS[Designs.ROCK_OUTPOST + variant])
	model.name = "Model"
	var box := _bounds_of(model)
	var scale := minf(OUTPOST_SIZE / box.get_longest_axis_size(), 1.0)
	model.scale = Vector3.ONE * scale
	model.rotation.y = PI
	model.position = Vector3(box.get_center().x * scale, OUTPOST_TOP - box.end.y * scale, -OUTPOST_GAP + box.position.z * scale)
	_template.add_child(model)
	bounds = model.transform * box
	_collect(model, model.transform)
	_cell = 20.0
	_batch(_template)


static func _box(at: Vector3, scale: float, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> AABB:
	var low := at + Vector3(x0, y0, z0) / scale
	return AABB(low, at + Vector3(x1, y1, z1) / scale - low)


## Where each station design has its door.
static func _door_of(faction: int, name: String) -> Vector3:
	return {"bastion": Vector3(0, 0, -320), "tollhouse": Vector3(0, 0, -300), "exchange": Vector3(0, 0, -440),
		"service_depot": Vector3(0, 0, -80), "swap_meet": Vector3(0, 0, -300), "breaker_yard": Vector3(0, -250, -450),
		"node": Vector3(0, 0, -331), "chorus": Vector3(0, 0, -461), "lily": Vector3(0, 0, -331),
		"greenhouse": Vector3(0, 0, -291)}[name]


static func _face_of(faction: int, name: String) -> Vector2:
	if faction < 0 or name == Designs.kit(faction).HUB:
		return Vector2(190, 85)
	return {"bastion": Vector2(70, 34), "tollhouse": Vector2(76, 36), "exchange": Vector2(62, 28),
		"service_depot": Vector2(42, 22), "swap_meet": Vector2(60, 28), "breaker_yard": Vector2(40, 20),
		"node": Vector2(62, 30), "chorus": Vector2(70, 32), "lily": Vector2(66, 32), "greenhouse": Vector2(62, 30)}.get(name, Vector2(60, 30))


static func _bounds_of(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh is ArrayMesh:
			var xf := Transform3D.IDENTITY
			var up: Node3D = mi
			while up != model:
				xf = up.transform * xf
				up = up.get_parent()
			box = xf * mi.mesh.get_aabb() if first else box.merge(xf * mi.mesh.get_aabb())
			first = false
	return box


## Gathers every triangle of a model, as placed.
func _collect(node: Node3D, xf: Transform3D, turning := false) -> void:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0:
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if turning:
			_wheel_tris.append_array(xf * verts)
		else:
			_tris.append_array(xf * verts)
	for child in node.get_children():
		if child is Node3D:
			_collect(child, xf * (child as Node3D).transform, turning or child.name == "Wheel")


## Every lamp's glow of one colour in one draw call: a phone cannot afford hundreds.
static func _batch(node: Node3D) -> void:
	var groups := {}
	for child in node.get_children():
		var mi := child as MeshInstance3D
		if mi != null and mi.mesh is QuadMesh:
			groups.get_or_add(mi.material_override, []).append(mi)
		elif child is Node3D:
			_batch(child)
	for material: Material in groups:
		var glows: Array = groups[material]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = (glows[0] as MeshInstance3D).mesh
		many.instance_count = glows.size()
		for i in glows.size():
			many.set_instance_transform(i, (glows[i] as MeshInstance3D).transform)
			glows[i].free()
		var view := MultiMeshInstance3D.new()
		view.multimesh = many
		view.material_override = material
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(view)


# ------------------------------------------------------------------ solid parts

## Sorts the triangles into cells now, so it does not stall the first time anyone
## comes close.
func ready_solid() -> void:
	if _grid.is_empty():
		_sort(_tris, _grid)
		_sort(_wheel_tris, _wheel_grid)


func _sort(tris: PackedVector3Array, grid: Dictionary) -> void:
	for i in range(0, tris.size(), 3):
		var low := tris[i].min(tris[i + 1]).min(tris[i + 2])
		var high := tris[i].max(tris[i + 1]).max(tris[i + 2])
		var a := Vector3i((low / _cell).floor())
		var b := Vector3i((high / _cell).floor())
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for z in range(a.z, b.z + 1):
					var key := Vector3i(x, y, z)
					if not grid.has(key):
						grid[key] = PackedInt32Array()
					grid[key].append(i)


## How far a ship of radius "reach" at "at" has to move to be clear, or zero.
## "turned" is how far round a hub's rings are.
func push(at: Vector3, reach: float, turned := 0.0) -> Vector3:
	ready_solid()
	var moved := at + _push_out(_tris, _grid, at, reach)
	if not _wheel_tris.is_empty():
		var turn := Basis(Vector3.BACK, turned)
		var local := turn.inverse() * moved
		# A little extra room, as a ring can close on a ship from its side.
		moved += turn * _push_out(_wheel_tris, _wheel_grid, local, reach + WHEEL_MARGIN)
	return moved - at


func _push_out(tris: PackedVector3Array, grid: Dictionary, at: Vector3, reach: float) -> Vector3:
	var moved := at
	var a := Vector3i(((at - Vector3.ONE * reach) / _cell).floor())
	var b := Vector3i(((at + Vector3.ONE * reach) / _cell).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				for i: int in grid.get(Vector3i(x, y, z), PackedInt32Array()):
					var close := closest(moved, tris[i], tris[i + 1], tris[i + 2])
					var off := moved - close
					var far := off.length()
					if far < reach and far > 0.001:
						moved += off / far * (reach - far)
	return moved - at


## The point of a triangle nearest to p.
static func closest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and d4 - d3 >= 0.0 and d5 - d6 >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var whole := va + vb + vc
	if absf(whole) < 0.000001:
		return a
	return a + ab * (vb / whole) + ac * (vc / whole)


# ------------------------------------------------------------------ the hangar

func pad_count() -> int:
	return Drum.FACES * Drum.PAD_Z.size() if hub() else PAD_COLUMNS.size() * PAD_ROWS.size()


## Which way is up for something standing on a pad.
func pad_up(i: int) -> Vector3:
	if not hub():
		return Vector3.UP
	var a := -PI / 2.0 + TAU * (i % Drum.FACES) / Drum.FACES
	return -Vector3(cos(a), sin(a), 0)


## The floor in the middle of a pad. A hub's pads are given before the drum's turn.
func pad_at(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var row := i / (Drum.FACES if hub() else PAD_COLUMNS.size())
	if hub():
		return pad_up(i) * -Drum.RADIUS + Vector3(0, 0, Drum.PAD_Z[row] + HUB_DOOR)
	return Vector3(PAD_COLUMNS[i % PAD_COLUMNS.size()], FLOOR, PAD_ROWS[row])


## Whether a point is in the way in or the hangar.
func within(local: Vector3) -> bool:
	if local.z >= 0.0 and local.z <= tunnel and absf(local.x) <= door.x and absf(local.y) <= door.y:
		return true
	if local.z <= tunnel:
		return false
	if hub():
		return local.z < HUB_END and _from_floor(local) > 0.0
	return local.z < HALL_END and absf(local.x) < HALL_HALF and local.y > FLOOR and local.y < CEILING


## How far inside the drum's nearest floor strip a point is.
func _from_floor(local: Vector3) -> float:
	var least := INF
	for k in Drum.FACES:
		least = minf(least, Drum.RADIUS + local.dot(pad_up(k)))
	return least


## The nearest place a ship of this size can be without leaving the hangar.
func held(local: Vector3, size: float) -> Vector3:
	var way := door - Vector2.ONE * size
	var spaces := [AABB(Vector3(-way.x, -way.y, -20), Vector3(way.x * 2, way.y * 2, tunnel + 40))]
	var best: Vector3 = local.clamp(spaces[0].position, spaces[0].end)
	var other := local
	if hub():
		other.z = clampf(local.z, tunnel + size, HUB_END - size - 8.0)
		for k in Drum.FACES:
			var over := size - (Drum.RADIUS + other.dot(pad_up(k)))
			if over > 0.0:
				other += pad_up(k) * over
	else:
		# The galleries on the side walls take a little room.
		var half := HALL_HALF - 8.0
		other = local.clamp(Vector3(-half, FLOOR + size, tunnel + size), Vector3(half, CEILING - 8.0, HALL_END - 8.0))
	return other if other.distance_to(local) < best.distance_to(local) else best
