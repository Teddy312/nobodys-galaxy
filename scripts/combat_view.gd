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
var _craft := {}                ## Traffic.Ship out in the system -> Node3D
var _hulls := {}                ## the war fleet's hull records -> Node3D
var _wrecks := {}               ## wreck id -> [bow, stern, age]
var _burnt := StandardMaterial3D.new()
var _ally := _flat(Color("#8dffa0"))
var _ring := TorusMesh.new()
var _shock := _flat(Color("#ffb060"))
var _mine := _flat(Color("#8ff0ff"))
var _alien := _flat(Color("#aaff5a"))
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
	_burnt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_burnt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_burnt.albedo_color = Color(0.03, 0.02, 0.02, 0.6)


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
func _build_ship(patrol := false, war := -1, gunship := false) -> Node3D:
	var ship := Node3D.new()
	var faction: int = war if war >= 0 else Law.LAWGIVER if patrol else int(Faction.Culture.CLANS)
	var baked := Designs.ship(faction, Designs.MEDIUM, Combat.GUNSHIP_LENGTH) if gunship else Designs.ship(faction, Designs.SMALL, 22.0)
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


## A mining ship of your wing, laid out like the fighters so its drives can be put out.
func _build_miner(faction: int) -> Node3D:
	var ship := Node3D.new()
	var baked := Designs.ship(faction, Designs.MINER, 34.0)
	var model := MeshInstance3D.new()
	model.mesh = baked.mesh
	ship.add_child(model)
	for x in [-3.0, 3.0]:
		var exhaust := Node3D.new()
		exhaust.name = "Flame%d" % int(signf(x) * 2.0)
		exhaust.position = Vector3(x, 0, baked.stern)
		model.add_child(exhaust)
		Glow.add(exhaust, Color(1.0, 0.55, 0.15, 0.9), 9.0, Vector3(0, 0, 1.0))
		Trail.add(exhaust, Color(1.0, 0.5, 0.15), 2.0, 70.0)
	add_child(ship)
	return ship


func _burst(at: Vector3, count: int, speed: float, size: float, life: float) -> void:
	for i in count:
		var mi := _part(_cube, _spark if i % 3 else _theirs, self, at)
		mi.scale = Vector3.ONE * size * _rng.randf_range(0.5, 1.5)
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		_bits.append([mi, dir * speed * _rng.randf_range(0.3, 1.0), life, life])


const HULL_LENGTH := {0: 55.0, 1: 140.0, 2: 290.0}


## How much bigger than at a station a ship under way is drawn, and its lights more so,
## or it could not be made out a kilometre off.
const UNDER_WAY := 1.8


## The everyday traffic of the system, each ship as its owners build them.
func traffic(ships: Array) -> void:
	var seen := {}
	for ship: Traffic.Ship in ships:
		seen[ship] = true
		var node: MeshInstance3D = _craft.get(ship)
		if node == null:
			var baked: Variant = Designs.ship(ship.faction, Designs.SMALL, HULL_LENGTH[0]) if ship.guard \
				else Designs.caller(ship.faction, ship.kind, absi(hash(ship.name)) % 8, ship.miner)
			node = MeshInstance3D.new()
			node.mesh = baked.mesh
			var at := Vector3(0, 0, baked.stern)
			Glow.add(node, Color(1.0, 0.7, 0.3, 0.8), 22.0 if ship.kind < 2 else 34.0, at)
			var drive := Node3D.new()
			drive.position = at
			node.add_child(drive)
			Trail.add(drive, Color(1.0, 0.6, 0.25), 3.0 if ship.kind < 2 else 5.0, 220.0)
			node.position = ship.position
			node.basis = ship.basis
			add_child(node)
			_craft[ship] = node
		node.position = ship.position
		node.basis = ship.basis.scaled(Vector3.ONE * (1.0 if ship.guard else UNDER_WAY))
	for ship: Traffic.Ship in _craft.keys():
		if not seen.has(ship):
			_craft[ship].queue_free()
			_craft.erase(ship)


