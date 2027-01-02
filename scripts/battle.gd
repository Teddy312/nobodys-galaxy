## Two war fleets fighting it out. Every warship is here as a ship of its own, and the
## fight runs whether or not the pilot takes part: ships pick targets and gang up,
## big ones lose turrets, engines and hangars before they break apart, a beaten side
## runs for it and the winners leave after them. What is left are the wrecks.
## The ships live in Combat's lists; this moves them. No scene or input code here.
class_name Battle
extends RefCounted

enum { TURRET, ENGINE, HANGAR }

const WORTH := [1.0, 3.0, 9.0]        ## as Warship.STRENGTH
const LENGTH := [22.0, 140.0, 290.0]
const GIRTH := [10.0, 20.0, 40.0]     ## how far out from the keel a hull reaches
const SHIELD := [40.0, 250.0, 600.0]
const HULL := [80.0, 1500.0, 4500.0]
const SPEED := [66.0, 16.0, 11.0]
const TURN := [0.9, 0.16, 0.10]
const TURRETS := [0, 4, 8]
const TURRET_HP := [0.0, 110.0, 180.0]
const PART_HP := [0.0, 300.0, 700.0]  ## engines and hangar

const FIGHTER_DAMAGE := 5.0
const FIGHTER_ON_BIG := 7.0
const TURRET_DAMAGE := [0.0, 14.0, 22.0]   ## against another big ship
const FLAK_DAMAGE := 40.0                  ## against a fighter: two or three and it is gone
const FLAK_ON_YOU := 6.0                   ## each turret that can see you
const FLAK_REACH := 320.0
const FLAK_EVERY := [0.0, 1.8, 1.5]
const MAIN_EVERY := [0.0, 7.0, 6.0]        ## the main gun of a big ship
const MAIN_DAMAGE := [0.0, 70.0, 140.0]
const MAIN_ON_YOU := 90.0
const MAIN_SPEED := 260.0                  ## slow enough to get out of the way of
const MAIN_REACH := 900.0
const SOAK := [0.0, 25.0, 32.0]            ## small-arms fire shrugged off each second
const PART_SHARE := 0.6                    ## of a small gun's hit on a turret, engine or hangar
const GUNSHIP_EVERY := 5                   ## one fighter in so many is a gunship
const ENTRY_AT := [7.0, 13.0]              ## when each side's capitals jump into a battle just found
const ENTRY_HOLD := 6.0                    ## and how long they take to bring their guns up
const TURRET_EVERY := 2.2
const TURRET_RANGE := 900.0
const BOLT_SPEED := 420.0
const ON_YOU := 2                     ## fighters that have eyes for the pilot alone
const ON_YOU_PROVOKED := 4            ## once the pilot has hurt a big ship
const HUNTER_DAMAGE := 4.5            ## a fighter's hit on the pilot
const FORGETS := 6.0                  ## how fast a fighter you hit forgets about you, per second

const BREAKS_AT := 0.4                ## share of its strength a side runs at, if outmatched
const BROKEN_AT := 0.2                ## and at any odds
const LONGEST := 420.0                ## after this the weaker side gives up
const CALLS_AT := 0.65                ## share of strength that brings the reserve
const RESERVE_TAKES := 8.0
const SPOOL := 5.0                    ## seconds a ship needs before it can jump
const STRANDED := 25.0                ## a ship that cannot run is abandoned after this
const LINGER := 14.0                  ## how long the winners stay
const CLEAR := 1600.0                 ## this far from the fight a ship that runs is clear of it
const SEEN_OFF := 25.0                ## or after this long on its way
const FIELD := 50                     ## most ships of one side in a fight at once; the rest wait
const WAVE := 5                       ## places that open up before more of them jump in,
const WAVE_EVERY := 4.0               ## and the least time between one lot and the next

## The Tharn. A small pyramid is weaker than a fighter, and comes in numbers.
const SHARD_SHIELD := 20.0
const SHARD_HULL := 70.0
const CELL_SHIELD := 12.0             ## what each small pyramid adds to a locked ship
const CELL_HULL := 70.0
const SHATTERS_AT := 0.6              ## a locked ship hit this hard breaks apart
const LOCK_EVERY := 12.0              ## seconds between one locking together and the next
const LOCK_TAKES := 6.0
const LOCKED_MOST := [0, 3, 1]        ## locked ships of each size at once
const FAR_OFF := 900.0                ## they are seen coming from this much further out

var k: Combat
var time := 0.0
var decided := 0                      ## the winning side, once there is one
var reserve := [[0, 0, 0], [0, 0, 0]] ## [corvettes, frigates, capital ships] that may yet come
var arrived := [[0, 0, 0], [0, 0, 0]] ## and those that have
var queue := [[0, 0, 0], [0, 0, 0]]  ## of each side, real ships waiting for room to jump in
var losses: Array = []                ## [side, kind] for every ship lost, until taken
var bombarding := false               ## the attackers are firing on a station,
var target := Vector3.ZERO            ## this one
var _bombard_wait := 2.0

var _start := [0.0, 0.0]
var _calling := [-1.0, -1.0]
var _mix := [[0, 0, 0], [0, 0, 0]]   ## what each side has in the field when it is full
var _wave_in := [0.0, 0.0]
var _over := 0.0                      ## seconds since it was decided
var _gunner: Combat.Pirate            ## the one big ship whose turrets have the pilot
var exits: Array = [Vector3.ZERO, Vector3.ZERO]  ## towards each side's way home
var _axis := Vector3.RIGHT
var staged := false                   ## hold the capital ships back, to arrive with a bang
var due := [0, 0]                     ## capital ships of each side still to jump in
var _cultures := [0, 0]
var _number := [0, 0]
var _rng := RandomNumberGenerator.new()
var _lock_wait := LOCK_EVERY
var _locking: Array[Combat.Pirate] = []
var _lock_left := 0.0
var _lock_size := 1


