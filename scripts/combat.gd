## The fight: pirates, shots, missiles, shields and power.
## No scene or input code here, so it can be tested alone.
class_name Combat
extends RefCounted

const PARTS := ["HULL", "GUNS", "ENGINES"]
const BIG_PARTS := ["HULL", "GUNS", "ENGINES", "HANGAR"]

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
## Size counts. Classes: small (fighters), medium (gunships), large (frigates) and
## capital. What share of a gun gets through: [the shooter's class][the target's].
enum Class { SMALL, MEDIUM, LARGE, CAPITAL }
const ARMOUR := [[1.0, 0.7, 0.1, 0.06], [1.0, 1.0, 0.6, 0.25], [1.0, 1.0, 1.0, 0.6], [1.0, 1.0, 1.0, 1.0]]
const GUNSHIP_SHIELD := 140.0
const GUNSHIP_HULL := 300.0
const GUNSHIP_PART := 60.0
const GUNSHIP_SPEED := 0.8        ## of a fighter's
const GUNSHIP_TURN := 0.7
const GUNSHIP_RADIUS := 17.0
const GUNSHIP_LENGTH := 44.0
const GUNSHIP_DAMAGE := 2.5       ## a hit from its guns, against a fighter's
const GUNSHIP_RECHARGE := 3.0     ## shield a second
const GUNSHIP_WARNING := 6.0      ## seconds to think it over before one arrives
const PREY_DAMAGE := 6.0       ## a hauler is big and takes a while to break up
const RAIDERS := 3
const PATROL_SHIELD := 80.0
const PATROL_HULL := 110.0
## Shield and hull of the station's ships: shuttle, escort, freighter, hauler.
const CIVIL := [[20.0, 50.0], [40.0, 80.0], [40.0, 160.0], [60.0, 200.0]]
const PATROL_SPEED := 45.0           ## m/s, the guard on its rounds


const GUARD_RADIUS := 20.0     ## a navy corvette on watch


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
	var radius := PIRATE_RADIUS
	var full_shield := 40.0
	var full_hull := 80.0
	var faction := -1        ## -1 is a pirate
	var patrol := false      ## Kestrel's law, not a pirate
	var civil: Traffic.Ship  ## set for the station's own traffic
	var name := ""
	var hits := 0.0          ## damage taken from the player
	var by_you := 0.0        ## and from you and your wing together, never forgotten
	var charged := false     ## the player has been fined for attacking this one
	var raid := false        ## one of the pirates attacking a hauler
	var band := -1           ## the pirate band it belongs to
	var number := 0          ## and which of its ships it is
	var prey: Pirate         ## the hauler it is after
	var trader: Trade.Hauler ## set for a hauler met on its run
	var side := 0            ## in a war skirmish: 1 attacks, 2 defends
	var home := Vector3.ZERO ## where a war fighter circles with nobody to chase
	var wing_id := -1        ## the market's number for a ship of your wing
	var miner := false       ## and it is a mining ship, drawn as one
	var navy := -1           ## a warship on guard: its number in its power's home navy,
	var power := -1          ## that power,
	var key := ""            ## its berth in the market's books
	var march := -1          ## the travelling fleet it belongs to (see Campaign)
	var orbit := {}          ## and what it goes round: "centre", "round", "place"
	var look := -1           ## in whose shapes, when it is
	# The rest are for the war fleets (see Battle).
	var size := 0            ## 0 fighter, 1 frigate, 2 capital ship
	var gunship := false     ## a medium ship: flies like a fighter, takes far more killing
	var full_part := 30.0
	var provoked := false    ## a big ship that has lost parts to the pilot
	var soak := 0.0          ## small-arms fire a big ship shrugs off, refilled each second
	var main_wait := 4.0     ## seconds until its main gun is ready
	var hold := 0.0          ## seconds it holds fire after jumping in
	var mounts: Array = []   ## a big ship's turrets, engines and hangar
	var aboard := 0          ## fighters still in its hangar
	var launch_in := 0.0
	var think := 0.0
	var hunted := 0          ## how many are after it
	var on_you := false      ## after the pilot and nobody else
	var fleeing := false
	var leaving := false
	var fled := false
	var spool := 0.0
	# And these for the Tharn, who lock together and break apart (see Battle).
	var cells := 1           ## small pyramids in this ship
	var locking := false     ## on its way to lock on with others
	var lock_at := Vector3.ZERO

	func alive() -> bool:
		return parts["HULL"] > 0.0

	func health(part: String) -> float:
		var full := full_hull if part == "HULL" else full_part
		return parts[part] / full


class Shot:
	var position := Vector3.ZERO
	var velocity := Vector3.ZERO
	var life := 0.0
	var mine := true
	var victim: Pirate          ## who else it can hit, when it is not after you
	var friendly := false       ## fired by someone on your side
	var damage := PIRATE_SHOT_DAMAGE
	var heavy := false          ## a big gun
	var bombard := false        ## meant for a station
	var wing := false           ## fired by one of your own ships
	var huge := false           ## a main gun
	var power := 1.0         ## of the gun it came from
	var alien := false       ## fired by the Tharn


class Missile:
	var position := Vector3.ZERO
	var velocity := Vector3.ZERO
	var target: Pirate
	var part := "HULL"
	var life := 6.0


