## Puts the fight into the 3D world: pirate ships, shots, missiles and explosions.
class_name CombatView
extends Node3D

var _ships := {}                ## Combat.Pirate -> Node3D
var _convoy: MeshInstance3D     ## the hauler met on its run
var _convoy_of: Combat.Pirate
var _shots: Array[MeshInstance3D] = []
var _bits: Array = []           ## explosion pieces: [mesh, velocity, life, full life]
var _flashes: Array = []        ## halos and shock waves: [mesh, start size, end size, life, full life]
var _halos: Array[MeshInstance3D] = []   ## one for each bolt
var _smoke := 0.0
var _ring := TorusMesh.new()
var _shock := _flat(Color("#ffb060"))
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
	_ring.inner_radius = 0.488
	_ring.outer_radius = 0.5
	_ring.rings = 24
	_ring.ring_segments = 4
	_shock.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shock.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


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


## A halo that shrinks or grows away.
func _flash(at: Vector3, color: Color, from: float, to: float, life: float) -> void:
	var mi := Glow.add(self, color, from, at)
	_flashes.append([mi, from, to, life, life])


## A thin ring racing out from an explosion, tipped at random.
func _wave(at: Vector3, size: float, life: float) -> void:
	# Its own material, so it can fade as it spreads.
	var mi := _part(_ring, _shock.duplicate(), self, at)
	mi.rotation = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-3, 3), _rng.randf_range(-1, 1))
	mi.scale = Vector3.ONE * 4.0
	_flashes.append([mi, 4.0, size, life, life])


## A small, mean, low-poly raider, nose towards -Z, about 16 wide.
func _build_ship(patrol := false) -> Node3D:
	var ship := Node3D.new()
	var model := Node3D.new()
	model.scale = Vector3.ONE * 1.4
	ship.add_child(model)
	var hull := _lit(Color("#6fb0ff") if patrol else Color("#d06a44"))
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
		var exhaust := _part(glow, flame, model, Vector3(x, 0, 7.4))
		exhaust.name = "Flame%d" % int(x)
		Glow.add(exhaust, Color(1.0, 0.55, 0.15, 0.9), 7.0, Vector3(0, 0, 1.0))
	add_child(ship)
	return ship


func _burst(at: Vector3, count: int, speed: float, size: float, life: float) -> void:
	for i in count:
		var mi := _part(_cube, _spark if i % 3 else _theirs, self, at)
		mi.scale = Vector3.ONE * size * _rng.randf_range(0.5, 1.5)
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		_bits.append([mi, dir * speed * _rng.randf_range(0.3, 1.0), life, life])


func advance(combat: Combat, delta: float, camera_at := Vector3.ZERO) -> void:
	for event in combat.events:
		match event[0]:
			"spark":
				_burst(event[1], 3, 14.0, 0.7, 0.25)
				_flash(event[1], Color(1.0, 0.75, 0.35, 0.8), 9.0, 2.0, 0.14)
				# A shield still up lights right round the ship.
				if event.size() > 2 and event[2].shield > 0.0:
					_flash(event[2].position, Color(0.3, 0.8, 1.0, 0.45), 30.0, 36.0, 0.16)
			"blast":
				_burst(event[1], 12, 30.0, 1.5, 0.5)
				_flash(event[1], Color(1.0, 0.8, 0.5, 1.0), 40.0, 4.0, 0.35)
			"boom":
				_burst(event[1], 40, 45.0, 2.6, 1.3)
				_flash(event[1], Color(1.0, 1.0, 0.9, 1.0), 50.0, 10.0, 0.25)
				_flash(event[1], Color(1.0, 0.45, 0.1, 0.9), 70.0, 8.0, 0.9)
				_wave(event[1], 80.0, 0.55)

	for p in _ships.keys():
		if not combat.pirates.has(p):
			_ships[p].queue_free()
			_ships.erase(p)
	for p in combat.pirates:
		if not _ships.has(p):
			_ships[p] = _build_ship(p.patrol)
		var ship: Node3D = _ships[p]
		var up := Vector3.UP if absf(p.forward.y) < 0.99 else Vector3.RIGHT
		ship.transform = Transform3D(Basis.looking_at(p.forward, up), p.position)
		for flame in ["Flame-2", "Flame2"]:
			ship.get_child(0).get_node(flame).visible = p.parts["ENGINES"] > 0.0

	if _convoy != null and (combat.convoy != _convoy_of):
		_convoy.queue_free()
		_convoy = null
	if combat.convoy != null and _convoy == null:
		_convoy_of = combat.convoy
		_convoy = MeshInstance3D.new()
		_convoy.mesh = StationView.ship_mesh(3)
		_convoy.material_override = MeshKit.material()
		Glow.add(_convoy, Color(1.0, 0.7, 0.3, 0.7), 12.0, Vector3(0, 0, 10.5))
		add_child(_convoy)
	if _convoy != null:
		var at: Combat.Pirate = combat.convoy
		var up := Vector3.UP if absf(at.forward.y) < 0.99 else Vector3.RIGHT
		_convoy.transform = Transform3D(Basis.looking_at(at.forward, up).scaled_local(Vector3.ONE * StationView.SHIP_SCALE), at.position)

	# Badly hurt ships leave a trail of fire.
	_smoke -= delta
	if _smoke <= 0.0:
		_smoke = 0.07
		for p in combat.pirates:
			if p.health("HULL") < 0.5:
				_burst(p.position - p.forward * 8.0, 1, 6.0, 1.4, 0.8)
				if _rng.randf() < 0.25:
					_flash(p.position, Color(1.0, 0.4, 0.1, 0.8), 12.0, 2.0, 0.25)

	var bolts := []
	for s in combat.shots:
		bolts.append([s.position, s.velocity, _mine if s.mine else _theirs, 1.0])
	for m in combat.missiles:
		bolts.append([m.position, m.velocity, _missile, 1.8])
		_burst(m.position, 1, 2.0, 0.8, 0.4)
	while _shots.size() < bolts.size():
		_shots.append(_part(_bolt, _mine, self))
		_halos.append(Glow.add(self, Color.WHITE, 1.0))
	for i in _shots.size():
		var mi := _shots[i]
		mi.visible = i < bolts.size()
		_halos[i].visible = mi.visible
		if mi.visible:
			var dir: Vector3 = bolts[i][1].normalized()
			var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
			mi.transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3.ONE * bolts[i][3]), bolts[i][0])
			mi.material_override = bolts[i][2]
			var tint: Color = bolts[i][2].albedo_color
			# Ours start right by the canopy, so their halo grows as they leave.
			var size: float = 8.0 * bolts[i][3] * clampf(camera_at.distance_to(bolts[i][0]) / 40.0, 0.15, 1.0)
			_halos[i].material_override = Glow.material(Color(tint, 0.75))
			_halos[i].position = bolts[i][0]
			_halos[i].scale = Vector3.ONE * size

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

	var glowing := []
	for f in _flashes:
		f[3] -= delta
		if f[3] <= 0.0:
			f[0].queue_free()
			continue
		f[0].scale = Vector3.ONE * lerpf(f[2], f[1], f[3] / f[4])
		if f[0].mesh == _ring:
			(f[0].material_override as StandardMaterial3D).albedo_color.a = f[3] / f[4] * 0.6
		glowing.append(f)
	_flashes = glowing