class Mount:
	var kind := 0
	var at := Vector3.ZERO       ## from the middle of the ship, nose towards -Z
	var hp := 0.0
	var full := 0.0
	var cooldown := 0.0


func _init(combat: Combat, seed_value: int) -> void:
	k = combat
	_rng.seed = seed_value


## Lines the two fleets up around `at`: attackers at one end of `axis`, defenders
## at the other.
func open(at: Vector3, axis: Vector3, cultures: Array, forces: Array, reserves: Array) -> void:
	_axis = axis
	_cultures = cultures
	reserve = reserves.duplicate(true)
	for side in [1, 2]:
		var force: Array = forces[side - 1].duplicate()
		var now := _pick(force, [0, 0, 0], _share(force), FIELD)
		_mix[side - 1] = now.duplicate()
		for kind in 3:
			queue[side - 1][kind] = int(force[kind]) - now[kind]
		force = now
		if staged:
			due[side - 1] = int(force[2])
			force[2] = 0
		_muster(side, at, force, false)
		_start[side - 1] = strength(side) + due[side - 1] * WORTH[2]


## The places of a full field shared out as the fleet is made up, with at least one
## for each kind of big ship it has.
func _share(force: Array) -> Array:
	var total := int(force[0]) + int(force[1]) + int(force[2])
	if total <= FIELD:
		return force.duplicate()
	var out := [0, 0, 0]
	for kind in [2, 1]:
		if int(force[kind]) > 0:
			out[kind] = maxi(roundi(float(force[kind]) * FIELD / total), 1)
	out[0] = mini(int(force[0]), FIELD - out[1] - out[2])
	return out


## Up to `room` ships from those in `from`, whichever kind is furthest short of `wanted`.
static func _pick(from: Array, have: Array, wanted: Array, room: int) -> Array:
	var out := [0, 0, 0]
	for i in room:
		var best := -1
		var short := -INF
		for kind in [2, 1, 0]:
			if out[kind] >= int(from[kind]):
				continue
			var lacks: float = int(wanted[kind]) - int(have[kind]) - out[kind]
			if lacks > short:
				short = lacks
				best = kind
		if best < 0:
			break
		out[best] += 1
	return out


## How many ships of a side are in the fight, or on their way out of a hangar or a jump.
func _fielded(side: int) -> Array:
	var have := [0, 0, int(due[side - 1])]
	for p: Combat.Pirate in k.war_ships():
		if p.side == side and p.alive():
			have[p.size] += 1
			if p.aboard > 0 and not p.fleeing and working(p, HANGAR, p.position) != null:
				have[0] += p.aboard
	return have


## As ships are lost, those waiting come up from behind to take their places.
func _refill(delta: float) -> void:
	for i in 2:
		if decided != 0:
			return
		_wave_in[i] -= delta
		var left: int = queue[i][0] + queue[i][1] + queue[i][2]
		if left == 0 or _wave_in[i] > 0.0:
			continue
		var have := _fielded(i + 1)
		var room: int = FIELD - have[0] - have[1] - have[2]
		if room < mini(WAVE, left):
			continue
		var wave := _pick(queue[i], have, _mix[i], room)
		for kind in 3:
			queue[i][kind] -= wave[kind]
		_wave_in[i] = WAVE_EVERY
		_muster(i + 1, k.war_at, wave, false, true)


## Puts a side's ships in the field: big ones in ranks beyond the fighting, and as
## many fighters out as not, the rest waiting in the hangars.
func _muster(side: int, at: Vector3, force: Array, jumping_in: bool, replacing := false) -> void:
	var toward := -1.0 if side == 1 else 1.0
	var alien: bool = _cultures[side - 1] == Tharn.CULTURE
	if alien and not replacing:
		at += _axis * toward * FAR_OFF
	var near := _axis.cross(Vector3.UP).normalized()
	# Those coming up from the rear start well behind their own line and fly in.
	var back := at + _axis * toward * (1100.0 if replacing else 650.0 if jumping_in else 330.0) - near * 340.0
	var bigs: Array[Combat.Pirate] = []
	for kind in [2, 1]:
		for i in int(force[kind]):
			var n := bigs.size()
			# Five to a rank, spread across and up and down, ranks one behind the other.
			var rank := n / 5
			var spot: Vector3 = back + _axis * toward * rank * 280.0 + near * [0.0, 1.0, -1.0, 2.0, -2.0][n % 5] * 230.0 \
				+ Vector3(0, [0.0, 130.0, -120.0, -70.0, 90.0][n % 5] + (rank % 2) * 60.0, 0)
			var p := ship(side, kind)
			p.position = spot
			if jumping_in or replacing:
				# Not on top of those that came the same way before.
				p.position += Vector3(_rng.randf_range(-90, 90), _rng.randf_range(-90, 90), _rng.randf_range(-90, 90))
			p.forward = -_axis * toward
			bigs.append(p)
			k.add_war(p)
			if jumping_in and kind == 2:
				_entrance(p)
	var fighters := int(force[0])
	var out := fighters if bigs.is_empty() or alien else ceili(fighters * 0.6)
	for i in out:
		var p := ship(side, 0)
		p.position = at + _axis * toward * (300.0 + (i / 6) * 60.0 + (i % 6) * 14.0) \
			+ Vector3(_rng.randf_range(-130, 130), _rng.randf_range(-100, 120), _rng.randf_range(-130, 130))
		if jumping_in:
			p.position += _axis * toward * 300.0
		elif replacing:
			p.position += _axis * toward * 600.0
		p.forward = -_axis * toward
		p.cooldown = 0.5 + _rng.randf() * 2.0
		if not alien and fighters >= 6 and i % GUNSHIP_EVERY == GUNSHIP_EVERY - 1:
			Combat.make_gunship(p)
			p.name = "GUNSHIP " + p.name.get_slice(" ", 1)
		k.add_war(p)
	for i in fighters - out:
		var carrier := bigs[i % bigs.size()]
		carrier.aboard += 1


