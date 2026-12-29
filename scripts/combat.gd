## The fight: pirates, shots, missiles, shields and power.
## No scene or input code here, so it can be tested alone.
class_name Combat
extends RefCounted

const PARTS := ["HULL", "GUNS", "ENGINES"]

const SHOT_SPEED := 450.0
const SHOT_LIFE := 1.2
const SHOT_DAMAGE := 5.0
const SHOT_EVERY := 0.12
const SHOT_ENERGY := 3.5
const ASSIST_ANGLE := deg_to_rad(8.0)   ## how far off the nose aim assist still helps

const MISSILES := 6
const MISSILE_SPEED := 170.0
const MISSILE_DAMAGE := 45.0
const MISSILE_EVERY := 1.0
const MISSILE_RANGE := 600.0

const PIRATE_SPEED := 55.0
const PIRATE_TURN := 0.9
const PIRATE_RADIUS := 10.0
const PIRATE_SHOT_SPEED := 230.0
const PIRATE_SHOT_DAMAGE := 8.0
const PIRATE_RANGE := 320.0

const ESCAPE_RANGE := 750.0
const ARRIVE_AFTER := 3.0      ## seconds from first arming to the first pirates
const NEXT_WAVE_AFTER := 8.0
const RESPAWN_AFTER := 4.0


class Pirate:
	var position := Vector3.ZERO
	var forward := Vector3.BACK
	var velocity := Vector3.ZERO
	var shield := 40.0
	var parts := {"HULL": 80.0, "GUNS": 30.0, "ENGINES": 30.0}
	var cooldown := 2.0
	var burst := 0
	var breaking := 0.0      ## seconds left flying away before turning back
	var away := Vector3.ZERO

	func alive() -> bool:
		return parts["HULL"] > 0.0

	func health(part: String) -> float:
		var full := 80.0 if part == "HULL" else 30.0
		return parts[part] / full


class Shot:
	var position := Vector3.ZERO
	var velocity := Vector3.ZERO
	var life := 0.0
	var mine := true


class Missile:
	var position := Vector3.ZERO
	var velocity := Vector3.ZERO
	var target: Pirate
	var part := "HULL"
	var life := 6.0


var pirates: Array[Pirate] = []
var shots: Array[Shot] = []
var missiles: Array[Missile] = []
var target: Pirate = null
var part := 0                 ## index into PARTS that our weapons aim for
var shield := 100.0
var hull := 100.0
var energy := 100.0
var ammo := MISSILES
var wave := 0
var countdown := -1.0         ## seconds until pirates arrive; below zero means none on the way
var lost := 0.0               ## seconds left after losing the ship
var ambush := 0               ## pirates lying in wait for cargo; they can be outrun
var gun_power := 1.0          ## from upgrades
var shield_power := 1.0
var message := ""
## [name, position, ...] for the view, the speakers and the phone to react to.
## "hit" gives the direction the shot came from and whether it reached the hull.
var events: Array = []

var _shot_wait := 0.0
var _missile_wait := 0.0
var _since_hit := 10.0
var _message_time := 0.0
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 11) -> void:
	_rng.seed = seed_value


func say(text: String, seconds := 3.0) -> void:
	message = text
	_message_time = seconds


## Arming the first time draws the pirates in.
func provoke() -> void:
	if countdown < 0.0 and pirates.is_empty() and lost <= 0.0:
		countdown = ARRIVE_AFTER


## Pirates who spotted your cargo. Fight them or run.
func lie_in_wait(count: int) -> bool:
	if countdown >= 0.0 or fighting() or lost > 0.0:
		return false
	ambush = count
	countdown = ARRIVE_AFTER
	say("CONTACTS! ARM OR RUN", ARRIVE_AFTER)
	return true


## The ship has docked: pirates give up, and the same wave waits for the next time you arm.
func leave() -> void:
	if not pirates.is_empty() and ambush == 0:
		wave -= 1
	ambush = 0
	pirates.clear()
	shots.clear()
	missiles.clear()
	events.clear()
	target = null
	countdown = -1.0
	message = ""