var pirates: Array[Pirate] = []      ## everyone who is after you: pirates or a patrol
var civilians: Array[Pirate] = []    ## ships outside the station that mind their own business
var convoy: Pirate                   ## a hauler out on its run, when you are there
var allies: Array[Pirate] = []       ## fighting on your side
var wing: Array[Pirate] = []         ## your own ships, flying with you
var wing_order := 1                  ## 0 attack, 1 defend, 2 hold
var wing_lost: Array[int] = []       ## numbers of those shot down, until taken
var neutrals: Array[Pirate] = []     ## a skirmish you have not joined
var hulls: Array = []                ## warships only passing: {position, forward, faction, side, size}
var guards: Array[Pirate] = []       ## frigates and capital ships on watch, each a navy's own
var _guns: Battle                    ## what works their turrets and takes their damage
var _patrolled := 0.0                ## how long the guard has been going round
var fight: Battle                    ## the war fleets' fight, while there is one
var wrecks: Array = []               ## what is left of big ships: {position, velocity, forward, size, faction, loads, id}
var war_at := Vector3.ZERO
var _wreck_no := 0
var _hull_no := 100
var battle := false                  ## there are war fleets here
var joined := 0                      ## the side you fight for, 1 or 2; 0 for none
var won := false
var hold_fire := false               ## the patrol is waiting for an answer
var _known := {}                     ## Traffic.Ship -> Pirate, so damage sticks
var _lost_to_patrol := false
var shots: Array[Shot] = []
var missiles: Array[Missile] = []
var target: Pirate = null
var part := 0                 ## index into PARTS that our weapons aim for
var shield := 100.0
var hull := 100.0
var invulnerable := false  ## set from the debug menu
var energy := 100.0
var ammo := MISSILES
var wave := 0
var countdown := -1.0         ## seconds until pirates arrive; below zero means none on the way
var lost := 0.0               ## seconds left after losing the ship
var ambush := 0               ## pirates lying in wait for cargo; they can be outrun
var band: Pirates.Band        ## whose they are
var gun_power := 1.0          ## from upgrades
var shield_power := 1.0
var taken := 1.0              ## share of a hit a hull this size feels
var size_class := Class.SMALL ## of the ship you are flying
var grand_entry := false      ## capital ships jump in a little after a battle is found
var _gunship_due := false     ## the ambush on its way has a gunship in it
## The two guns, left and right: damage, seconds between shots and reach, against the usual.
var guns: Array = [{"damage": 1.0, "every": 1.0, "reach": 1.0}, {"damage": 1.0, "every": 1.0, "reach": 1.0}]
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


static func class_of(p: Pirate) -> int:
	if p.gunship:
		return Class.MEDIUM
	return [Class.SMALL, Class.LARGE, Class.CAPITAL][p.size]


static func make_gunship(p: Pirate) -> void:
	p.gunship = true
	p.full_shield = GUNSHIP_SHIELD
	p.shield = GUNSHIP_SHIELD
	p.full_hull = GUNSHIP_HULL
	p.full_part = GUNSHIP_PART
	p.parts = {"HULL": GUNSHIP_HULL, "GUNS": GUNSHIP_PART, "ENGINES": GUNSHIP_PART}
	p.radius = GUNSHIP_RADIUS


## Arming the first time draws the pirates in.
func provoke() -> void:
	if countdown < 0.0 and pirates.is_empty() and lost <= 0.0 and not battle:
		countdown = ARRIVE_AFTER


## Pirates who spotted your cargo. Fight them or run.
func lie_in_wait(count: int, whose: Pirates.Band = null) -> bool:
	if countdown >= 0.0 or fighting() or lost > 0.0 or battle:
		return false
	ambush = count
	band = whose
	_gunship_due = whose != null and whose.has_gunship()
	countdown = GUNSHIP_WARNING if _gunship_due else ARRIVE_AFTER
	say("GUNSHIP AMONG THEM! ARM OR RUN" if _gunship_due else "CONTACTS! ARM OR RUN", countdown)
	return true


## Keeps the station's ships that are out in the open where they really are.
func watch(traffic: Traffic, mouth: Vector3, delta: float, about: Array = []) -> void:
	civilians.clear()
	for ship in traffic.ships:
		if ship.state == Traffic.State.AWAY:
			_known.erase(ship)
			continue
		if ship.position.z >= 0.0:
			continue
		var p: Pirate = _known.get(ship)
		if p == null:
			p = _civilian(ship, mouth + ship.position)
		var at := mouth + ship.position
		p.velocity = -ship.basis.z * ship.speed
		p.forward = -ship.basis.z
		p.position = at
		civilians.append(p)
	# The traffic of the system, which is measured as you are, not from the door.
	for ship: Traffic.Ship in about:
		var p: Pirate = _known.get(ship)
		if p == null:
			p = _civilian(ship, ship.position)
		p.velocity = -ship.basis.z * ship.speed
		p.forward = -ship.basis.z
		p.position = ship.position
		civilians.append(p)
	if convoy != null:
		convoy.position += convoy.velocity * delta
		civilians.append(convoy)
	if target != null and target.civil != null and not civilians.has(target):
		target = pirates[0] if not pirates.is_empty() else null


func _civilian(ship: Traffic.Ship, at: Vector3) -> Pirate:
	var p := Pirate.new()
	p.civil = ship
	p.name = ship.name
	p.faction = ship.faction
	p.radius = Traffic.RADIUS[ship.kind]
	p.full_shield = CIVIL[ship.kind][0]
	p.full_hull = CIVIL[ship.kind][1]
	p.shield = p.full_shield
	p.parts["HULL"] = p.full_hull
	p.position = at
	if ship.guard:
		p.radius = GUARD_RADIUS
		p.full_shield *= 2.0
		p.shield = p.full_shield
		p.full_hull *= 2.0
		p.parts["HULL"] = p.full_hull
	_known[ship] = p
	return p