func ship(side: int, kind: int) -> Combat.Pirate:
	var p := Combat.Pirate.new()
	p.side = side
	p.size = kind
	p.faction = _cultures[side - 1]
	_number[side - 1] += 1
	p.name = "%s %d" % [["FIGHTER", "FRIGATE", "CAPITAL"][kind], _number[side - 1]]
	p.full_shield = SHIELD[kind]
	p.shield = p.full_shield
	p.full_hull = HULL[kind]
	p.parts["HULL"] = p.full_hull
	p.radius = GIRTH[kind]
	p.think = _rng.randf()
	var alien := p.faction == Tharn.CULTURE
	if alien:
		p.cells = Tharn.LOCKED[kind]
		p.name = "%s %d" % [["SHARD", "LOCKED", "HIVESHIP"][kind], _number[side - 1]]
		p.full_shield = SHARD_SHIELD if kind == 0 else CELL_SHIELD * p.cells
		p.full_hull = SHARD_HULL if kind == 0 else CELL_HULL * p.cells
		p.shield = p.full_shield
		p.parts["HULL"] = p.full_hull
	if kind > 0:
		var places := TharnModels.mounts(kind, TURRETS[kind]) if alien \
			else Designs.mounts(p.faction, kind, LENGTH[kind], TURRETS[kind])
		for i in places.size():
			var m := Mount.new()
			m.kind = TURRET if i < TURRETS[kind] else ENGINE if i == TURRETS[kind] else HANGAR
			m.at = places[i]
			m.full = TURRET_HP[kind] if m.kind == TURRET else PART_HP[kind]
			m.hp = m.full
			m.cooldown = _rng.randf() * TURRET_EVERY + 1.0
			p.mounts.append(m)
		_tally(p)
		p.launch_in = 3.0 + _rng.randf() * 3.0
	return p


## One ship outside any battle.
func ship_of(culture: int, kind: int) -> Combat.Pirate:
	_cultures[0] = culture
	var p := ship(1, kind)
	p.side = 0
	return p


## A warship on guard: the same ship as in a battle, on nobody's side.
func guard(culture: int, kind: int) -> Combat.Pirate:
	_cultures[0] = culture
	var p := ship(1, kind)
	p.side = 0
	return p


## A guard ship's turrets on the pilot, and its main gun once they have hurt it.
func defend(p: Combat.Pirate, delta: float, flight: Flight) -> void:
	_gunner = p
	_turrets(p, delta, flight, true)
	_main_gun(p, delta, flight, true)


func wreck(p: Combat.Pirate) -> Dictionary:
	return {"position": p.position, "velocity": p.velocity * 0.4 + Vector3(0, -1.5, 0), "forward": p.forward,
		"size": p.size, "faction": p.faction, "loads": 1 if p.size == 1 else 3, "id": k.next_wreck()}


static func basis_of(p: Combat.Pirate) -> Basis:
	var up := Vector3.UP if absf(p.forward.y) < 0.99 else Vector3.RIGHT
	return Basis.looking_at(p.forward, up)


static func mount_at(p: Combat.Pirate, m: Mount) -> Vector3:
	return p.position + basis_of(p) * m.at


## The mount of a kind still working, nearest to a point, or null.
static func working(p: Combat.Pirate, kind: int, from: Vector3) -> Mount:
	var best: Mount = null
	var best_distance := INF
	for m: Mount in p.mounts:
		if m.kind == kind and m.hp > 0.0:
			var d := mount_at(p, m).distance_squared_to(from)
			if d < best_distance:
				best = m
				best_distance = d
	return best


## Where a line from a to b meets the hull, or null when it misses.
static func touches(p: Combat.Pirate, a: Vector3, b: Vector3, spare := 0.0) -> Variant:
	var half: float = LENGTH[p.size] * 0.45
	var reach: float = GIRTH[p.size] + spare
	var middle := (a + b) / 2.0
	var far := half + reach + a.distance_to(b)
	if middle.distance_squared_to(p.position) > far * far:
		return null
	var near := Geometry3D.get_closest_points_between_segments(a, b, p.position - p.forward * half, p.position + p.forward * half)
	return near[0] if near[0].distance_squared_to(near[1]) <= reach * reach else null


