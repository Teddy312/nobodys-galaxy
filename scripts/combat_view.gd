## Puts the fight into the 3D world: pirate ships, shots, missiles and explosions.
class_name CombatView
extends Node3D

var _ships := {}                ## Combat.Pirate -> Node3D
var _shots: Array[MeshInstance3D] = []
var _bits: Array = []           ## explosion pieces: [mesh, velocity, life, full life]
var _mine := _flat(Color("#8ff0ff"))
var _theirs := _flat(Color("#ff7a30"))
var _missile := _flat(Color("#ffffff"))
var _spark := _flat(Color("#ffd070"))
var _bolt := BoxMesh.new()
var _cube := BoxMesh.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_bolt.size = Vector3(0.7, 0.7, 9.0)
	_cube.size = Vector3.ONE


static func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


static func _lit(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


func _part(mesh: Mesh, material: Material, parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	parent.add_child(mi)
	return mi


## A small, mean, low-poly raider, nose towards -Z, about 16 wide.
func _build_ship() -> Node3D:
	var ship := Node3D.new()
	var model := Node3D.new()
	model.scale = Vector3.ONE * 1.4
	ship.add_child(model)
	var hull := _lit(Color("#d06a44"))
	var dark := _lit(Color("#7c8296"))
	var body := PrismMesh.new()
	body.size = Vector3(5, 14, 3)
	_part(body, hull, model).rotation.x = -PI / 2.0
	var wing := BoxMesh.new()
	wing.size = Vector3(16, 0.8, 4)
	_part(wing, dark, model, Vector3(0, 0, 3))
	var gun := BoxMesh.new()
	gun.size = Vector3(1, 1, 8)
	for x in [-7.5, 7.5]:
		_part(gun, hull, model, Vector3(x, 0, 1))
	var fin := BoxMesh.new()
	fin.size = Vector3(0.6, 5, 3)
	_part(fin, hull, model, Vector3(0, 2.5, 5))
	var glow := BoxMesh.new()
	glow.size = Vector3(2.4, 1.6, 1.0)
	var flame := _flat(Color("#ffb340"))
	for x in [-2.0, 2.0]:
		_part(glow, flame, model, Vector3(x, 0, 7.4)).name = "Flame%d" % int(x)
	add_child(ship)
	return ship


func _burst(at: Vector3, count: int, speed: float, size: float, life: float) -> void:
	for i in count:
		var mi := _part(_cube, _spark if i % 3 else _theirs, self, at)
		mi.scale = Vector3.ONE * size * _rng.randf_range(0.5, 1.5)
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		_bits.append([mi, dir * speed * _rng.randf_range(0.3, 1.0), life, life])


func advance(combat: Combat, delta: float) -> void:
	for event in combat.events:
		match event[0]:
			"spark":
				_burst(event[1], 3, 14.0, 0.7, 0.25)
			"blast":
				_burst(event[1], 12, 30.0, 1.5, 0.5)
			"boom":
				_burst(event[1], 40, 45.0, 2.6, 1.3)

	for p in _ships.keys():
		if not combat.pirates.has(p):
			_ships[p].queue_free()
			_ships.erase(p)
	for p in combat.pirates:
		if not _ships.has(p):
			_ships[p] = _build_ship()
		var ship: Node3D = _ships[p]
		var up := Vector3.UP if absf(p.forward.y) < 0.99 else Vector3.RIGHT
		ship.transform = Transform3D(Basis.looking_at(p.forward, up), p.position)
		for flame in ["Flame-2", "Flame2"]:
			ship.get_child(0).get_node(flame).visible = p.parts["ENGINES"] > 0.0

	var bolts := []
	for s in combat.shots:
		bolts.append([s.position, s.velocity, _mine if s.mine else _theirs, 1.0])
	for m in combat.missiles:
		bolts.append([m.position, m.velocity, _missile, 1.8])
		_burst(m.position, 1, 2.0, 0.8, 0.4)
	while _shots.size() < bolts.size():
		_shots.append(_part(_bolt, _mine, self))
	for i in _shots.size():
		var mi := _shots[i]
		mi.visible = i < bolts.size()
		if mi.visible:
			var dir: Vector3 = bolts[i][1].normalized()
			var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
			mi.transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3.ONE * bolts[i][3]), bolts[i][0])
			mi.material_override = bolts[i][2]

	var alive := []
	for bit in _bits:
		bit[2] -= delta
		if bit[2] <= 0.0:
			bit[0].queue_free()
			continue
		bit[0].position += bit[1] * delta
		bit[0].scale *= exp(-delta / bit[3])
		alive.append(bit)
	_bits = alive
