## Kestrel Station's shape and the whole business of docking there.
## No scene or input code here, so it can be tested alone.
##
## The station is measured from the middle of its entrance, with +Z leading inside.
class_name Docking
extends RefCounted

const NAME := "KESTREL STATION"
const MOUTH_AT := Vector3(0, -20, 304)
const MOUTH := Vector2(48, 24)          ## half width and height of the entrance
const TUNNEL := 90.0                    ## length of the way in
const HALL_HALF := 170.0                ## half width of the hangar
const FLOOR := -60.0
const CEILING := 90.0
const HALL_END := 690.0
## The station itself: a great round hull, a docking collar on its front, and
## behind it a shaft carrying a ring wider than the hull.
const HULL_AT := Vector3(0, 0, 430)
const HULL_RADIUS := 430.0
const HULL_CUT := 60.0                  ## the front of the hull is sliced off here
const COLLAR := 215.0                   ## radius of the collar, from z 0 to HULL_CUT
const SHAFT_END := 1420.0
const SHAFT := 34.0
const RING_Z := 1130.0
const RING_RADIUS := 580.0
const RING_TUBE := 42.0
const SPOKES := 6
const SPOKE := 14.0
const POD_AT := Vector3(0, 0, 1380)     ## the works at the far end of the shaft
const POD := 110.0
const SHIP_SIZE := 3.0
## Picket Rock, the small outpost. It orbits the moon; see picket() for where it is.
const PICKET_ROCK := 85.0               ## radius of the rock
const PICKET_CATCH := 110.0             ## this close and slow, the outpost sets you down
const WALL_GAP := 8.0                   ## room taken by the ledges on the hangar walls

const DOCK_SPEED := 35.0
const HAIL_RANGE := 450.0               ## how close to ask for docking
const LOSE_RANGE := 800.0               ## clearance runs out this far away
const TAKEOVER := 120.0                 ## this far in, the station parks you
const APPROACH_TIME := 6.0
const SETTLE_TIME := 2.5
const LIFT_TIME := 3.0
const PARK_HEIGHT := 8.0                ## the pilot's eye above the floor when parked
const LIFT_HEIGHT := 34.0

const PAD_COLUMNS := [-120.0, -62.0, 62.0, 120.0]
const PAD_ROWS := [180.0, 255.0, 330.0, 405.0, 480.0, 555.0, 630.0]

enum Phase { FREE, INBOUND, PARKED, LIFTING }

var system := StarSystem.new()
var traffic := Traffic.new()
var phase := Phase.FREE
var port := "kestrel"           ## where we are docked or docking
var cleared_for := "kestrel"    ## who gave the clearance
var host := "kestrel"           ## the hangar station that is near enough to matter
var rock := "picket"            ## and the outpost
var cleared := false
var leaving := false            ## launched and not yet out of the door
var inside := false             ## past the entrance
var spin := 0.0                 ## the ring turns
var pad := -1                   ## the player's pad
var _time := 0.0
var _path := PackedVector3Array()
var _from := Basis.IDENTITY


## The middle of Kestrel's entrance.
func mouth() -> Vector3:
	return system.local(host) + MOUTH_AT


## The middle of Picket Rock's landing deck.
func picket() -> Vector3:
	return system.local(rock)


static func pad_count() -> int:
	return PAD_COLUMNS.size() * PAD_ROWS.size()


## The floor in the middle of a pad, measured from the entrance.
static func pad_at(i: int) -> Vector3:
	var columns := PAD_COLUMNS.size()
	@warning_ignore("integer_division")
	return Vector3(PAD_COLUMNS[i % columns], FLOOR, PAD_ROWS[i / columns])


## Parked ships look down the hangar towards the way out.
static func park_basis(i: int) -> Basis:
	var eye := pad_at(i) + Vector3(0, PARK_HEIGHT, 0)
	var look := Vector3(0, -12, 90) - eye
	return Basis.looking_at(Vector3(look.x, 0, look.z).normalized())


static func within_hangar(local: Vector3) -> bool:
	if local.z >= 0.0 and local.z <= TUNNEL and absf(local.x) <= MOUTH.x and absf(local.y) <= MOUTH.y:
		return true
	return local.z > TUNNEL and local.z < HALL_END and absf(local.x) < HALL_HALF and local.y > FLOOR and local.y < CEILING


func picket_park() -> Vector3:
	return picket() + Vector3(0, PARK_HEIGHT, 0)