## Damage to a big ship where it lands: the shield first, then whatever is mounted
## there, else the plating. Returns what was knocked out, or "".
## `armour` under 1 means small guns: the hull shrugs most of it off and no one such
## ship can wear it down, but turrets, engines and hangars stick out past the shield.
func damage(p: Combat.Pirate, amount: float, at: Vector3, kind := -1, armour := 1.0, small_arms := false) -> String:
	var small := small_arms or armour < 1.0
	var hit: Mount = null
	if kind >= 0:
		hit = working(p, kind, at)
	else:
		var reach: float = GIRTH[p.size] * 0.8
		for m: Mount in p.mounts:
			var d := mount_at(p, m).distance_to(at)
			if m.hp > 0.0 and d < reach:
				hit = m
				reach = d
	if small and hit != null:
		amount *= PART_SHARE
	elif small:
		amount *= armour
		var shrugged := minf(p.soak, amount)
		p.soak -= shrugged
		amount -= shrugged
	if not (small and hit != null):
		var soaked := minf(p.shield, amount)
		p.shield -= soaked
		amount -= soaked
	if amount <= 0.0:
		return ""
	var gone := ""
	if hit != null:
		hit.hp = maxf(hit.hp - amount, 0.0)
		if hit.hp == 0.0:
			gone = ["TURRET", "ENGINES", "HANGAR"][hit.kind]
			k.events.append(["blast", mount_at(p, hit)])
		_tally(p)
		amount *= 0.0 if small else 0.5
	p.parts["HULL"] = maxf(p.parts["HULL"] - amount, 0.0)
	return gone


func _tally(p: Combat.Pirate) -> void:
	var guns := 0.0
	var engines := 0.0
	for m: Mount in p.mounts:
		if m.kind == TURRET:
			guns += m.hp
		elif m.kind == ENGINE:
			engines += m.hp
	p.parts["GUNS"] = guns
	p.parts["ENGINES"] = engines


## A capital ship has just jumped in: everyone knows it, it takes a moment to bring
## its guns up, and an outmatched side's small ships start to run.
func _entrance(p: Combat.Pirate) -> void:
	p.hold = ENTRY_HOLD
	k.events.append(["capital", p.position, p])
	k.say("%s CAPITAL SHIP!" % Law.short(p.faction), 5.0)
	var other := 3 - p.side
	if due[other - 1] > 0 or strength(other) >= strength(p.side):
		return
	var small: Array[Combat.Pirate] = []
	for f: Combat.Pirate in k.war_ships():
		if f.side == other:
			if f.size == 2:
				return
			if f.size == 0:
				small.append(f)
	for i in small.size():
		if i % 3 == 0 and not small[i].fleeing:
			small[i].fleeing = true
			small[i].on_you = false
			small[i].spool = SPOOL + _rng.randf() * 7.0
			_set_prey(small[i], null)


## The capital ships held back at the start arrive.
func _enter(delta: float) -> void:
	for i in 2:
		if due[i] > 0 and time >= ENTRY_AT[i] and decided == 0:
			var n: int = due[i]
			due[i] = 0
			_muster(i + 1, k.war_at, [0, 0, n], true)
			k.events.append(["arrive", k.war_at + _axis * (-1.0 if i == 0 else 1.0) * 800.0])


## What a side still has to fight with.
func strength(side: int) -> float:
	var out := 0.0
	for p: Combat.Pirate in k.war_ships():
		if p.side == side and p.alive():
			var worth: float = p.cells if p.faction == Tharn.CULTURE else WORTH[p.size]
			out += worth * (0.25 + 0.75 * p.parts["HULL"] / p.full_hull) + p.aboard
	for kind in 3:
		out += queue[side - 1][kind] * WORTH[kind]
	return out


func step(delta: float, flight: Flight) -> void:
	time += delta
	var ships := k.war_ships()
	var side_ships := {1: [] as Array[Combat.Pirate], 2: [] as Array[Combat.Pirate]}
	for p: Combat.Pirate in ships:
		if p.alive():
			side_ships[p.side].append(p)
	if decided == 0:
		_judge(delta)
	else:
		_over += delta
	_enter(delta)
	_reinforce(delta)
	_refill(delta)
	if _cultures.has(Tharn.CULTURE):
		_swarm(delta)
	var bigs: Array[Combat.Pirate] = []
	for p: Combat.Pirate in ships:
		if p.size > 0 and p.alive():
			bigs.append(p)

	# Only the nearest enemy hull turns its turrets on the pilot, so that a
	# line of them is not a wall of fire.
	_gunner = null
	var nearest := INF
	for p: Combat.Pirate in ships:
		if p.alive() and p.size > 0 and k.joined != 0 and p.side != k.joined:
			var d := p.position.distance_squared_to(flight.position)
			if d < nearest:
				_gunner = p
				nearest = d
	var on_you := 0
	var most := ON_YOU
	if ships.any(func(p: Combat.Pirate) -> bool: return p.provoked and k.joined != 0 and p.side != k.joined):
		most = ON_YOU_PROVOKED
	for p: Combat.Pirate in ships:
		p.hits = maxf(p.hits - FORGETS * delta, 0.0)
		if p.on_you and p.size == 0:
			on_you += 1
	for p: Combat.Pirate in ships:
		if not p.alive():
			continue
		var foes: Array[Combat.Pirate] = side_ships[3 - p.side]
		var enemy := k.joined != 0 and p.side != k.joined
		if p.fleeing:
			_flee(p, delta)
		elif p.size == 0:
			if enemy and on_you < most and not p.on_you and decided == 0:
				p.on_you = true
				on_you += 1
			elif not enemy:
				p.on_you = false
			_fighter(p, delta, flight, foes)
		else:
			_big(p, delta, foes, bigs)
		if p.size > 0:
			p.soak = minf(p.soak + SOAK[p.size] * delta, SOAK[p.size])
			p.hold -= delta
			if p.hold <= 0.0:
				_turrets(p, delta, flight, enemy)
				_main_gun(p, delta, flight, enemy)
			_launch(p, delta)
	_leave(delta, side_ships)
	if bombarding and decided == 0:
		_bombard(delta, side_ships[1])


## The attackers are after this station as much as its defenders.
func besiege(at: Vector3) -> void:
	bombarding = true
	target = at