## A ship that has gone on its way is forgotten.
func drop(ship: Traffic.Ship) -> void:
	var p: Pirate = _known.get(ship)
	if p == null:
		return
	civilians.erase(p)
	_known.erase(ship)
	if target == p:
		target = pirates[0] if not pirates.is_empty() else null


## Nobody here remembers you: these are other ships.
func forget() -> void:
	_known.clear()
	civilians.clear()


## The bill is settled: attacking any of them again is a new offence.
func forgive() -> void:
	for p: Pirate in _known.values():
		p.charged = false
		p.hits = 0.0
	_calm()


func _calm() -> void:
	for p in guards:
		p.charged = false
		p.provoked = false
		p.hits = 0.0


## Everything a shot can hit.
func everyone() -> Array[Pirate]:
	var all: Array[Pirate] = pirates.duplicate()
	all.append_array(civilians)
	all.append_array(guards)
	return all


func raiding() -> bool:
	return pirates.any(func(p: Pirate) -> bool: return p.raid)


## Every ship of the two war fleets still in the field.
func war_ships() -> Array[Pirate]:
	var out: Array[Pirate] = []
	for list: Array[Pirate] in [allies, neutrals, pirates]:
		for p in list:
			if p.side > 0:
				out.append(p)
	return out


func add_war(p: Pirate) -> void:
	if joined == 0:
		neutrals.append(p)
	elif p.side == joined:
		allies.append(p)
	else:
		pirates.append(p)


func remove_war(p: Pirate) -> void:
	allies.erase(p)
	neutrals.erase(p)
	pirates.erase(p)
	if target == p:
		target = null if pirates.is_empty() else pirates[0]


func next_wreck() -> int:
	_wreck_no += 1
	return _wreck_no


## Warships that are only passing, or standing guard: hulls with nobody to fight.
## Each row is {"at", "heading", "faction", "force": [corvettes, frigates, capital ships]},
## and "round" if they are on guard: then "at" is what they circle, that far out.
## "ships" are warships on guard that are really there, and can be fought:
## [{"id", "power", "size", "key"}].
func set_fleets(rows: Array) -> void:
	if battle:
		return
	hulls.clear()
	var had := {}
	for p in guards:
		had[p.navy] = p
	guards.clear()
	for row: Dictionary in rows:
		var ahead: Vector3 = (row.heading as Vector3).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		var spots: Array = []
		for i in mini(row.force[2], 1):
			spots.append([Vector3.ZERO, 2])
		for i in mini(row.force[1], 2):
			spots.append([side * (-1.0 if i == 0 else 1.0) * 170.0 - ahead * 80.0, 1])
		for i in mini(row.force[0], 4):
			spots.append([side * (i - 1.5) * 80.0 - ahead * 200.0 + Vector3(0, 60, 0), 0])
		for spot: Array in spots:
			_hull_no += 1
			var hull := {"position": (row.at as Vector3) + spot[0], "forward": ahead, "faction": row.faction,
				"side": 0, "size": spot[1], "id": _hull_no}
			if row.has("round"):
				var off: Vector3 = spot[0]
				# Its place in the formation: to the side, above, ahead.
				hull.merge({"centre": row.at, "round": row.round, "place": Vector3(off.dot(side), off.y, off.dot(ahead))})
			hulls.append(hull)
		var frigates := 0
		var capitals := 0
		var fighters := 0
		for ship: Dictionary in row.get("ships", []):
			var off := Vector3.ZERO
			if ship.size == 1:
				off = side * (-170.0 if frigates % 2 == 0 else 170.0) * (1 + frigates / 2) - ahead * 80.0
				frigates += 1
			elif ship.size == 2:
				off = -ahead * 260.0 * capitals
				capitals += 1
			else:
				off = side * (-210.0 + 60.0 * (fighters % 8)) + Vector3.UP * (-60.0 + 30.0 * (fighters % 5)) + ahead * (140.0 + 50.0 * (fighters / 8))
				fighters += 1
			var p: Pirate = had.get(ship.id)
			if p == null:
				p = _gunnery().guard(row.faction, ship.size)
			p.navy = ship.id
			p.power = ship.power
			p.march = ship.get("march", -1)
			p.key = ship.key
			p.orbit = {"centre": row.at, "round": row.round, "place": Vector3(off.dot(side), off.y, off.dot(ahead))}
			guards.append(p)
	if target != null and target.navy >= 0 and not guards.has(target):
		target = null if pirates.is_empty() else pirates[0]
	patrol(0.0)


func _gunnery() -> Battle:
	if _guns == null:
		_guns = Battle.new(self, _rng.randi())
	return _guns


## Who reckons up damage to a big ship.
func _reckoner(p: Pirate) -> Battle:
	return _gunnery() if p.navy >= 0 else fight


## Guard ships leave you be until you have been warned and gone on firing.
func _guard_step(delta: float, flight: Flight) -> void:
	var gunner: Pirate = null
	for p in guards:
		p.soak = minf(p.soak + Battle.SOAK[p.size] * delta, Battle.SOAK[p.size])
		if p.charged and p.size > 0 and (gunner == null or p.position.distance_squared_to(flight.position) \
				< gunner.position.distance_squared_to(flight.position)):
			gunner = p
	if gunner != null:
		_gunnery().defend(gunner, delta, flight)