## Turns to the nearest station and outpost. A place that is dealing with you is kept.
func focus(flight: Flight) -> void:
	if phase != Phase.FREE or cleared or inside or leaving:
		return
	var near := INF
	var close := INF
	for name: String in system.calls():
		if StarSystem.hangar(name):
			var d := flight.position.distance_to(system.local(name) + MOUTH_AT)
			if d < near:
				near = d
				host = name
		elif StarSystem.outpost(name):
			var d := flight.position.distance_to(system.local(name))
			if d < close:
				close = d
				rock = name


## Which place is close enough to ask, or "".
func in_reach(flight: Flight) -> String:
	focus(flight)
	if flight.position.distance_to(mouth()) < HAIL_RANGE:
		return host
	return rock if flight.position.distance_to(picket()) < HAIL_RANGE else ""


func can_hail(flight: Flight) -> bool:
	return phase == Phase.FREE and not cleared and in_reach(flight) != ""


func hail(flight: Flight) -> bool:
	if not can_hail(flight):
		return false
	cleared = true
	cleared_for = in_reach(flight)
	leaving = false
	return true


## Puts the player straight onto a pad, as when a new game starts.
func park(flight: Flight, at := "kestrel") -> void:
	port = at
	system.reframe(at)
	if StarSystem.outpost(at):
		rock = at
		traffic.release(pad)
		pad = -1
		phase = Phase.PARKED
		cleared = false
		leaving = false
		inside = true
		flight.position = picket_park()
		flight.basis = Basis.IDENTITY
		_still(flight)
		return
	host = at
	_claim_pad()
	phase = Phase.PARKED
	cleared = false
	leaving = false
	inside = true
	flight.position = mouth() + pad_at(pad) + Vector3(0, PARK_HEIGHT, 0)
	flight.basis = park_basis(pad)
	_still(flight)


## The pad lets go and lifts the ship; control comes back once it is up.
func release(flight: Flight) -> void:
	if phase != Phase.PARKED:
		return
	phase = Phase.LIFTING
	_time = 0.0
	_from = flight.basis
	var up := picket_park() + Vector3(0, LIFT_HEIGHT, 0) if StarSystem.outpost(port) else mouth() + pad_at(pad) + Vector3(0, LIFT_HEIGHT, 0)
	_path = PackedVector3Array([flight.position, up])


## Call once per frame. While flying, call it after the ship has moved. Returns "",
## "bumped", "fast", "shut" (no clearance), "taken" (the station has the ship),
## "docked", "released" (yours to fly again) or "exited".
func step(delta: float, flight: Flight) -> String:
	traffic.step(delta)
	spin = wrapf(spin + delta * 0.035, 0.0, TAU)
	match phase:
		Phase.INBOUND:
			return _inbound(delta, flight)
		Phase.PARKED:
			return ""
		Phase.LIFTING:
			return _lift(delta, flight)
	return _free(flight)


func _still(flight: Flight) -> void:
	flight.velocity = Vector3.ZERO
	flight.throttle = 0.0
	flight.stick = Vector2.ZERO
	flight.drifting = false
	flight._turn = Vector2.ZERO


func _claim_pad() -> void:
	traffic.release(pad)
	# A pad well down the hall, so there is plenty to look at on the way out.
	pad = traffic.claim([13, 14, 17, 18, 9, 10, 21, 22, 12, 15, 16, 19])


func _free(flight: Flight) -> String:
	var result := ""
	var local := flight.position - mouth()
	focus(flight)
	var asked := picket() if StarSystem.outpost(cleared_for) else mouth()
	if cleared and flight.position.distance_to(asked) > LOSE_RANGE:
		cleared = false
	var deck := _picket(flight)
	if deck != "":
		return deck
	# The entrance field only lets through a cleared ship that is going slowly.
	var at_door := absf(local.x) < MOUTH.x and absf(local.y) < MOUTH.y
	if not inside and at_door and local.z > -SHIP_SIZE and local.z < TUNNEL:
		if not leaving and (not cleared or not StarSystem.hangar(cleared_for) or flight.velocity.length() > DOCK_SPEED):
			_push(flight, Vector3.FORWARD, local.z + SHIP_SIZE)
			return "shut" if not cleared or not StarSystem.hangar(cleared_for) else "fast"
	result = _walls(flight)
	for ship in traffic.ships:
		if ship.state != Traffic.State.AWAY:
			var off: Vector3 = flight.position - mouth() - ship.position
			var reach: float = Traffic.RADIUS[ship.kind] + SHIP_SIZE
			if off.length() < reach and off.length() > 0.01:
				_push(flight, off.normalized(), reach - off.length())
				result = "bumped"
	local = flight.position - mouth()
	var was := inside
	inside = within_hangar(local)
	if was and not inside and local.z <= 0.0:
		if leaving:
			traffic.release(pad)
			pad = -1
		leaving = false
		cleared = false
		return "exited"
	if inside and cleared and StarSystem.hangar(cleared_for) and not leaving and local.z > TAKEOVER:
		_take(flight)
		return "taken"
	return result