## Every so often one of the attackers puts a heavy bolt into the station.
func _bombard(delta: float, attackers: Array[Combat.Pirate]) -> void:
	_bombard_wait -= delta
	if _bombard_wait > 0.0 or attackers.is_empty():
		return
	var bigs := attackers.filter(func(p: Combat.Pirate) -> bool: return p.size > 0)
	_bombard_wait = (0.5 if not bigs.is_empty() else 1.1) * _rng.randf_range(0.7, 1.4)
	var from: Combat.Pirate = attackers[_rng.randi() % attackers.size()]
	if not bigs.is_empty() and _rng.randf() < 0.7:
		from = bigs[_rng.randi() % bigs.size()]
	var s := Combat.Shot.new()
	s.mine = false
	s.bombard = true
	s.heavy = true
	s.damage = TURRET_DAMAGE[1]
	s.position = from.position
	var at := target + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 60.0
	s.velocity = (at - s.position).normalized() * BOLT_SPEED
	s.life = s.position.distance_to(at) / BOLT_SPEED + 0.3
	k.shots.append(s)
	k.events.append(["pirate_shot", s.position])


## Picks who to go for: near, already hurt, and set upon by friends.
func _choose(p: Combat.Pirate, foes: Array[Combat.Pirate], big: bool) -> Combat.Pirate:
	var best: Combat.Pirate = null
	var best_score := INF
	for f: Combat.Pirate in foes:
		if (f.size > 0) != big or not f.alive():
			continue
		var score: float = p.position.distance_to(f.position) * (0.5 + 0.5 * f.parts["HULL"] / f.full_hull)
		var crowd := f.hunted
		score *= 1.0 - 0.15 * mini(crowd, 3) if crowd <= 3 else 1.0 + 0.25 * (crowd - 3)
		score *= _rng.randf_range(0.8, 1.2)
		if score < best_score:
			best = f
			best_score = score
	return best


func _set_prey(p: Combat.Pirate, prey: Combat.Pirate) -> void:
	if p.prey != null:
		p.prey.hunted = maxi(p.prey.hunted - 1, 0)
	p.prey = prey
	if prey != null:
		prey.hunted += 1


func _think(p: Combat.Pirate, delta: float, foes: Array[Combat.Pirate], wants_big: bool) -> void:
	p.think -= delta
	if p.think > 0.0 and p.prey != null and p.prey.alive() and not p.prey.fled:
		return
	p.think = _rng.randf_range(4.0, 8.0)
	var prey := _choose(p, foes, wants_big)
	if prey == null:
		prey = _choose(p, foes, not wants_big)
	_set_prey(p, prey)


func _turn_to(p: Combat.Pirate, wanted: Vector3, turn: float) -> void:
	var angle := p.forward.angle_to(wanted)
	if angle > 0.001:
		var axis := p.forward.cross(wanted)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
		p.forward = p.forward.rotated(axis, minf(angle, turn)).normalized()


func _fighter(p: Combat.Pirate, delta: float, flight: Flight, foes: Array[Combat.Pirate]) -> void:
	# Every third one goes for the big ships.
	_think(p, delta, foes, int(p.name.get_slice(" ", 1)) % 3 == 0)
	var after_you := p.on_you or p.hits > 0.0
	after_you = after_you and k.joined != 0 and p.side != k.joined
	var goal := flight.position
	var drift := flight.velocity
	var size := 0
	if not after_you:
		if p.prey == null or not p.prey.alive():
			goal = p.position + p.forward * 200.0
			drift = Vector3.ZERO
		else:
			goal = p.prey.position
			drift = p.prey.velocity
			size = p.prey.size
	var to := goal - p.position
	var distance := to.length()
	var engines: bool = p.parts["ENGINES"] > 0.0
	if p.locking:
		to = p.lock_at - p.position
		_turn_to(p, to.normalized(), TURN[0] * 4.0 * delta)
		p.velocity = p.forward * minf(SPEED[0] * 2.0, to.length())
		p.position += p.velocity * delta
		return
	if p.gunship:
		p.shield = minf(p.shield + Combat.GUNSHIP_RECHARGE * delta, p.full_shield)
	p.breaking -= delta
	if distance < [60.0, 110.0, 190.0][size] and p.breaking <= 0.0:
		p.breaking = [2.0, 3.0, 4.0][size]
		p.away = (-to.normalized() + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))).normalized()
	_turn_to(p, p.away if p.breaking > 0.0 else to.normalized(), TURN[0] * (Combat.GUNSHIP_TURN if p.gunship else 1.0) * (1.0 if engines else 0.3) * delta)
	var speed: float = SPEED[0] * (Combat.GUNSHIP_SPEED if p.gunship else 1.0) * (1.0 if engines else 0.15)
	if engines and distance > 700.0:
		speed *= 2.0
	p.velocity = p.velocity.lerp(p.forward * speed, 1.0 - exp(-1.5 * delta))
	p.position += p.velocity * delta

	p.cooldown -= delta
	if p.cooldown > 0.0 or p.parts["GUNS"] <= 0.0 or distance > Combat.PIRATE_RANGE + LENGTH[size] * 0.4:
		return
	if (not after_you and p.prey == null) or p.forward.angle_to(to) > deg_to_rad(22.0):
		return
	var s := Combat.Shot.new()
	s.mine = false
	s.friendly = k.joined != 0 and p.side == k.joined
	s.position = p.position + p.forward * 8.0
	var aim := Combat.lead(s.position, goal, drift, Combat.PIRATE_SHOT_SPEED)
	aim += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * distance * 0.018
	s.velocity = (aim - s.position).normalized() * Combat.PIRATE_SHOT_SPEED
	s.life = 2.0
	if after_you:
		s.damage = HUNTER_DAMAGE
	else:
		s.victim = p.prey
		s.damage = FIGHTER_DAMAGE if size == 0 else FIGHTER_ON_BIG
		if size == 0 and p.prey != null:
			s.damage *= Combat.ARMOUR[Combat.class_of(p)][Combat.class_of(p.prey)]
	if p.gunship:
		s.damage *= Combat.GUNSHIP_DAMAGE
		s.heavy = size == 0
	s.alien = p.faction == Tharn.CULTURE
	k.shots.append(s)
	k.events.append(["pirate_shot", s.position])
	p.burst = (p.burst + 1) % 3
	p.cooldown = 0.25 if p.burst != 0 else _rng.randf_range(1.0, 1.8)