## The hangar crew put the ship back as new.
func repair() -> void:
	shield = 100.0
	hull = 100.0
	energy = 100.0
	ammo = MISSILES


func fighting() -> bool:
	return not pirates.is_empty()


func spawn_wave(flight: Flight) -> void:
	countdown = -1.0
	shield = 100.0
	energy = 100.0
	# Damage and spent missiles stay until a mechanic sees to them.
	if ambush == 0:
		wave += 1
	var count := ambush if ambush > 0 else mini(wave + 1, 4)
	for i in count:
		var p := Pirate.new()
		var spread := Vector3((i - (count - 1) / 2.0) * 0.22, _rng.randf_range(-0.2, 0.2), 0.0)
		p.position = flight.position + (flight.basis * (Vector3.FORWARD + spread)).normalized() * _rng.randf_range(380.0, 460.0)
		p.forward = (flight.position - p.position).normalized()
		p.cooldown = 2.0 + i * 0.7
		pirates.append(p)
	target = pirates[0]
	part = 0
	say("%d PIRATES!" % count)
	events.append(["wave", flight.position])


## Where to shoot so a shot of this speed meets something that keeps moving.
static func lead(from: Vector3, at: Vector3, velocity: Vector3, speed: float) -> Vector3:
	var time := from.distance_to(at) / speed
	for i in 3:
		time = from.distance_to(at + velocity * time) / speed
	return at + velocity * time


## The pirate closest to where the nose points.
func nearest_to_nose(flight: Flight) -> Pirate:
	var best: Pirate = null
	var best_angle := INF
	for p in pirates:
		var angle := flight.forward().angle_to(p.position - flight.position)
		if angle < best_angle:
			best = p
			best_angle = angle
	return best


func next_part() -> void:
	part = (part + 1) % PARTS.size()


## The way a shot leaves the guns: straight ahead, or bent onto a pirate close to the nose.
func aim(flight: Flight) -> Vector3:
	var forward := flight.forward()
	var best := forward
	var best_angle := ASSIST_ANGLE
	for p in pirates:
		var to := (lead(flight.position, p.position, p.velocity, SHOT_SPEED) - flight.position).normalized()
		var angle := forward.angle_to(to)
		# The chosen target wins whenever it is inside the cone.
		if angle < best_angle or (p == target and angle < ASSIST_ANGLE):
			best = to
			best_angle = angle
			if p == target:
				break
	return best


func can_launch(flight: Flight) -> bool:
	return lost <= 0.0 and ammo > 0 and _missile_wait <= 0.0 and target != null \
		and flight.position.distance_to(target.position) < MISSILE_RANGE


func launch(flight: Flight) -> bool:
	if not can_launch(flight):
		return false
	var m := Missile.new()
	m.position = flight.position + flight.basis * Vector3(0, -3, -4)
	m.velocity = flight.forward() * MISSILE_SPEED
	m.target = target
	m.part = PARTS[part]
	missiles.append(m)
	ammo -= 1
	_missile_wait = MISSILE_EVERY
	events.append(["missile", m.position])
	return true


## power is [weapons, shields, engines], 0 to 4 pips each.
## rocks are anything with a position and a scale; they stop shots.
## Lets a message run out while the fighting is paused.
func fade_message(delta: float) -> void:
	_message_time -= delta
	if _message_time <= 0.0:
		message = ""