## The outpost has no hangar: come close and slow, and its beam sets you on the deck.
func _picket(flight: Flight) -> String:
	var down := picket() + Vector3(0, -PICKET_ROCK - 4.0, 0)
	var off := flight.position - down
	if off.length() < PICKET_ROCK + SHIP_SIZE:
		_push(flight, off.normalized(), PICKET_ROCK + SHIP_SIZE - off.length())
		return "bumped"
	if not cleared or not StarSystem.outpost(cleared_for) or flight.position.distance_to(picket()) > PICKET_CATCH:
		return ""
	if flight.velocity.length() > DOCK_SPEED:
		return "slow down"
	port = rock
	traffic.release(pad)
	pad = -1
	inside = true
	phase = Phase.INBOUND
	_time = 0.0
	_from = flight.basis
	var over := picket_park() + Vector3(0, LIFT_HEIGHT, 0)
	_path = PackedVector3Array([flight.position, flight.position.lerp(over, 0.5) + Vector3(0, 30, 0), over])
	_still(flight)
	return "taken"


func _take(flight: Flight) -> void:
	port = host
	_claim_pad()
	phase = Phase.INBOUND
	_time = 0.0
	_from = flight.basis
	var target := pad_at(pad)
	var over := mouth() + Vector3(target.x, FLOOR + LIFT_HEIGHT, target.z)
	var start := flight.position
	var ahead := mouth() + Vector3((start.x - mouth().x) * 0.5, -8, TAKEOVER + 80.0)
	var turn := mouth() + Vector3(target.x * 0.4, -10, maxf(target.z - 90.0, TAKEOVER + 90.0))
	_path = PackedVector3Array([start, ahead, turn, over])
	_still(flight)


func _inbound(delta: float, flight: Flight) -> String:
	_time += delta
	var down := picket_park() if StarSystem.outpost(port) else mouth() + pad_at(pad) + Vector3(0, PARK_HEIGHT, 0)
	var parked := Basis.IDENTITY if StarSystem.outpost(port) else park_basis(pad)
	if _time < APPROACH_TIME:
		var t := smoothstep(0.0, 1.0, _time / APPROACH_TIME)
		var at := _along(t)
		var ahead := _along(minf(t + 0.08, 1.0)) - at
		var heading := parked
		if Vector2(ahead.x, ahead.z).length() > 0.5:
			heading = Basis.looking_at(ahead.normalized())
		var basis := _blend(_from, heading, clampf(_time / 1.0, 0.0, 1.0))
		flight.basis = _blend(basis, parked, smoothstep(0.55, 1.0, _time / APPROACH_TIME))
		flight.velocity = (at - flight.position) / maxf(delta, 0.001)
		flight.position = at
		return ""
	var s := smoothstep(0.0, 1.0, (_time - APPROACH_TIME) / SETTLE_TIME)
	flight.position = _path[-1].lerp(down, s)
	flight.basis = parked
	flight.velocity = Vector3.ZERO
	if _time < APPROACH_TIME + SETTLE_TIME:
		return ""
	flight.position = down
	phase = Phase.PARKED
	cleared = false
	return "docked"


func _lift(delta: float, flight: Flight) -> String:
	_time += delta
	var t := clampf(_time / LIFT_TIME, 0.0, 1.0)
	# Kestrel lines you up with its door; the outpost points you towards Kestrel.
	var goal := mouth() + Vector3(0, 0, -200) if StarSystem.outpost(port) else mouth() + Vector3(0, 0, 40)
	var out := (goal - _path[1]).normalized()
	flight.position = _path[0].lerp(_path[1], smoothstep(0.0, 0.8, t))
	flight.basis = _blend(_from, Basis.looking_at(out), smoothstep(0.25, 1.0, t))
	if t < 1.0:
		return ""
	phase = Phase.FREE
	leaving = StarSystem.hangar(port)
	inside = leaving
	_still(flight)
	flight.throttle = 0.25
	flight.velocity = flight.forward() * flight.throttle * flight.top_speed
	return "released"