## Big ships close to gun range and then circle, showing their side.
func _big(p: Combat.Pirate, delta: float, foes: Array[Combat.Pirate], bigs: Array[Combat.Pirate]) -> void:
	_think(p, delta, foes, true)
	var engines: bool = p.parts["ENGINES"] > 0.0
	var wanted := p.forward
	var throttle := 0.3
	if p.prey != null and p.prey.alive():
		var to := p.prey.position - p.position
		var distance := to.length()
		var keep: float = 420.0 if p.size == 1 else 560.0
		if distance > keep * 1.25:
			wanted = to.normalized()
			throttle = 1.0
		else:
			var side := to.cross(Vector3.UP).normalized()
			if side.dot(p.forward) < 0.0:
				side = -side
			wanted = (side + to.normalized() * clampf((distance - keep) / keep, -0.8, 0.8)).normalized()
			throttle = 0.6
	# Steer clear of one another.
	for f: Combat.Pirate in bigs:
		if f == p:
			continue
		var apart := p.position - f.position
		var room: float = (LENGTH[p.size] + LENGTH[f.size]) * 0.6
		if apart.length_squared() < room * room:
			var push := apart.normalized() if apart.length() > 1.0 else Vector3.UP
			wanted = (wanted + push * 2.0 * (1.0 - apart.length() / room)).normalized()
			p.position += push * 4.0 * delta
	if engines:
		_turn_to(p, wanted, TURN[p.size] * delta)
	p.velocity = p.velocity.lerp(p.forward * SPEED[p.size] * (throttle if engines else 0.0), 1.0 - exp(-0.4 * delta))
	p.position += p.velocity * delta


## Each turret still working fires on the pilot if it can see them, else on the big
## ship its own is after, or on a fighter that comes near.
func _turrets(p: Combat.Pirate, delta: float, flight: Flight, enemy: bool) -> void:
	var up := basis_of(p).y
	for m: Mount in p.mounts:
		if m.kind != TURRET or m.hp <= 0.0:
			continue
		m.cooldown -= delta
		if m.cooldown > 0.0:
			continue
		m.cooldown = TURRET_EVERY * _rng.randf_range(0.8, 1.3)
		if p.fleeing and _rng.randf() < 0.5:
			continue
		var from := mount_at(p, m)
		var s := Combat.Shot.new()
		s.mine = false
		s.friendly = k.joined != 0 and p.side == k.joined
		s.position = from
		var aim := Vector3.ZERO
		var drift := Vector3.ZERO
		var spread := 0.02
		if enemy and p == _gunner and sees(from, up * signf(m.at.y), flight.position):
			aim = flight.position
			drift = flight.velocity
			# Up close there is no missing.
			spread = 0.008 if from.distance_to(aim) < 200.0 else 0.03
			s.damage = FLAK_ON_YOU
			m.cooldown = FLAK_EVERY[p.size] * _rng.randf_range(0.8, 1.2)
		else:
			var victim: Combat.Pirate = p.prey if p.prey != null and p.prey.alive() else null
			# Every other barrel watches for fighters.
			if victim == null or _rng.randf() < 0.5:
				var near := _close_fighter(p, from)
				victim = near if near != null else victim
			if victim == null or from.distance_to(victim.position) > TURRET_RANGE:
				continue
			s.victim = victim
			aim = victim.position
			drift = victim.velocity
			if victim.size > 0:
				aim += victim.forward * _rng.randf_range(-0.4, 0.4) * LENGTH[victim.size]
				s.damage = TURRET_DAMAGE[p.size]
				s.heavy = true
			else:
				spread = 0.03
				s.damage = FLAK_DAMAGE
				s.heavy = true
		var at := Combat.lead(from, aim, drift, BOLT_SPEED)
		at += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * from.distance_to(aim) * spread
		s.velocity = (at - from).normalized() * BOLT_SPEED
		s.life = TURRET_RANGE * 1.2 / BOLT_SPEED
		s.alien = p.faction == Tharn.CULTURE
		k.shots.append(s)


## Whether a turret facing `facing` has the pilot in its sight.
static func sees(from: Vector3, facing: Vector3, at: Vector3) -> bool:
	var to := at - from
	return to.length() < FLAK_REACH and (facing == Vector3.ZERO or to.normalized().dot(facing) > -0.15)