func step(delta: float, flight: Flight, firing: bool, power: Array, rocks: Array = []) -> void:
	_message_time -= delta
	if _message_time <= 0.0:
		message = ""
	if lost > 0.0:
		lost -= delta
		if lost <= 0.0:
			# The pilot got out; a new ship, and the same pirates' friends come again.
			if ambush == 0:
				wave -= 1
				countdown = NEXT_WAVE_AFTER
			ambush = 0
			shield = 100.0
			hull = 100.0
			energy = 100.0
			ammo = MISSILES
		return
	if countdown >= 0.0:
		countdown -= delta
		if countdown < 0.0:
			spawn_wave(flight)

	_since_hit += delta
	if _since_hit > 2.0:
		shield = minf(shield + power[1] * 4.0 * delta, 100.0)
	energy = minf(energy + (8.0 + power[0] * 10.0) * delta, 100.0)
	_shot_wait -= delta
	_missile_wait -= delta
	if firing and _shot_wait <= 0.0 and energy >= SHOT_ENERGY:
		_fire(flight)

	for p in pirates:
		_fly(p, delta, flight, rocks)
	_move_shots(delta, flight, power, rocks)
	_move_missiles(delta)
	_bury()
	_give_up(flight)


## Ambushers left far enough behind stop following.
func _give_up(flight: Flight) -> void:
	if ambush == 0 or pirates.is_empty():
		return
	for p in pirates:
		if flight.position.distance_to(p.position) < ESCAPE_RANGE:
			return
	pirates.clear()
	missiles.clear()
	target = null
	ambush = 0
	say("YOU LOST THEM")


func _fire(flight: Flight) -> void:
	_shot_wait = SHOT_EVERY
	energy -= SHOT_ENERGY
	var dir := aim(flight)
	for side in [-1.0, 1.0]:
		var s := Shot.new()
		s.position = flight.position + flight.basis * Vector3(side * 4.0, -3.0, -4.0)
		# The two guns meet in the middle, at the range of whatever they aim at.
		var reach := 200.0 if target == null else clampf(flight.position.distance_to(target.position), 40.0, 400.0)
		s.velocity = (flight.position + dir * reach - s.position).normalized() * SHOT_SPEED
		s.life = SHOT_LIFE
		shots.append(s)
	events.append(["shot", flight.position])


func _fly(p: Pirate, delta: float, flight: Flight, rocks: Array) -> void:
	var to := flight.position - p.position
	var distance := to.length()
	var engines: bool = p.parts["ENGINES"] > 0.0
	p.breaking -= delta
	if distance < 70.0 and p.breaking <= 0.0:
		p.breaking = 2.2
		p.away = (-to.normalized() + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))).normalized()
	var wanted := p.away if p.breaking > 0.0 else to.normalized()
	var angle := p.forward.angle_to(wanted)
	if angle > 0.001:
		var turn := PIRATE_TURN * (1.0 if engines else 0.3) * delta
		var axis := p.forward.cross(wanted)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
		p.forward = p.forward.rotated(axis, minf(angle, turn)).normalized()
	var speed := PIRATE_SPEED * (1.0 if engines else 0.15)
	# Ones left far behind hurry back into the fight.
	if engines and distance > 500.0 and ambush == 0:
		speed *= 2.0
	p.velocity = p.velocity.lerp(p.forward * speed, 1.0 - exp(-1.5 * delta))
	p.position += p.velocity * delta
	for rock in rocks:
		var reach: float = rock.scale.x + PIRATE_RADIUS
		var off: Vector3 = p.position - rock.position
		if off.length_squared() < reach * reach:
			p.position = rock.position + off.normalized() * reach

	p.cooldown -= delta
	var aimed := p.forward.angle_to(to) < deg_to_rad(22.0)
	if p.parts["GUNS"] > 0.0 and p.cooldown <= 0.0 and distance < PIRATE_RANGE and aimed:
		var s := Shot.new()
		s.mine = false
		s.position = p.position + p.forward * 8.0
		var spot := lead(s.position, flight.position, flight.velocity, PIRATE_SHOT_SPEED)
		spot += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * distance * 0.018
		s.velocity = (spot - s.position).normalized() * PIRATE_SHOT_SPEED
		s.life = 2.0
		shots.append(s)
		events.append(["pirate_shot", s.position])
		# Three quick shots, then a pause.
		p.burst = (p.burst + 1) % 3
		p.cooldown = 0.25 if p.burst != 0 else _rng.randf_range(1.0, 1.8)