## Ships on guard never lie still: they go round and round what they are guarding.
func patrol(delta: float) -> void:
	_patrolled += delta
	for h: Dictionary in hulls:
		if not h.has("round"):
			continue
		var going := _going_round(h)
		h.position = going[0]
		h.forward = going[1]
	for p in guards:
		var going := _going_round(p.orbit)
		p.position = going[0]
		p.forward = going[1]
		p.velocity = p.forward * PATROL_SPEED


## Where a ship on guard is now, and which way it heads: [position, forward].
func _going_round(h: Dictionary) -> Array:
	var at: Vector3 = h.place
	var far: float = h.round
	var a := (_patrolled * PATROL_SPEED + at.z) / far
	var out := Vector3(cos(a), 0, sin(a))
	return [(h.centre as Vector3) + out * (far + at.x) + Vector3(0, at.y, 0), Vector3(-sin(a), 0, cos(a))]


## Two war fleets meet around `at`, lined up along `axis`: the attackers at one end
## and the defenders at the other. `cultures` is [attackers, defenders].
## Each force is [corvettes, frigates, capital ships], and every one of them is there.
## The reserves are what each side can still call up.
func open_battle(at: Vector3, axis: Vector3, cultures: Array, forces: Array = [[12, 2, 1], [12, 2, 1]],
		reserves: Array = [[0, 0, 0], [0, 0, 0]]) -> void:
	close_battle()
	leave()
	hulls.clear()
	guards.clear()
	battle = true
	war_at = at
	fight = Battle.new(self, _rng.randi())
	fight.staged = grand_entry
	fight.open(at, axis.normalized(), cultures, forces, reserves)


## Takes a side: theirs stop being bystanders.
func join(side: int) -> void:
	if not battle or joined != 0 or fight.decided != 0:
		return
	joined = side
	var all: Array[Pirate] = neutrals.duplicate()
	neutrals.clear()
	for p in all:
		add_war(p)
	shield = 100.0
	energy = 100.0
	target = nearest_of(pirates, war_at)
	part = 0
	events.append(["wave", war_at])


static func nearest_of(list: Array[Pirate], from: Vector3) -> Pirate:
	var best: Pirate = null
	for p in list:
		if best == null or from.distance_squared_to(p.position) < from.distance_squared_to(best.position):
			best = p
	return best


## Positions are now measured from somewhere else.
func shift_war(by: Vector3) -> void:
	war_at += by
	if fight != null:
		fight.target += by
	for p in allies + neutrals + wing:
		p.position += by
	for p in allies + neutrals + pirates + wing:
		p.home += by
	for p in guards:
		p.position += by
		p.orbit.centre += by
	for h: Dictionary in hulls + wrecks:
		h.position += by
		if h.has("centre"):
			h.centre += by


## The big ships are solid: where the ship has to be to stay outside them, or
## Vector3.ZERO when it is clear.
func hull_bounce(at: Vector3) -> Vector3:
	var solid: Array = []      # [position, forward, half length, reach]
	for h: Dictionary in hulls:
		solid.append([h.position, h.forward, 60.0 * h.size, 17.0 * h.size])
	for p in war_ships() + guards:
		if p.size > 0:
			solid.append([p.position, p.forward, Battle.LENGTH[p.size] * 0.45, Battle.GIRTH[p.size]])
	for w: Dictionary in wrecks:
		solid.append([w.position, w.forward, Battle.LENGTH[w.size] * 0.3, Battle.GIRTH[w.size] * 0.7])
	for row: Array in solid:
		var long: Vector3 = row[1] * row[2]
		var middle: Vector3 = Geometry3D.get_closest_point_to_segment(at, row[0] - long, row[0] + long)
		if at.distance_to(middle) < row[3]:
			return middle + (at - middle).normalized() * row[3]
	return Vector3.ZERO


## The fleets are gone, or you have left them behind. The wrecks stay.
func close_battle() -> void:
	if not battle:
		return
	battle = false
	joined = 0
	won = false
	allies.clear()
	neutrals.clear()
	hulls.clear()
	pirates = pirates.filter(func(p: Pirate) -> bool: return p.side == 0)
	shots = shots.filter(func(s: Shot) -> bool: return s.victim == null or s.victim.side == 0)
	if target != null and target.side != 0:
		target = null


func _war_step(delta: float, flight: Flight) -> void:
	if not battle:
		return
	fight.step(delta, flight)
	for p in wing:
		if p.prey != null and not p.prey.alive():
			p.prey = null
	if joined != 0 and (target == null or target.side == joined) and not pirates.is_empty():
		target = nearest_of(pirates, flight.position)
	if fight.decided != 0 and war_ships().is_empty():
		close_battle()