## The main gun: slow and heavy, for ships its own size, or for a pilot who has made
## themselves felt.
func _main_gun(p: Combat.Pirate, delta: float, flight: Flight, enemy: bool) -> void:
	p.main_wait -= delta
	if p.main_wait > 0.0 or p.fleeing or p.parts["GUNS"] <= 0.0:
		return
	var from: Vector3 = p.position + p.forward * float(LENGTH[p.size]) * 0.4
	var s := Combat.Shot.new()
	s.mine = false
	s.friendly = k.joined != 0 and p.side == k.joined
	s.heavy = true
	s.huge = true
	s.position = from
	var aim := Vector3.ZERO
	var drift := Vector3.ZERO
	if p.provoked and enemy and from.distance_to(flight.position) < MAIN_REACH:
		aim = flight.position
		drift = flight.velocity
		s.damage = MAIN_ON_YOU
	elif p.prey != null and p.prey.alive() and p.prey.size > 0 and from.distance_to(p.prey.position) < MAIN_REACH:
		s.victim = p.prey
		aim = p.prey.position
		drift = p.prey.velocity
		s.damage = MAIN_DAMAGE[p.size]
	else:
		return
	p.main_wait = MAIN_EVERY[p.size] * _rng.randf_range(0.85, 1.15)
	s.velocity = (Combat.lead(from, aim, drift, MAIN_SPEED) - from).normalized() * MAIN_SPEED
	s.life = MAIN_REACH * 1.3 / MAIN_SPEED
	s.alien = p.faction == Tharn.CULTURE
	k.shots.append(s)
	k.events.append(["main_gun", from])


func _close_fighter(p: Combat.Pirate, from: Vector3) -> Combat.Pirate:
	var best: Combat.Pirate = null
	var best_distance := 450.0 * 450.0
	for f: Combat.Pirate in k.war_ships():
		if f.side != p.side and f.size == 0 and f.alive():
			var d := f.position.distance_squared_to(from)
			# Not always the very nearest, so the fire is spread about.
			if d < best_distance and _rng.randf() < 0.7:
				best = f
				best_distance = d
	return best


## Fighters still aboard come out one at a time, while there is a hangar to use.
func _launch(p: Combat.Pirate, delta: float) -> void:
	if p.aboard <= 0 or p.fleeing or decided != 0:
		return
	var hangar := working(p, HANGAR, p.position)
	if hangar == null:
		return
	p.launch_in -= delta
	if p.launch_in > 0.0:
		return
	p.launch_in = 5.0 if p.size == 1 else 3.0
	p.aboard -= 1
	var f := ship(p.side, 0)
	f.position = mount_at(p, hangar) - Vector3(0, 12, 0)
	f.forward = p.forward
	f.velocity = p.forward * SPEED[0]
	f.cooldown = 1.5
	k.add_war(f)


## Whether a side has had enough.
func _judge(delta: float) -> void:
	var now := [strength(1) + due[0] * WORTH[2], strength(2) + due[1] * WORTH[2]]
	for i in 2:
		var share: float = now[i] / maxf(_start[i], 0.01)
		# Not while there is help still to call.
		var waiting: bool = due[i] > 0 or _calling[i] >= 0.0 or reserve[i][0] + reserve[i][1] + reserve[i][2] > 0
		# The Tharn never run, and against them there is nowhere to run to.
		if now[i] <= 0.0 or (not waiting and not _cultures.has(Tharn.CULTURE) and (share < BROKEN_AT or (share < BREAKS_AT and now[i] < now[1 - i] * 0.75))):
			decide(2 - i)
			return
	if time > LONGEST:
		decide(1 if now[0] > now[1] else 2)


## The fight is over bar the running.
func decide(winner: int) -> void:
	if decided != 0:
		return
	decided = winner
	_calling = [-1.0, -1.0]
	for p: Combat.Pirate in k.war_ships():
		p.on_you = p.on_you and p.side == winner
		if p.side != winner:
			p.fleeing = true
			p.spool = SPOOL + _rng.randf() * 7.0
			_set_prey(p, null)
	if k.joined == winner:
		k.won = true
		k.say("THEY ARE BREAKING OFF!", 4.0)
	elif k.joined != 0:
		k.say("YOUR SIDE IS PULLING OUT", 4.0)


## Turns for its gate and flies for it. It is out of the fight once it is well
## clear. Without engines it cannot leave.
func _flee(p: Combat.Pirate, delta: float) -> void:
	var home: Vector3 = exits[p.side - 1]
	if home == Vector3.ZERO:
		home = _axis * (-1.0 if p.side == 1 else 1.0)
	var engines: bool = p.parts["ENGINES"] > 0.0
	if engines:
		_turn_to(p, home, TURN[p.size] * 1.6 * delta)
	var speed: float = SPEED[p.size] * (1.8 if engines else 0.0)
	p.velocity = p.velocity.lerp(p.forward * speed, 1.0 - exp(-0.8 * delta))
	p.position += p.velocity * delta
	p.spool -= delta
	if engines and p.spool <= 0.0 and (p.position.distance_to(k.war_at) > CLEAR or p.spool < -SEEN_OFF):
		_gone(p)


func _gone(p: Combat.Pirate) -> void:
	p.fled = true
	k.remove_war(p)


## Once one side is gone, the other does not hang about.
func _leave(delta: float, side_ships: Dictionary) -> void:
	if decided == 0:
		return
	var beaten: Array[Combat.Pirate] = side_ships[3 - decided]
	if _over > STRANDED:
		for p: Combat.Pirate in beaten:
			if p.alive() and not p.fled and p.parts["ENGINES"] <= 0.0:
				# Her crew take to the pods.
				p.parts["HULL"] = 0.0
	if beaten.any(func(p: Combat.Pirate) -> bool: return p.alive() and not p.fled):
		return
	for p: Combat.Pirate in side_ships[decided]:
		if not p.leaving:
			p.leaving = true
			p.fleeing = true
			p.spool = LINGER + _rng.randf() * 8.0
			# A ship that cannot move is taken in tow by the rest.
			if p.parts["ENGINES"] <= 0.0:
				p.parts["ENGINES"] = 1.0