## True if the line from a to b passes within radius of the point.
static func _crosses(a: Vector3, b: Vector3, point: Vector3, radius: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(point, a, b).distance_squared_to(point) <= radius * radius


func _move_shots(delta: float, flight: Flight, power: Array, rocks: Array) -> void:
	var kept: Array[Shot] = []
	for s in shots:
		var from := s.position
		s.position += s.velocity * delta
		s.life -= delta
		var spent := s.life <= 0.0
		if s.mine:
			for p in pirates:
				if p.alive() and _crosses(from, s.position, p.position, PIRATE_RADIUS):
					var damage: float = SHOT_DAMAGE * (0.5 + 0.25 * power[0]) * gun_power
					hurt(p, damage, PARTS[part] if p == target else "HULL")
					events.append(["spark", s.position, p])
					spent = true
					break
		elif _crosses(from - flight.velocity * delta, s.position, flight.position, 5.0):
			hurt_player(PIRATE_SHOT_DAMAGE, -s.velocity.normalized())
			spent = true
		if not spent:
			for rock in rocks:
				if _crosses(from, s.position, rock.position, rock.scale.x * 0.9):
					events.append(["spark", s.position])
					spent = true
					break
		if not spent:
			kept.append(s)
	shots = kept


func _move_missiles(delta: float) -> void:
	var kept: Array[Missile] = []
	for m in missiles:
		m.life -= delta
		if m.target != null and m.target.alive():
			var wanted := (m.target.position - m.position).normalized() * MISSILE_SPEED
			m.velocity = m.velocity.lerp(wanted, 1.0 - exp(-4.0 * delta))
		var from := m.position
		m.position += m.velocity * delta
		if m.target != null and m.target.alive() and _crosses(from, m.position, m.target.position, PIRATE_RADIUS + 2.0):
			hurt(m.target, MISSILE_DAMAGE * gun_power, m.part)
			events.append(["blast", m.position])
		elif m.life > 0.0:
			kept.append(m)
	missiles = kept


## Shields soak damage first. A hit on guns or engines also dents the hull a little.
func hurt(p: Pirate, damage: float, where: String) -> void:
	var soaked := minf(p.shield, damage)
	p.shield -= soaked
	damage -= soaked
	if damage <= 0.0:
		return
	if where != "HULL" and p.parts[where] > 0.0:
		p.parts[where] = maxf(p.parts[where] - damage, 0.0)
		if p.parts[where] == 0.0:
			say("%s DESTROYED" % where, 2.0)
		damage *= 0.35
	p.parts["HULL"] = maxf(p.parts["HULL"] - damage, 0.0)


func hurt_player(damage: float, from := Vector3.ZERO) -> void:
	if lost > 0.0:
		return
	_since_hit = 0.0
	# Better shields lose less for the same hit.
	var soaked := minf(shield * shield_power, damage)
	var had_shield := shield > 0.0
	shield = maxf(shield - soaked / shield_power, 0.0)
	hull = maxf(hull - (damage - soaked), 0.0)
	events.append(["hit", from, damage > soaked])
	if had_shield and shield <= 0.0:
		events.append(["shield_down", from])
	if hull <= 0.0:
		lost = RESPAWN_AFTER
		events.append(["lost", Vector3.ZERO])
		pirates.clear()
		shots.clear()
		missiles.clear()
		target = null
		say("SHIP LOST. YOU GOT OUT.", RESPAWN_AFTER)


func _bury() -> void:
	if pirates.is_empty():
		return
	var kept: Array[Pirate] = []
	for p in pirates:
		if p.alive():
			kept.append(p)
		else:
			events.append(["boom", p.position])
	pirates = kept
	if target != null and not target.alive():
		target = null
	if target == null and not pirates.is_empty():
		target = pirates[0]
	if pirates.is_empty():
		# An ambush is one fight; pirates you called out keep coming.
		countdown = NEXT_WAVE_AFTER if ambush == 0 else -1.0
		ambush = 0
		say("PIRATES DOWN!", 4.0)
