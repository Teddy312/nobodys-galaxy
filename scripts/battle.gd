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
const FIGHTER_ON_BIG := 3.0
const TURRET_DAMAGE := [0.0, 14.0, 22.0]   ## against another big ship
const FLAK_DAMAGE := 6.0                   ## against a fighter
const TURRET_EVERY := 2.2
const TURRET_RANGE := 900.0
const BOLT_SPEED := 420.0
const ON_YOU := 2                     ## fighters that have eyes for the pilot alone
const HUNTER_DAMAGE := 4.5            ## a fighter's hit on the pilot
const FLAK_EVERY := 1.2               ## no more than one turret bolt at the pilot in this long
const FORGETS := 6.0                  ## how fast a fighter you hit forgets about you, per second

const BREAKS_AT := 0.4                ## share of its strength a side runs at, if outmatched
const BROKEN_AT := 0.2                ## and at any odds
const LONGEST := 420.0                ## after this the weaker side gives up
const CALLS_AT := 0.65                ## share of strength that brings the reserve
const RESERVE_TAKES := 8.0
const SPOOL := 5.0                    ## seconds a ship needs before it can jump
const STRANDED := 25.0                ## a ship that cannot run is abandoned after this
const LINGER := 14.0                  ## how long the winners stay

var k: Combat
var time := 0.0
var decided := 0                      ## the winning side, once there is one
var reserve := [[0, 0, 0], [0, 0, 0]] ## [corvettes, frigates, capital ships] that may yet come
var arrived := [[0, 0, 0], [0, 0, 0]] ## and those that have
var losses: Array = []                ## [side, kind] for every ship lost, until taken
var bombarding := false               ## the attackers are firing on a station,
var target := Vector3.ZERO            ## this one
var _bombard_wait := 2.0

var _start := [0.0, 0.0]
var _calling := [-1.0, -1.0]
var _over := 0.0                      ## seconds since it was decided
var _axis := Vector3.RIGHT
var _flak_wait := 3.0
var _cultures := [0, 0]
var _number := [0, 0]
var _rng := RandomNumberGenerator.new()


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
		_muster(side, at, forces[side - 1], false)
		_start[side - 1] = strength(side)


## Puts a side's ships in the field: big ones in ranks beyond the fighting, and as
## many fighters out as not, the rest waiting in the hangars.
func _muster(side: int, at: Vector3, force: Array, jumping_in: bool) -> void:
	var toward := -1.0 if side == 1 else 1.0
	var near := _axis.cross(Vector3.UP).normalized()
	var back := at + _axis * toward * (650.0 if jumping_in else 330.0) - near * 340.0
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
			p.forward = -_axis * toward
			bigs.append(p)
			k.add_war(p)
	var fighters := int(force[0])
	var out := fighters if bigs.is_empty() else ceili(fighters * 0.6)
	for i in out:
		var p := ship(side, 0)
		p.position = at + _axis * toward * (300.0 + (i / 6) * 60.0 + (i % 6) * 14.0) \
			+ Vector3(_rng.randf_range(-130, 130), _rng.randf_range(-100, 120), _rng.randf_range(-130, 130))
		if jumping_in:
			p.position += _axis * toward * 300.0
		p.forward = -_axis * toward
		p.cooldown = 0.5 + _rng.randf() * 2.0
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
	if kind > 0:
		var places := Designs.mounts(p.faction, kind, LENGTH[kind], TURRETS[kind])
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
func damage(p: Combat.Pirate, amount: float, at: Vector3, kind := -1) -> String:
	var soaked := minf(p.shield, amount)
	p.shield -= soaked
	amount -= soaked
	if amount <= 0.0:
		return ""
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
	var gone := ""
	if hit != null:
		hit.hp = maxf(hit.hp - amount, 0.0)
		if hit.hp == 0.0:
			gone = ["TURRET", "ENGINES", "HANGAR"][hit.kind]
			k.events.append(["blast", mount_at(p, hit)])
		_tally(p)
		amount *= 0.5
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