## Warships only passing through, or on guard.
func _fleets(combat: Combat) -> void:
	var ids := combat.hulls.map(func(h: Dictionary) -> int: return h.id)
	for id: int in _hulls.keys():
		if not ids.has(id):
			_hulls[id].queue_free()
			_hulls.erase(id)
	for h: Dictionary in combat.hulls:
		if not _hulls.has(h.id):
			_hulls[h.id] = _build_big(h.faction, h.size)
		_hulls[h.id].transform = Transform3D(Basis.looking_at(h.forward, Vector3.UP), h.position)


func _build_big(faction: int, size: int) -> MeshInstance3D:
	var baked := Designs.ship(faction, [Designs.SMALL, Designs.LARGE, Designs.CAPITAL][size], HULL_LENGTH[size])
	var model := MeshInstance3D.new()
	model.mesh = baked.mesh
	var drive := Node3D.new()
	drive.name = "Drive"
	drive.position.z = baked.stern
	model.add_child(drive)
	Glow.add(drive, Color(1.0, 0.6, 0.2, 0.8), 22.0 * size)
	Trail.add(drive, Color(1.0, 0.55, 0.2), 6.0 * (size + 1), 130.0 * (size + 1))
	add_child(model)
	return model


## What is left of a big ship: two ends, drifting apart and turning over.
func _show_wrecks(combat: Combat, delta: float) -> void:
	var ids := combat.wrecks.map(func(w: Dictionary) -> int: return w.id)
	for id: int in _wrecks.keys():
		if not ids.has(id):
			for half in 2:
				_wrecks[id][half].queue_free()
			_wrecks.erase(id)
	for w: Dictionary in combat.wrecks:
		if not _wrecks.has(w.id):
			var row: Array = []
			for mesh: ArrayMesh in Designs.halves(w.faction, w.size, HULL_LENGTH[w.size]):
				var mi := _part(mesh, null, self)
				mi.material_overlay = _burnt
				row.append(mi)
			row.append(0.0)
			_wrecks[w.id] = row
		var row: Array = _wrecks[w.id]
		row[2] += delta
		var up := Vector3.UP if absf(w.forward.y) < 0.99 else Vector3.RIGHT
		var basis := Basis.looking_at(w.forward, up)
		# They part quickly and then only creep.
		var age: float = row[2]
		var apart: float = HULL_LENGTH[w.size] * (0.12 * (1.0 - exp(-age * 0.5)) + 0.0006 * age)
		for half in 2:
			var way := -1.0 if half == 0 else 1.0
			var tumble := Basis.from_euler(Vector3(0.025, 0.012, 0.04) * way * minf(age, 90.0))
			(row[half] as Node3D).transform = Transform3D(basis * tumble, w.position + w.forward * -way * apart)
		if _rng.randf() < delta * 2.0 * exp(-age / 20.0):
			var at: Vector3 = w.position + w.forward * _rng.randf_range(-0.2, 0.2) * HULL_LENGTH[w.size]
			_flash(at, Color(1.0, 0.45, 0.1, 0.8), 8.0, 30.0 * w.size, 0.5)
			_burst(at, 5, 18.0, 1.5 * w.size, 1.2)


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
			"capital":
				_flash(event[1], Color(1.0, 1.0, 1.0, 1.0), 900.0, 30.0, 0.9)
				_flash(event[1], Color(0.5, 0.75, 1.0, 0.9), 500.0, 80.0, 2.2)
				_wave(event[1], 1400.0, 1.6)
				_wave(event[1], 800.0, 2.4)
			"jump", "arrive":
				var wide: float = 60.0 if event.size() < 3 else 30.0 + 60.0 * event[2].size
				_flash(event[1], Color(0.6, 0.85, 1.0, 1.0), wide * 2.0, 4.0, 0.45)
				_wave(event[1], wide * 2.5, 0.5)
			"boom" when event.size() > 2 and event[2].size > 0:
				var big: Combat.Pirate = event[2]
				var half: Vector3 = big.forward * HULL_LENGTH[big.size] * 0.4
				for i in 4:
					var at: Vector3 = event[1] + half * (i / 1.5 - 1.0)
					_burst(at, 30, 60.0, 3.0 * big.size, 1.6 + 0.2 * i)
					_flash(at, Color(1.0, 0.5, 0.15, 0.9), 110.0 * big.size, 10.0, 0.8 + 0.3 * i)
				_flash(event[1], Color(1.0, 1.0, 0.9, 1.0), 200.0 * big.size, 20.0, 0.35)
				_wave(event[1], 220.0 * big.size, 0.9)
			"boom":
				_burst(event[1], 40, 45.0, 2.6, 1.3)
				_flash(event[1], Color(1.0, 1.0, 0.9, 1.0), 50.0, 10.0, 0.25)
				_flash(event[1], Color(1.0, 0.45, 0.1, 0.9), 70.0, 8.0, 0.9)
				_wave(event[1], 80.0, 0.55)

	var flying: Array[Combat.Pirate] = combat.pirates + combat.allies + combat.neutrals + combat.wing + combat.guards
	for p in _ships.keys():
		if not flying.has(p):
			_ships[p].queue_free()
			_ships.erase(p)
	for p in flying:
		if not _ships.has(p):
			if p.faction == Tharn.CULTURE:
				_ships[p] = TharnModels.node(p.size)
				add_child(_ships[p])
			else:
				_ships[p] = _build_big(p.faction, p.size) if p.size > 0 else _build_miner(p.look) if p.miner else _build_ship(p.patrol, p.faction if p.side != 0 or p.wing_id >= 0 else -1, p.gunship)
		var ship: Node3D = _ships[p]
		var up := Vector3.UP if absf(p.forward.y) < 0.99 else Vector3.RIGHT
		ship.transform = Transform3D(Basis.looking_at(p.forward, up), p.position)
		if p.size > 0:
			ship.get_node("Drive").visible = p.parts["ENGINES"] > 0.0
			continue
		for flame in ["Flame-2", "Flame2"]:
			ship.get_child(0).get_node(flame).visible = p.parts["ENGINES"] > 0.0

	if _convoy != null and (combat.convoy != _convoy_of):
		_convoy.queue_free()
		_convoy = null
	if combat.convoy != null and _convoy == null:
		_convoy_of = combat.convoy
		_convoy = MeshInstance3D.new()
		# A hauler under way, in its owners' colours, bigger than the ones that dock.
		var shape := Designs.MEDIUM
		var side: int = _convoy_of.faction
		if _convoy_of.civil != null and _convoy_of.civil.miner:
			shape = Designs.MINER
			side = _convoy_of.civil.faction
		var baked := Designs.ship(maxi(side, Faction.Culture.MANDATE), shape, 64.0)
		_convoy.mesh = baked.mesh
		Glow.add(_convoy, Color(1.0, 0.7, 0.3, 0.7), 16.0, Vector3(0, 0, baked.stern))
		add_child(_convoy)
	if _convoy != null:
		var at: Combat.Pirate = combat.convoy
		var up := Vector3.UP if absf(at.forward.y) < 0.99 else Vector3.RIGHT
		_convoy.transform = Transform3D(Basis.looking_at(at.forward, up), at.position)

	_fleets(combat)
	_show_wrecks(combat, delta)

	# Badly hurt ships leave a trail of fire.
	_smoke -= delta
	if _smoke <= 0.0:
		_smoke = 0.07
		for p in flying:
			# Whatever has been knocked out of a big ship goes on burning.
			for m: Battle.Mount in p.mounts:
				if m.hp <= 0.0 and _rng.randf() < 0.12:
					var at := Battle.mount_at(p, m)
					_burst(at, 2, 8.0, 1.8 * p.size, 1.0)
					_flash(at, Color(1.0, 0.4, 0.1, 0.8), 10.0 * p.size, 24.0 * p.size, 0.4)
			if p.health("HULL") < 0.5 and p.size == 0:
				_burst(p.position - p.forward * 8.0, 1, 6.0, 1.4, 0.8)
				if _rng.randf() < 0.25:
					_flash(p.position, Color(1.0, 0.4, 0.1, 0.8), 12.0, 2.0, 0.25)

	var bolts := []
	for s in combat.shots:
		bolts.append([s.position, s.velocity, _mine if s.mine else _alien if s.alien else _ally if s.friendly else _theirs, 5.0 if s.huge else 2.4 if s.heavy else 1.0])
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