## A hauler on its run, with pirates on it if it is being attacked.
func meet(h: Trade.Hauler, at: Vector3, heading: Vector3, attacked: bool, whose: Pirates.Band = null) -> void:
	var p := Pirate.new()
	var ship := Traffic.Ship.new()
	ship.kind = 3
	ship.name = h.name
	ship.faction = h.faction
	if h is Market.Ship:
		ship.miner = h.job == Market.Job.MINER
		ship.faction = Market.look(h)
	p.civil = ship
	p.trader = h
	p.name = h.name
	p.faction = h.faction
	p.radius = Traffic.RADIUS[3]
	p.full_shield = CIVIL[3][0]
	p.full_hull = CIVIL[3][1]
	p.shield = p.full_shield
	p.parts["HULL"] = p.full_hull
	p.position = at
	p.forward = heading.normalized()
	p.velocity = p.forward * 12.0
	convoy = p
	civilians.append(p)
	if not attacked:
		return
	countdown = -1.0
	ambush = 0
	var side := p.forward.cross(Vector3.UP).normalized()
	for i in (RAIDERS if whose == null else mini(RAIDERS, whose.ships.size())):
		var raider := Pirate.new()
		raider.raid = true
		raider.prey = p
		raider.position = at + side * [-180.0, 180.0, 40.0][i] + Vector3(0, [40.0, 40.0, -150.0][i], 0)
		raider.forward = (at - raider.position).normalized()
		raider.cooldown = 1.0 + i * 0.7
		if whose != null:
			_crew(raider, whose, i)
		pirates.append(raider)
	target = pirates[0]
	part = 0
	events.append(["wave", at])


## The player has left the hauler behind.
func part_company() -> void:
	if convoy == null:
		return
	civilians.erase(convoy)
	pirates = pirates.filter(func(p: Pirate) -> bool: return not p.raid)
	if target == convoy or (target != null and target.raid):
		target = null
	convoy = null


func patrolled() -> bool:
	return pirates.any(func(p: Pirate) -> bool: return p.patrol)


## Kestrel's patrol arrives from the given places.
func call_patrol(from: Array, at: Vector3) -> void:
	for spot: Vector3 in from:
		var p := Pirate.new()
		p.patrol = true
		p.faction = Law.LAWGIVER
		p.name = "PATROL %d" % (pirates.size() + 1)
		p.full_shield = PATROL_SHIELD
		p.shield = PATROL_SHIELD
		p.full_hull = PATROL_HULL
		p.parts["HULL"] = PATROL_HULL
		p.position = spot
		p.forward = (at - spot).normalized()
		p.cooldown = 1.5 + pirates.size() * 0.6
		pirates.append(p)
	if target == null:
		target = pirates[0]
	events.append(["wave", at])


func stand_down() -> void:
	var kept: Array[Pirate] = []
	for p in pirates:
		if not p.patrol:
			kept.append(p)
	pirates = kept
	hold_fire = false
	shots = shots.filter(func(s: Shot) -> bool: return s.mine)
	if target != null and target.patrol:
		target = null


## The ship has docked: pirates give up, and the same wave waits for the next time you arm.
func leave() -> void:
	if ambush == 0 and pirates.any(func(p: Pirate) -> bool: return not p.patrol and not p.raid and p.side == 0):
		wave -= 1
	close_battle()
	wrecks.clear()
	hold_fire = false
	civilians.clear()
	# The guard is still on watch, but whatever was between you is over.
	_calm()
	convoy = null
	ambush = 0
	_gunship_due = false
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
		if ambush > 0 and band != null and i < band.ships.size():
			_crew(p, band, i)
			if i == 0 and _gunship_due:
				make_gunship(p)
		pirates.append(p)
	_gunship_due = false
	target = pirates[0]
	part = 0
	say("%d PIRATES!" % count)
	events.append(["wave", flight.position])


## A few of the Tharn, lurking by what they have taken apart.
func spawn_shards(flight: Flight, at: Vector3, count: int) -> void:
	for i in count:
		var p := _gunnery().ship_of(Tharn.CULTURE, 0)
		var spread := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 160.0
		p.position = at + spread
		p.forward = (flight.position - p.position).normalized()
		p.cooldown = 2.0 + i * 0.7
		p.name = "SHARD %d" % (i + 1)
		pirates.append(p)
	if target == null and not pirates.is_empty():
		target = pirates[0]
	events.append(["wave", at])


## Ships a war fleet has sent after you: [their numbers in its power's navy].
func spawn_hunters(flight: Flight, culture: int, power: int, march: int, ships: Array) -> void:
	for i in ships.size():
		var p := Pirate.new()
		var spread := Vector3((i - (ships.size() - 1) / 2.0) * 0.2, _rng.randf_range(-0.2, 0.2), 0.0)
		p.position = flight.position - (flight.basis * (Vector3.FORWARD + spread)).normalized() * _rng.randf_range(380.0, 460.0)
		p.forward = (flight.position - p.position).normalized()
		p.cooldown = 2.0 + i * 0.7
		p.faction = culture
		p.power = power
		p.march = march
		p.navy = ships[i]
		p.name = "HUNTER %d" % ships[i]
		pirates.append(p)
	if (target == null or not target.alive()) and not pirates.is_empty():
		target = pirates[-1]
	events.append(["wave", flight.position])


## This one is a ship of a band that really is out there.
func _crew(p: Pirate, whose: Pirates.Band, i: int) -> void:
	p.band = whose.id
	p.number = whose.ships[i]
	p.name = whose.ship(p.number)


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


## The parts of the chosen target that can be aimed for.
func parts_of(p: Pirate) -> Array:
	return BIG_PARTS if p != null and p.size > 0 else PARTS


func part_name() -> String:
	var names := parts_of(target)
	return names[part % names.size()]


func next_part() -> void:
	part = (part + 1) % parts_of(target).size()