## What a side still has to fight with.
func strength(side: int) -> float:
	var out := 0.0
	for p: Combat.Pirate in k.war_ships():
		if p.side == side and p.alive():
			out += WORTH[p.size] * (0.25 + 0.75 * p.parts["HULL"] / p.full_hull) + p.aboard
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
	_reinforce(delta)

	_flak_wait -= delta
	var on_you := 0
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
			if enemy and on_you < ON_YOU and not p.on_you and decided == 0:
				p.on_you = true
				on_you += 1
			elif not enemy:
				p.on_you = false
			_fighter(p, delta, flight, foes)
		else:
			_big(p, delta, foes, side_ships[p.side])
		if p.size > 0:
			_turrets(p, delta, flight, enemy)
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
	p.breaking -= delta
	if distance < [60.0, 110.0, 190.0][size] and p.breaking <= 0.0:
		p.breaking = [2.0, 3.0, 4.0][size]
		p.away = (-to.normalized() + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))).normalized()
	_turn_to(p, p.away if p.breaking > 0.0 else to.normalized(), TURN[0] * (1.0 if engines else 0.3) * delta)
	var speed: float = SPEED[0] * (1.0 if engines else 0.15)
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
	k.shots.append(s)
	k.events.append(["pirate_shot", s.position])
	p.burst = (p.burst + 1) % 3
	p.cooldown = 0.25 if p.burst != 0 else _rng.randf_range(1.0, 1.8)


## Big ships close to gun range and then circle, showing their side.
func _big(p: Combat.Pirate, delta: float, foes: Array[Combat.Pirate], friends: Array[Combat.Pirate]) -> void:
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
	for f: Combat.Pirate in friends + foes:
		if f == p or f.size == 0:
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


## Each turret still working fires on the big ship its own is after, or on a
## fighter that comes near.
func _turrets(p: Combat.Pirate, delta: float, flight: Flight, enemy: bool) -> void:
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
		if enemy and _flak_wait <= 0.0 and from.distance_to(flight.position) < 420.0:
			_flak_wait = FLAK_EVERY
			aim = flight.position
			drift = flight.velocity
			spread = 0.035
			s.damage = FLAK_DAMAGE
		else:
			var victim: Combat.Pirate = p.prey if p.prey != null and p.prey.alive() else null
			# Every other barrel watches for fighters.
			if victim == null or _rng.randf() < 0.3:
				victim = _close_fighter(p, from)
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
		var at := Combat.lead(from, aim, drift, BOLT_SPEED)
		at += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * from.distance_to(aim) * spread
		s.velocity = (at - from).normalized() * BOLT_SPEED
		s.life = TURRET_RANGE * 1.2 / BOLT_SPEED
		k.shots.append(s)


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
	var now := [strength(1), strength(2)]
	for i in 2:
		var share: float = now[i] / maxf(_start[i], 0.01)
		# Not while there is help still to call.
		var waiting: bool = _calling[i] >= 0.0 or reserve[i][0] + reserve[i][1] + reserve[i][2] > 0
		if now[i] <= 0.0 or (not waiting and (share < BROKEN_AT or (share < BREAKS_AT and now[i] < now[1 - i] * 0.75))):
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


## Turns for home and, once the drive is up, jumps. Without engines it cannot.
func _flee(p: Combat.Pirate, delta: float) -> void:
	var home := _axis * (-1.0 if p.side == 1 else 1.0)
	var engines: bool = p.parts["ENGINES"] > 0.0
	if engines:
		_turn_to(p, home, TURN[p.size] * 1.6 * delta)
	var speed: float = SPEED[p.size] * (1.5 if engines else 0.0)
	p.velocity = p.velocity.lerp(p.forward * speed, 1.0 - exp(-0.8 * delta))
	p.position += p.velocity * delta
	p.spool -= delta
	if engines and p.spool <= 0.0:
		_jump(p)


func _jump(p: Combat.Pirate) -> void:
	p.fled = true
	k.events.append(["jump", p.position, p])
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
				var before := strength(i + 1)
				_muster(i + 1, k.war_at, force, true)
				_start[i] += strength(i + 1) - before
				k.events.append(["arrive", k.war_at + _axis * (-1.0 if i == 0 else 1.0) * 800.0])
				k.say("REINFORCEMENTS FOR %s" % Law.SHORT[_cultures[i]], 4.0)
		elif ships > 0:
			var mine := strength(i + 1)
			if mine < _start[i] * CALLS_AT and mine < strength(2 - i) * 0.9:
				_calling[i] = RESERVE_TAKES


## A ship of the fleets has been destroyed, with whatever was still aboard.
func died(p: Combat.Pirate) -> void:
	_set_prey(p, null)
	losses.append([p.side, p.size])
	for i in p.aboard:
		losses.append([p.side, 0])
	p.aboard = 0
	if p.size > 0:
		k.wrecks.append({"position": p.position, "velocity": p.velocity * 0.4 + Vector3(0, -1.5, 0), "forward": p.forward,
			"size": p.size, "faction": p.faction, "loads": 1 if p.size == 1 else 3, "id": k.next_wreck()})
