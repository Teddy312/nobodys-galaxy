## The rocks of a planet's ring around the ship: a thin sheet in the ring's own plane.
## The sheet is one square patch of rocks laid out again and again round the ship, so
## only the patches move, and how many rocks show follows the painted ring's bands.
class_name RingRocks
extends Node3D

const TILE := 1500.0     ## metres along one side of a patch
const AROUND := 2        ## patches laid each way from the ship's own
const NEARBY := 260      ## rocks in each of the patches close by
const BEYOND := 50       ## and only the biggest of them further off
const THICK := 14.0      ## how far rocks usually stray from the middle of the sheet
const SHAPES := 3

var _rocks: Array[PackedVector3Array] = []   ## per shape: across, height, along
var _sizes: Array[PackedFloat32Array] = []   ## biggest first
var _near: Array[MultiMesh] = []
var _far: Array[MultiMesh] = []
var _tiles: Array[Node3D] = []
var _skin := StandardMaterial3D.new()
var _shown := 0.0


func _ready() -> void:
	_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_skin.vertex_color_use_as_albedo = true
	_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for shape in SHAPES:
		var mesh := Belt.rock(shape + 6, Color(0.82, 0.82, 0.82), 9, 6)
		mesh.surface_set_material(0, _skin)
		var sizes := PackedFloat32Array()
		for i in NEARBY:
			sizes.append(1.5 + pow(rng.randf(), 5.0) * 24.0)
		sizes.sort()
		sizes.reverse()
		var rocks := PackedVector3Array()
		var near := _multimesh(mesh, NEARBY)
		var far := _multimesh(mesh, BEYOND)
		for i in NEARBY:
			var at := Vector3(rng.randf() * TILE, rng.randfn() * THICK, rng.randf() * TILE)
			rocks.append(at)
			var placed := Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
				.scaled(Vector3.ONE * sizes[i]), at)
			near.set_instance_transform(i, placed)
			if i < BEYOND:
				far.set_instance_transform(i, placed)
		_rocks.append(rocks)
		_sizes.append(sizes)
		_near.append(near)
		_far.append(far)
	for x in range(-AROUND, AROUND + 1):
		for z in range(-AROUND, AROUND + 1):
			var tile := Node3D.new()
			tile.set_meta("step", Vector2i(x, z))
			for shape in SHAPES:
				var view := MultiMeshInstance3D.new()
				view.multimesh = _near[shape] if maxi(absi(x), absi(z)) <= 1 else _far[shape]
				tile.add_child(view)
			add_child(tile)
			_tiles.append(tile)
	visible = false


func _multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = count
	return group


## `ring` is what StarSystem.ring_at() found round the ship, or empty. `thick` is how
## full the ring is there, 0 to 1. Returns the rock the ship has run into as
## [middle, reach], or nothing.
func show_around(ship: Vector3, ring: Dictionary, thick: float, tint: Color) -> Array:
	visible = not ring.is_empty() and thick > 0.02
	var struck := []
	if not visible:
		return struck
	_skin.albedo_color = tint
	if not is_equal_approx(thick, _shown):
		_shown = thick
		for shape in SHAPES:
			_near[shape].visible_instance_count = roundi(NEARBY * thick)
			_far[shape].visible_instance_count = roundi(BEYOND * thick)
	var a: Vector3 = ring.a
	var b: Vector3 = ring.b
	var up: Vector3 = ring.up
	var frame := Basis(a, up, b)
	var across: float = fposmod(ring.u, TILE)
	var along: float = fposmod(ring.v, TILE)
	var height: float = ring.h
	var corner := ship - a * across - b * along - up * height
	for tile in _tiles:
		var step: Vector2i = tile.get_meta("step")
		tile.transform = Transform3D(frame, corner + a * (step.x * TILE) + b * (step.y * TILE))
	for shape in SHAPES:
		for i in _near[shape].visible_instance_count:
			var at := _rocks[shape][i]
			var off := Vector3(wrapf(at.x - across, -TILE / 2.0, TILE / 2.0), at.y - height,
				wrapf(at.z - along, -TILE / 2.0, TILE / 2.0))
			var reach: float = _sizes[shape][i] * 0.9 + 2.0
			if off.length_squared() < reach * reach:
				struck = [ship + frame * off, reach]
	return struck