static func _blend(a: Basis, b: Basis, t: float) -> Basis:
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), t))


## A smooth curve through the path, t from 0 to 1.
func _along(t: float) -> Vector3:
	var last := _path.size() - 1
	var at := clampf(t, 0.0, 1.0) * last
	var i := mini(int(at), last - 1)
	var before := _path[maxi(i - 1, 0)]
	var after := _path[mini(i + 2, last)]
	return _path[i].cubic_interpolate(_path[i + 1], before, after, at - i)


## Keeps a flying ship out of anything solid.
func _walls(flight: Flight) -> String:
	var local := flight.position - mouth()
	if _outworks(flight, local):
		return "bumped"
	if not in_hull(local, SHIP_SIZE):
		return ""
	# The two open spaces inside, shrunk by the ship's size.
	var door := MOUTH - Vector2.ONE * SHIP_SIZE
	var half := HALL_HALF - WALL_GAP
	var spaces := [
		AABB(Vector3(-door.x, -door.y, -20), Vector3(door.x * 2, door.y * 2, TUNNEL + 40)),
		AABB(Vector3(-half, FLOOR + SHIP_SIZE, TUNNEL + SHIP_SIZE),
			Vector3(half * 2, CEILING - FLOOR - SHIP_SIZE - WALL_GAP, HALL_END - TUNNEL - SHIP_SIZE - WALL_GAP)),
	]
	var nearest := _way_out(local)
	for space: AABB in spaces:
		var held: Vector3 = local.clamp(space.position, space.end)
		if held.distance_to(local) < 0.001:
			return ""
		if held.distance_to(local) < nearest.distance_to(local):
			nearest = held
	var move := nearest - local
	if move.length() < 0.001:
		return ""
	_push(flight, move.normalized(), move.length())
	return "bumped"


## Whether a point is in the hull or its collar, grown by a margin.
static func in_hull(local: Vector3, margin := 0.0) -> bool:
	var across := Vector2(local.x, local.y).length()
	if across < COLLAR + margin and local.z > -margin and local.z < HULL_CUT:
		return true
	return local.z > HULL_CUT - margin and local.distance_to(HULL_AT) < HULL_RADIUS + margin


## The closest point outside the hull for a ship that is in it.
static func _way_out(local: Vector3) -> Vector3:
	var flat := Vector2(local.x, local.y)
	var side := flat.normalized() if flat.length() > 0.01 else Vector2.UP
	var rim := side * (COLLAR + SHIP_SIZE)
	var away := (local - HULL_AT).normalized() if local.distance_to(HULL_AT) > 0.01 else Vector3.UP
	var best := local
	var distance := INF
	for at: Vector3 in [HULL_AT + away * (HULL_RADIUS + SHIP_SIZE), Vector3(rim.x, rim.y, local.z),
			Vector3(local.x, local.y, -SHIP_SIZE), Vector3(local.x, local.y, HULL_CUT - SHIP_SIZE)]:
		if not in_hull(at, SHIP_SIZE - 0.01) and at.distance_to(local) < distance:
			best = at
			distance = at.distance_to(local)
	return best


## The shaft, the ring, its spokes and the works at the end.
func _outworks(flight: Flight, local: Vector3) -> bool:
	if local.z < HALL_END:
		return false
	var near: Array = [
		[Geometry3D.get_closest_point_to_segment(local, Vector3(0, 0, HULL_AT.z + HULL_RADIUS - 20), Vector3(0, 0, SHAFT_END)), SHAFT],
		[POD_AT, POD],
	]
	var flat := Vector2(local.x, local.y)
	var side := flat.normalized() if flat.length() > 0.01 else Vector2.UP
	near.append([Vector3(side.x * RING_RADIUS, side.y * RING_RADIUS, RING_Z), RING_TUBE])
	for i in SPOKES:
		var dir := Vector3(cos(spin + TAU * i / SPOKES), sin(spin + TAU * i / SPOKES), 0)
		var hub := Vector3(0, 0, RING_Z)
		near.append([Geometry3D.get_closest_point_to_segment(local, hub, hub + dir * RING_RADIUS), SPOKE])
	for part in near:
		var off: Vector3 = local - part[0]
		var reach: float = part[1] + SHIP_SIZE
		if off.length() < reach and off.length() > 0.01:
			_push(flight, off.normalized(), reach - off.length())
			return true
	return false


func _push(flight: Flight, normal: Vector3, depth: float) -> void:
	flight.position += normal * depth
	flight.bounce(normal)