## The point of a ship to shoot at: on a big one, the nearest turret, engine or
## hangar of the kind chosen.
func aim_point(p: Pirate, from: Vector3, which := "") -> Vector3:
	if p.size == 0:
		return p.position
	var kind := BIG_PARTS.find(part_name() if which == "" else which) - 1
	if kind >= 0:
		var m := Battle.working(p, kind, from)
		if m != null:
			return Battle.mount_at(p, m)
	# The plating: the nearest stretch of it.
	var half: Vector3 = p.forward * Battle.LENGTH[p.size] * 0.3
	return Geometry3D.get_closest_point_to_segment(from, p.position - half, p.position + half)


## Damage from the pilot or the wing to a point of a ship.
## Missiles are heavy weapons: armour does not turn them.
func hit(p: Pirate, damage: float, at: Vector3, where: String, missile := false) -> void:
	var armour: float = 1.0 if missile else ARMOUR[size_class][class_of(p)]
	if p.size == 0:
		p.by_you += damage * armour
		hurt(p, damage * armour, where)
		return
	# For a big ship what counts is the hull you really took off it.
	var had: float = p.parts["HULL"]
	var gone := _reckoner(p).damage(p, damage, at, -1, armour)
	p.by_you += had - p.parts["HULL"]
	if gone != "":
		say("%s DESTROYED" % gone, 2.0)
		if not p.provoked:
			p.provoked = true
			p.main_wait = minf(p.main_wait, 2.0)
			say("%s HAS SEEN YOU" % p.name, 3.0)


## The way a shot leaves the guns: straight ahead, or bent onto a pirate close to the nose.
func aim(flight: Flight) -> Vector3:
	var forward := flight.forward()
	var best := forward
	var best_angle := ASSIST_ANGLE
	# Never bends onto a bystander unless you have picked them yourself.
	var marks: Array[Pirate] = pirates.duplicate()
	if target != null and (target.civil != null or target.navy >= 0):
		marks.append(target)
	for p in marks:
		var spot := aim_point(p, flight.position) if p == target else p.position
		var to := (lead(flight.position, spot, p.velocity, SHOT_SPEED) - flight.position).normalized()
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
	m.part = part_name()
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
			if ambush == 0 and not _lost_to_patrol:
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

	_war_step(delta, flight)
	_guard_step(delta, flight)
	_draw_fire()
	for p in pirates:
		if p.side == 0:
			_fly(p, delta, flight, rocks)
	for i in wing.size():
		_fly_wing(wing[i], i, delta, flight)
	_move_shots(delta, flight, power, rocks)
	_move_missiles(delta)
	_bury()
	_give_up(flight)


## Where a ship of the wing sits when there is nothing to do: off your shoulder.
static func wing_slot(i: int, flight: Flight) -> Vector3:
	var spot: Vector3 = [Vector3(-16, -5, -70), Vector3(16, -5, -70), Vector3(0, 11, -90)][i % 3]
	return flight.position + flight.basis * spot


## Makes the wing match the ships that are with you: [{"id", "name", "faction"}], with
## "miner" and "look" for a mining ship.
func set_wing(ships: Array, flight: Flight) -> void:
	var ids := ships.map(func(s: Dictionary) -> int: return s.id)
	wing = wing.filter(func(p: Pirate) -> bool: return ids.has(p.wing_id))
	var have := wing.map(func(p: Pirate) -> int: return p.wing_id)
	for s: Dictionary in ships:
		if have.has(s.id):
			continue
		var p := Pirate.new()
		p.wing_id = s.id
		p.name = s.name
		p.faction = s.faction
		p.miner = s.get("miner", false)
		p.look = s.get("look", s.faction)
		p.full_shield = 60.0
		p.shield = 60.0
		p.full_hull = 140.0
		p.parts["HULL"] = 140.0
		p.position = wing_slot(wing.size(), flight)
		p.forward = flight.forward()
		p.home = p.position
		wing.append(p)


## Some of those after you turn on your wing instead.
func _draw_fire() -> void:
	if wing.is_empty():
		return
	for i in pirates.size():
		var p := pirates[i]
		if i % 2 == 1 and p.side == 0 and not p.patrol and not p.raid and p.hits <= 0.0 and (p.prey == null or not p.prey.alive()):
			p.prey = wing[(i / 2) % wing.size()]


func _wing_target(p: Pirate, flight: Flight) -> Pirate:
	var foes := pirates.filter(func(f: Pirate) -> bool: return f.alive() and (not f.patrol or not hold_fire))
	foes.append_array(guards.filter(func(f: Pirate) -> bool: return f.charged))
	if foes.is_empty():
		return null
	if wing_order == 0 and target != null and foes.has(target):
		return target
	# Attack: whoever is nearest to it. Defend: whoever is nearest to you.
	var from := p.position if wing_order != 1 else flight.position
	var best: Pirate = null
	for f: Pirate in foes:
		if best == null or from.distance_to(f.position) < from.distance_to(best.position):
			best = f
	return best if wing_order != 1 or flight.position.distance_to(best.position) < 700.0 else null


