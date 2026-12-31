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
var _hulls := {}                ## the war fleet's hull records -> Node3D
var _barrage := 0.0
var _ally := _flat(Color("#8dffa0"))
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


## A raider in a Clans fighter, or a patrol in the local power's, nose towards -Z.
func _build_ship(patrol := false, war := -1) -> Node3D:
	var ship := Node3D.new()
	var faction: int = war if war >= 0 else Law.LAWGIVER if patrol else int(Faction.Culture.CLANS)
	var baked := Designs.ship(faction, Designs.SMALL, 22.0)
	var model := MeshInstance3D.new()
	model.mesh = baked.mesh
	ship.add_child(model)
	for x in [-2.0, 2.0]:
		var exhaust := Node3D.new()
		exhaust.name = "Flame%d" % int(x)
		exhaust.position = Vector3(x, 0, baked.stern)
		model.add_child(exhaust)
		Glow.add(exhaust, Color(1.0, 0.55, 0.15, 0.9), 7.0, Vector3(0, 0, 1.0))
		Trail.add(exhaust, Color(1.0, 0.5, 0.15), 1.6, 70.0)
	add_child(ship)
	return ship


func _burst(at: Vector3, count: int, speed: float, size: float, life: float) -> void:
	for i in count:
		var mi := _part(_cube, _spark if i % 3 else _theirs, self, at)
		mi.scale = Vector3.ONE * size * _rng.randf_range(0.5, 1.5)
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		_bits.append([mi, dir * speed * _rng.randf_range(0.3, 1.0), life, life])


const HULL_LENGTH := {0: 55.0, 1: 140.0, 2: 290.0}


## The big ships of the war fleets, trading fire over the heads of the fighters.
## Each is one baked mesh, so six of them cost very little to draw.
func _fleets(combat: Combat, delta: float) -> void:
	var ids := combat.hulls.map(func(h: Dictionary) -> int: return h.id)
	for id: int in _hulls.keys():
		if not ids.has(id):
			_hulls[id].queue_free()
			_hulls.erase(id)
	for h: Dictionary in combat.hulls:
		if not _hulls.has(h.id):
			var baked := Designs.ship(h.faction, [Designs.SMALL, Designs.LARGE, Designs.CAPITAL][h.size], HULL_LENGTH[h.size])
			var model := MeshInstance3D.new()
			model.mesh = baked.mesh
			Glow.add(model, Color(1.0, 0.6, 0.2, 0.8), 22.0 * h.size, Vector3(0, 0, baked.stern))
			Trail.add(model, Color(1.0, 0.55, 0.2), 6.0 * (h.size + 1), 130.0 * (h.size + 1)).position.z = baked.stern
			add_child(model)
			_hulls[h.id] = model
		_hulls[h.id].transform = Transform3D(Basis.looking_at(h.forward, Vector3.UP), h.position)
	if combat.hulls.is_empty():
		return
	_barrage -= delta
	if _barrage > 0.0:
		return
	_barrage = 0.22
	var a: Dictionary = combat.hulls[_rng.randi() % combat.hulls.size()]
	var foes := combat.hulls.filter(func(x: Dictionary) -> bool: return x.side != a.side)
	if foes.is_empty():
		return
	var b: Dictionary = foes[_rng.randi() % foes.size()]
	var from: Vector3 = a.position + Vector3(_rng.randf_range(-20, 20), _rng.randf_range(-12, 20), _rng.randf_range(-20, 20))
	var to: Vector3 = b.position + Vector3(_rng.randf_range(-45, 45), _rng.randf_range(-20, 20), _rng.randf_range(-45, 45))
	var dir := (to - from).normalized()
	var life := from.distance_to(to) / 520.0
	var bolt := _part(_bolt, _missile if a.side == 1 else _spark, self, from)
	bolt.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3(2.5, 2.5, 4.0))
	# A long life for the shrinking, cut off as it lands.
	_bits.append([bolt, dir * 520.0, life, life * 4.0])
	_flash(from, Color(1.0, 0.85, 0.5, 0.9), 26.0, 4.0, 0.15)
	_flash(to, Color(1.0, 0.55, 0.2, 0.7), 4.0, 30.0, life + 0.15)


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

	var flying: Array[Combat.Pirate] = combat.pirates + combat.allies + combat.neutrals + combat.wing
	for p in _ships.keys():
		if not flying.has(p):
			_ships[p].queue_free()
			_ships.erase(p)
	for p in flying:
		if not _ships.has(p):
			_ships[p] = _build_ship(p.patrol, p.faction if p.side != 0 or p.wing_id >= 0 else -1)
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
		# A hauler under way, in its owners' colours, bigger than the ones that dock.
		var baked := Designs.ship(maxi(_convoy_of.faction, Faction.Culture.MANDATE), Designs.MEDIUM, 64.0)
		_convoy.mesh = baked.mesh
		Glow.add(_convoy, Color(1.0, 0.7, 0.3, 0.7), 16.0, Vector3(0, 0, baked.stern))
		add_child(_convoy)
	if _convoy != null:
		var at: Combat.Pirate = combat.convoy
		var up := Vector3.UP if absf(at.forward.y) < 0.99 else Vector3.RIGHT
		_convoy.transform = Transform3D(Basis.looking_at(at.forward, up), at.position)

	_fleets(combat, delta)

	# Badly hurt ships leave a trail of fire.
	_smoke -= delta
	if _smoke <= 0.0:
		_smoke = 0.07
		for p in flying:
			if p.health("HULL") < 0.5:
				_burst(p.position - p.forward * 8.0, 1, 6.0, 1.4, 0.8)
				if _rng.randf() < 0.25:
					_flash(p.position, Color(1.0, 0.4, 0.1, 0.8), 12.0, 2.0, 0.25)

	var bolts := []
	for s in combat.shots:
		bolts.append([s.position, s.velocity, _mine if s.mine else _ally if s.friendly else _theirs, 1.0])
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