## A side that is losing calls up what else it has.
func _reinforce(delta: float) -> void:
	for i in 2:
		if decided != 0:
			return
		var ships: int = reserve[i][0] + reserve[i][1] + reserve[i][2]
		if _calling[i] >= 0.0:
			_calling[i] -= delta
			if _calling[i] < 0.0:
				var force: Array = reserve[i]
				reserve[i] = [0, 0, 0]
				for kind in 3:
					arrived[i][kind] += force[kind]
				for kind in 3:
					queue[i][kind] += force[kind]
					_mix[i][kind] = maxi(_mix[i][kind], mini(force[kind], 1))
					_start[i] += force[kind] * WORTH[kind]
				_wave_in[i] = 0.0
				k.say("REINFORCEMENTS FOR %s" % Law.SHORT[_cultures[i]], 4.0)
		elif ships > 0:
			var mine := strength(i + 1)
			if mine < _start[i] * CALLS_AT and mine < strength(2 - i) * 0.9:
				_calling[i] = RESERVE_TAKES


## A ship of the fleets has been destroyed, with whatever was still aboard.
func died(p: Combat.Pirate) -> void:
	_set_prey(p, null)
	if p.faction == Tharn.CULTURE:
		# Every small pyramid in it is lost with it, and nothing is left to strip.
		for i in p.cells:
			losses.append([p.side, 0])
		return
	losses.append([p.side, p.size])
	for i in p.aboard:
		losses.append([p.side, 0])
	p.aboard = 0
	if p.size > 0:
		k.wrecks.append(wreck(p))


# --- the Tharn ---

## Small pyramids lock into big ships, and a big ship hit hard breaks apart into the
## swarm again. Every one of them is counted, whichever shape it is part of.
func _swarm(delta: float) -> void:
	var side := _cultures.find(Tharn.CULTURE) + 1
	var swarm: Array[Combat.Pirate] = []
	var locked := [0, 0, 0]
	for p: Combat.Pirate in k.war_ships():
		if p.side != side or not p.alive() or p.fleeing:
			continue
		if p.size > 0 and p.parts["HULL"] < p.full_hull * SHATTERS_AT:
			_shatter(p)
			continue
		locked[p.size] += 1
		if p.size == 0:
			swarm.append(p)
	if decided != 0:
		for p in _locking:
			p.locking = false
		_locking.clear()
		return
	if not _locking.is_empty():
		_lock_left -= delta
		if _lock_left <= 0.0:
			_lock(side)
		return
	_lock_wait -= delta
	if _lock_wait > 0.0:
		return
	_lock_wait = LOCK_EVERY
	var size := 0
	for s: int in [2, 1]:
		if locked[s] < LOCKED_MOST[s] and swarm.size() >= Tharn.LOCKED[s] + 4:
			size = s
			break
	if size == 0:
		return
	# Round one that is not under fire, the nearest to it come together.
	var calm := swarm.filter(func(p: Combat.Pirate) -> bool: return p.hits <= 0.0)
	if calm.is_empty():
		return
	var heart: Combat.Pirate = calm[_rng.randi() % calm.size()]
	swarm.sort_custom(func(a: Combat.Pirate, b: Combat.Pirate) -> bool:
		return a.position.distance_squared_to(heart.position) < b.position.distance_squared_to(heart.position))
	var at := Vector3.ZERO
	for i in Tharn.LOCKED[size]:
		_locking.append(swarm[i])
		at += swarm[i].position
	at /= Tharn.LOCKED[size]
	for p in _locking:
		p.locking = true
		p.lock_at = at
		_set_prey(p, null)
	_lock_size = size
	_lock_left = LOCK_TAKES


## Those that got there become one ship, if enough of them did.
func _lock(side: int) -> void:
	var there: Array[Combat.Pirate] = []
	for p in _locking:
		p.locking = false
		if p.alive() and not p.fled and p.position.distance_to(p.lock_at) < 150.0:
			there.append(p)
	var wanted: int = Tharn.LOCKED[_lock_size]
	_locking.clear()
	if there.size() < ceili(wanted * 0.6):
		return
	var big := ship(side, _lock_size)
	big.cells = there.size()
	big.full_hull = CELL_HULL * big.cells
	big.full_shield = CELL_SHIELD * big.cells
	big.shield = big.full_shield
	big.parts["HULL"] = big.full_hull
	big.position = there[0].lock_at
	big.forward = -_axis * (-1.0 if side == 1 else 1.0)
	for p in there:
		k.remove_war(p)
	k.add_war(big)
	k.events.append(["arrive", big.position, big])


func _shatter(p: Combat.Pirate) -> void:
	var left := clampi(ceili(p.cells * p.parts["HULL"] / p.full_hull), 1, p.cells)
	for i in p.cells - left:
		losses.append([p.side, 0])
	_set_prey(p, null)
	k.remove_war(p)
	k.events.append(["boom", p.position, p])
	var room := maxi(FIELD * 2 - k.war_ships().size(), 0)
	queue[p.side - 1][0] += maxi(left - room, 0)
	for i in mini(left, room):
		var f := ship(p.side, 0)
		var out := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		f.position = p.position + out * LENGTH[p.size] * 0.25
		f.forward = out
		f.velocity = out * SPEED[0] * 1.5
		f.cooldown = 1.5 + _rng.randf() * 2.0
		k.add_war(f)