func _fly_wing(p: Pirate, i: int, delta: float, flight: Flight) -> void:
	var slot := p.home if wing_order == 2 else wing_slot(i, flight)
	if wing_order != 2:
		p.home = p.position
		# Left far behind, by the drive or a gate: it catches up at once.
		if p.position.distance_to(flight.position) > 1500.0:
			p.position = slot
	var foe := _wing_target(p, flight)
	p.cooldown -= delta
	p.breaking -= delta
	if foe == null or wing_order == 2:
		var before := p.position
		p.position = p.position.lerp(slot + (flight.velocity * 0.3 if wing_order != 2 else Vector3.ZERO), 1.0 - exp(-2.5 * delta))
		p.velocity = (p.position - before) / maxf(delta, 0.001)
		var face := flight.forward() if foe == null else (foe.position - p.position).normalized()
		p.forward = p.forward.slerp(face, 1.0 - exp(-3.0 * delta)).normalized()
	else:
		var to := foe.position - p.position
		if to.length() < [70.0, 110.0, 190.0][foe.size] and p.breaking <= 0.0:
			p.breaking = 2.0
		var wanted := -to.normalized() if p.breaking > 0.0 else to.normalized()
		p.forward = p.forward.slerp(wanted, 1.0 - exp(-2.5 * delta)).normalized()
		p.velocity = p.velocity.lerp(p.forward * PIRATE_SPEED * 1.2, 1.0 - exp(-1.5 * delta))
		p.position += p.velocity * delta
	if foe == null or p.cooldown > 0.0:
		return
	var away := foe.position - p.position
	if away.length() < PIRATE_RANGE + Battle.LENGTH[foe.size] * 0.4 and p.forward.angle_to(away) < deg_to_rad(22.0):
		var s := Shot.new()
		s.mine = false
		s.friendly = true
		s.wing = true
		s.victim = foe
		s.position = p.position + p.forward * 8.0
		s.velocity = (lead(s.position, foe.position, foe.velocity, PIRATE_SHOT_SPEED) - s.position).normalized() * PIRATE_SHOT_SPEED
		s.damage *= ARMOUR[Class.SMALL][class_of(foe)] if foe.size == 0 else 1.0
		s.life = 2.0
		shots.append(s)
		events.append(["pirate_shot", s.position])
		p.burst = (p.burst + 1) % 3
		p.cooldown = 0.3 if p.burst != 0 else 1.2


## Ambushers left far enough behind stop following.
func _give_up(flight: Flight) -> void:
	if pirates.is_empty() or (ambush == 0 and not pirates[0].patrol):
		return
	for p in pirates:
		if flight.position.distance_to(p.position) < ESCAPE_RANGE:
			return
	pirates.clear()
	missiles.clear()
	if target != null and target.civil == null:
		target = null
	ambush = 0
	say("YOU LOST THEM")


func _fire(flight: Flight) -> void:
	_shot_wait = SHOT_EVERY * (guns[0].every + guns[1].every) / 2.0
	energy -= SHOT_ENERGY
	var dir := aim(flight)
	for side in [-1.0, 1.0]:
		var s := Shot.new()
		s.position = flight.position + flight.basis * Vector3(side * 4.0, -3.0, -4.0)
		# The two guns meet in the middle, at the range of whatever they aim at.
		var reach := 200.0 if target == null else clampf(flight.position.distance_to(aim_point(target, flight.position)), 40.0, 400.0)
		s.velocity = (flight.position + dir * reach - s.position).normalized() * SHOT_SPEED
		var gun: Dictionary = guns[0 if side < 0.0 else 1]
		s.life = SHOT_LIFE * gun.reach
		s.power = gun.damage
		shots.append(s)
	events.append(["shot", flight.position])


func _fly(p: Pirate, delta: float, flight: Flight, rocks: Array) -> void:
	# A raider stays on the hauler until you hit it.
	var chasing: bool = p.prey != null and p.prey.alive() and p.hits <= 0.0
	var goal := p.prey.position if chasing else flight.position
	var to := goal - p.position
	var distance := to.length()
	var engines: bool = p.parts["ENGINES"] > 0.0
	if p.gunship:
		p.shield = minf(p.shield + GUNSHIP_RECHARGE * delta, p.full_shield)
	p.breaking -= delta
	if distance < 70.0 and p.breaking <= 0.0:
		p.breaking = 2.2
		p.away = (-to.normalized() + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))).normalized()
	var wanted := p.away if p.breaking > 0.0 else to.normalized()
	var angle := p.forward.angle_to(wanted)
	if angle > 0.001:
		var turn := PIRATE_TURN * (GUNSHIP_TURN if p.gunship else 1.0) * (1.0 if engines else 0.3) * delta
		var axis := p.forward.cross(wanted)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
		p.forward = p.forward.rotated(axis, minf(angle, turn)).normalized()
	var speed := PIRATE_SPEED * (GUNSHIP_SPEED if p.gunship else 1.0) * (1.0 if engines else 0.15)
	# Ones left far behind hurry back into the fight.
	if engines and distance > 500.0 and ambush == 0 and not p.patrol and not p.raid:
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
	if p.patrol and hold_fire:
		return
	if p.parts["GUNS"] > 0.0 and p.cooldown <= 0.0 and distance < PIRATE_RANGE and aimed:
		var s := Shot.new()
		s.mine = false
		s.position = p.position + p.forward * 8.0
		s.victim = p.prey if chasing else null
		if p.gunship:
			s.damage *= GUNSHIP_DAMAGE
			s.heavy = true
		var spot := lead(s.position, goal, p.prey.velocity if chasing else flight.velocity, PIRATE_SHOT_SPEED)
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
			for p in everyone():
				if not p.alive():
					continue
				var at: Variant = null
				if p.size > 0:
					at = Battle.touches(p, from, s.position)
				elif _crosses(from, s.position, p.position, p.radius):
					at = s.position
				if at != null:
					var damage: float = SHOT_DAMAGE * (0.5 + 0.25 * power[0]) * gun_power * s.power
					hit(p, damage, at, PARTS[part % PARTS.size()] if p == target else "HULL")
					_struck(p, damage)
					events.append(["spark", at, p])
					spent = true
					break
		elif s.victim != null:
			var v := s.victim
			if not v.alive() or v.fled:
				pass
			elif v.size > 0:
				var at: Variant = Battle.touches(v, from, s.position)
				if at != null:
					var had: float = v.parts["HULL"]
					_reckoner(v).damage(v, s.damage, at, -1, 1.0, not s.heavy)
					if s.wing:
						v.by_you += had - v.parts["HULL"]
					events.append(["spark", at, v])
					spent = true
			elif _crosses(from, s.position, v.position, v.radius):
				if s.wing:
					v.by_you += s.damage
				hurt(v, PREY_DAMAGE if v.side == 0 and v.wing_id < 0 else s.damage, "HULL")
				events.append(["spark", s.position, v])
				spent = true
		elif _crosses(from - flight.velocity * delta, s.position, flight.position, 5.0):
			hurt_player(s.damage, -s.velocity.normalized())
			spent = true
		if not spent:
			for rock in rocks:
				if _crosses(from, s.position, rock.position, rock.scale.x * 0.9):
					events.append(["blast" if s.bombard else "spark", s.position])
					spent = true
					break
		if not spent:
			kept.append(s)
	shots = kept


func _move_missiles(delta: float) -> void:
	var kept: Array[Missile] = []
	for m in missiles:
		m.life -= delta
		var live := m.target != null and m.target.alive() and not m.target.fled
		var spot := aim_point(m.target, m.position, m.part) if live else Vector3.ZERO
		if live:
			var wanted := (spot - m.position).normalized() * MISSILE_SPEED
			m.velocity = m.velocity.lerp(wanted, 1.0 - exp(-4.0 * delta))
		var from := m.position
		m.position += m.velocity * delta
		var at: Variant = null
		if live and m.target.size > 0:
			at = spot if _crosses(from, m.position, spot, 6.0) else Battle.touches(m.target, from, m.position)
		elif live and _crosses(from, m.position, m.target.position, m.target.radius + 2.0):
			at = m.position
		if at != null:
			hit(m.target, MISSILE_DAMAGE * gun_power, at, m.part, true)
			_struck(m.target, MISSILE_DAMAGE * gun_power)
			events.append(["blast", m.position])
		elif m.life > 0.0:
			kept.append(m)
	missiles = kept


## Lets the law know the player has hit something that is not a pirate.
func _struck(p: Pirate, damage: float) -> void:
	p.hits += damage
	if p.faction >= 0 and p.side == 0:
		events.append(["struck", p.position, p])


## Shields soak damage first. A hit on guns or engines also dents the hull a little.
func hurt(p: Pirate, damage: float, where: String) -> void:
	if p.size > 0:
		_reckoner(p).damage(p, damage, p.position, BIG_PARTS.find(where) - 1)
		return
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
	if lost > 0.0 or invulnerable:
		return
	_since_hit = 0.0
	damage *= taken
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
		_lost_to_patrol = patrolled() or raiding() or battle or guards.any(func(p: Pirate) -> bool: return p.charged)
		_calm()
		hold_fire = false
		events.append(["lost", Vector3.ZERO])
		pirates.clear()
		close_battle()
		shots.clear()
		missiles.clear()
		target = null
		say("SHIP LOST. YOU GOT OUT.", RESPAWN_AFTER)


func _bury() -> void:
	for p in guards.duplicate():
		if not p.alive():
			events.append(["boom", p.position, p])
			if p.size > 0:
				wrecks.append(_gunnery().wreck(p))
			guards.erase(p)
			if target == p:
				target = null
	for p in civilians.duplicate():
		if not p.alive():
			events.append(["boom", p.position, p])
			civilians.erase(p)
			_known.erase(p.civil)
			if p == convoy:
				convoy = null
			if target == p:
				target = null
	for p in wing.duplicate():
		if not p.alive():
			events.append(["boom", p.position, p])
			wing_lost.append(p.wing_id)
			wing.erase(p)
	for list: Array[Pirate] in [allies, neutrals]:
		for p in list.duplicate():
			if not p.alive():
				_sunk(p)
				list.erase(p)
	if pirates.is_empty():
		return
	var kept: Array[Pirate] = []
	var law := false
	var raid := false
	var fleet := false
	for p in pirates:
		if p.alive():
			kept.append(p)
		else:
			law = law or p.patrol
			raid = raid or p.raid
			fleet = fleet or p.march >= 0
			_sunk(p)
	var died := kept.size() < pirates.size()
	pirates = kept
	if target != null and not target.alive():
		target = null
	if target == null and not pirates.is_empty():
		target = pirates[0]
	if died and pirates.is_empty():
		if battle:
			return
		if fleet:
			say("HUNTERS DOWN!", 4.0)
			return
		if law:
			say("PATROL DOWN", 4.0)
			return
		if raid:
			countdown = -1.0
			say("PIRATES DOWN!", 4.0)
			return
		# An ambush is one fight; pirates you called out keep coming.
		countdown = NEXT_WAVE_AFTER if ambush == 0 else -1.0
		ambush = 0
		say("PIRATES DOWN!", 4.0)


func _sunk(p: Pirate) -> void:
	events.append(["boom", p.position, p])
	if target == p:
		target = null
	if p.side > 0 and fight != null:
		fight.died(p)
