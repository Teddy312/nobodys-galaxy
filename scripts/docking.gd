## The whole business of docking. What each station is shaped like comes from its
## Port. No scene or input code here, so it can be tested alone.
##
## A station is measured from the middle of its entrance, with +Z leading inside.
class_name Docking
extends RefCounted

const NAME := "KESTREL STATION"
const MOUTH_AT := Vector3(0, -20, 304)
const SHIP_SIZE := 3.0
## The landing deck of an outpost, on its little rock.
const PICKET_ROCK := 85.0               ## radius of the rock
const PICKET_CATCH := 110.0             ## this close and slow, the outpost sets you down
const PICKET_LIFT := 120.0              ## high enough to clear the outpost's roofs
const AXIS_GAP := 40.0                  ## how far off a hub's axis its pads let you go

const RING_TURN := 60.0               ## seconds for a hub's rings to go once round
const DOCK_SPEED := 35.0
const HAIL_RANGE := 450.0               ## how close to ask for docking
const PAD_HAIL := 2500.0                ## and for a pad in a city or a camp
const PAD_CATCH := 250.0
const PAD_LOSE := 5000.0
const LOSE_RANGE := 800.0               ## clearance runs out this far away
const TAKEOVER := 120.0                 ## this far in, the station parks you
const APPROACH_TIME := 6.0
const SETTLE_TIME := 2.5
const LIFT_TIME := 3.0
const PARK_HEIGHT := 8.0                ## the pilot's eye above the floor when parked
const LIFT_HEIGHT := 34.0

enum Phase { FREE, INBOUND, PARKED, LIFTING }

var system := StarSystem.new()
var traffic := Traffic.new()
var phase := Phase.FREE
var port := "kestrel"           ## where we are docked or docking
var cleared_for := "kestrel"    ## who gave the clearance
var dead := false               ## a hive holds the system: nobody answers
var host := "kestrel"           ## the hangar station that is near enough to matter
var rock := "picket"            ## and the outpost
var land: Landfall              ## the world underfoot, for cities and camps
var cleared := false
var leaving := false            ## launched and not yet out of the door
var inside := false             ## past the entrance
var spin := 0.0                 ## a hub's drum turns
var ring := 0.0                 ## and so do the rings outside, faster
var pad := -1                   ## the player's pad
var _time := 0.0
var _path := PackedVector3Array()
var _from := Basis.IDENTITY
var _roll := 0.0                ## how far round from level the pad's floor is, in a hub
var _taken_at := Vector3.ZERO   ## how the ship pointed as the hub took it: pitch, yaw, roll
var _heading := Vector2.ZERO    ## and where the way in to its pad points: pitch, yaw


## The middle of Kestrel's entrance.
func mouth() -> Vector3:
	return system.local(host) + MOUTH_AT


## The middle of Picket Rock's landing deck.
func picket() -> Vector3:
	return system.local(rock)


## Pads in a hangar; with none given, the plain station layout.
static func pads(layout: Port = null) -> int:
	return layout.pad_count() if layout != null else Port.PAD_COLUMNS.size() * Port.PAD_ROWS.size()


static func plain_pad(i: int) -> Vector3:
	var columns := Port.PAD_COLUMNS.size()
	@warning_ignore("integer_division")
	return Vector3(Port.PAD_COLUMNS[i % columns], Port.FLOOR, Port.PAD_ROWS[i / columns])


## The design of a station or outpost.
func design(place: String) -> Port:
	var entry: Dictionary = system.places.get(place, {})
	return entry.get("design", Port.usual(StarSystem.outpost(place)))


## The station that is near enough to matter.
func shape() -> Port:
	return design(host)


## How a hub's drum, and all that stands on it, has turned by now.
func turn() -> Basis:
	return Basis(Vector3.BACK, spin) if shape().hub() else Basis.IDENTITY


## A parked ship's eye, and the way it looks: down the hangar towards the way out.
func _pad_eye(i: int) -> Vector3:
	return shape().pad_at(i) + shape().pad_up(i) * PARK_HEIGHT


func park_basis(i: int) -> Basis:
	var up := shape().pad_up(i)
	if shape().hub():
		return Basis.looking_at(Vector3.FORWARD, up)
	var look := Vector3(0, -12, 90) - _pad_eye(i)
	return Basis.looking_at(Vector3(look.x, 0, look.z).normalized())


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
		elif StarSystem.outpost(name) and not system.on_ground(name):
			var d := flight.position.distance_to(system.local(name))
			if d < close:
				close = d
				rock = name
	traffic.use(shape())


## Which place is close enough to ask, or "".
func in_reach(flight: Flight) -> String:
	focus(flight)
	if land != null and land.active():
		for name: String in system.calls():
			if system.on_ground(name) and system.places[name].parent == land.body \
					and flight.position.distance_to(system.local(name)) < PAD_HAIL:
				return name
		return ""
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
	if system.on_ground(at):
		traffic.release(pad)
		pad = -1
		phase = Phase.PARKED
		cleared = false
		leaving = false
		inside = true
		_still(flight)
		_stand_on(flight, Vector3.ZERO, pad_facing(system.places[at].ground))
		return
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
	traffic.use(shape())
	_claim_pad()
	phase = Phase.PARKED
	cleared = false
	leaving = false
	inside = true
	_on_pad(flight)
	_still(flight)


## The pad lets go and lifts the ship; control comes back once it is up.
func release(flight: Flight) -> void:
	if phase != Phase.PARKED:
		return
	phase = Phase.LIFTING
	_time = 0.0
	if system.on_ground(port):
		_from = pad_facing(system.places[port].ground)
		return
	if StarSystem.outpost(port):
		_from = flight.basis
		_path = PackedVector3Array([flight.position, picket_park() + Vector3(0, PICKET_LIFT, 0)])
		return
	_from = turn().inverse() * flight.basis
	if shape().hub():
		_roll = Vector3.UP.signed_angle_to(turn() * shape().pad_up(pad), Vector3.FORWARD)
	# A station's pad only lifts you clear of the deck. A hub's drum sets you out
	# near the axis, level with its door.
	var height := Port.Drum.RADIUS - AXIS_GAP if shape().hub() else LIFT_HEIGHT
	_path = PackedVector3Array([_pad_eye(pad), shape().pad_at(pad) + shape().pad_up(pad) * height])


## Call once per frame. While flying, call it after the ship has moved. Returns "",
## "bumped", "fast", "shut" (no clearance), "taken" (the station has the ship),
## "docked", "released" (yours to fly again) or "exited".
func step(delta: float, flight: Flight) -> String:
	traffic.step(delta)
	spin = wrapf(spin + delta * 0.035, 0.0, TAU)
	traffic.turn = turn()
	ring = wrapf(ring + delta * TAU / RING_TURN, 0.0, TAU)
	if phase != Phase.FREE and system.on_ground(port):
		return _on_world(delta, flight)
	match phase:
		Phase.INBOUND:
			return _inbound(delta, flight)
		Phase.PARKED:
			if not StarSystem.outpost(port):
				_on_pad(flight)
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


## Holds the ship to its pad, which in a hub goes round with the drum.
func _on_pad(flight: Flight) -> void:
	flight.position = mouth() + turn() * _pad_eye(pad)
	flight.basis = turn() * park_basis(pad)


func _claim_pad() -> void:
	traffic.release(pad)
	# A pad well down the hall, so there is plenty to look at on the way out.
	pad = traffic.claim([13, 14, 17, 18, 9, 10, 21, 22, 12, 15, 16, 19])


func _free(flight: Flight) -> String:
	var result := ""
	var local := flight.position - mouth()
	focus(flight)
	var asked := picket() if StarSystem.outpost(cleared_for) else mouth()
	if system.on_ground(cleared_for):
		asked = system.local(cleared_for)
	if cleared and flight.position.distance_to(asked) > (PAD_LOSE if system.on_ground(cleared_for) else LOSE_RANGE):
		cleared = false
	if cleared and system.on_ground(cleared_for):
		return _over_pad(flight)
	var deck := _picket(flight)
	if deck != "":
		return deck
	# The entrance field only lets through a cleared ship that is going slowly.
	var door := shape().door
	var tunnel := shape().tunnel
	var at_door := absf(local.x) < door.x and absf(local.y) < door.y
	if not inside and at_door and local.z > -SHIP_SIZE and local.z < minf(tunnel, 90.0):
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
	# Only the door leads in.
	inside = shape().within(local) and (was or local.z <= shape().tunnel)
	if was and not inside and local.z <= 0.0:
		if leaving:
			traffic.release(pad)
			pad = -1
		cleared = false
		return "exited"
	# You are on your way out until the ship is clear of the door, or turns back in:
	# any sooner and the field would take the leaving ship for one trying to get in.
	if leaving and not inside and (not at_door or local.z <= -SHIP_SIZE or flight.velocity.z > 0.0):
		leaving = false
	if inside and cleared and StarSystem.hangar(cleared_for) and not leaving and local.z > shape().tunnel + 30.0:
		_take(flight)
		return "taken"
	return result


## Cleared for a pad on the ground: come near and slow, and it sets you down.
func _over_pad(flight: Flight) -> String:
	if land == null or not land.active() or system.places[cleared_for].parent != land.body:
		return ""
	var off := _from_pad(cleared_for)
	if off.length() > PAD_CATCH:
		return ""
	if flight.velocity.length() > DOCK_SPEED:
		return "slow down"
	port = cleared_for
	traffic.release(pad)
	pad = -1
	inside = true
	phase = Phase.INBOUND
	_time = 0.0
	_from = land.turn.inverse() * flight.basis
	var up: Vector3 = system.places[port].ground
	var over := up * PICKET_LIFT
	_path = PackedVector3Array([off, off.lerp(over, 0.5) + up * 40.0, over])
	_still(flight)
	return "taken"


## Parked in a town you look down its avenue.
static func pad_facing(up: Vector3) -> Basis:
	return Ground.frame_at(up) * Basis(Vector3.UP, PI)


## Where the pilot's eye is when parked there, from the world's middle, in its ground.
func _pad_spot(name: String) -> PackedFloat64Array:
	var p: Dictionary = system.places[name]
	var up: Vector3 = p.ground
	var far: float = p.distance + PARK_HEIGHT
	return PackedFloat64Array([up.x * far, up.y * far, up.z * far])


## The ship from that spot.
func _from_pad(name: String) -> Vector3:
	var pad_at := _pad_spot(name)
	return Vector3(land.fixed[0] - pad_at[0], land.fixed[1] - pad_at[1], land.fixed[2] - pad_at[2])


## Puts the ship `off` from the pad, facing `facing`, both in the world's ground.
func _stand_on(flight: Flight, off: Vector3, facing: Basis) -> void:
	var pad_at := _pad_spot(port)
	land.turn = system.turn(land.body)
	for i in 3:
		land.fixed[i] = pad_at[i] + off[i]
	land._anchor(system)
	flight.position = Vector3.ZERO
	flight.basis = (land.turn * facing).orthonormalized()


## Setting down, standing and lifting off on the ground, all of which turns with the world.
func _on_world(delta: float, flight: Flight) -> String:
	var up: Vector3 = system.places[port].ground
	var parked := pad_facing(up)
	match phase:
		Phase.PARKED:
			_stand_on(flight, Vector3.ZERO, parked)
			return ""
		Phase.LIFTING:
			_time += delta
			var t := clampf(_time / LIFT_TIME, 0.0, 1.0)
			_stand_on(flight, up * PICKET_LIFT * smoothstep(0.0, 1.0, t), parked)
			if t < 1.0:
				return ""
			phase = Phase.FREE
			inside = false
			_still(flight)
			flight.throttle = 0.25
			flight.velocity = flight.forward() * flight.throttle * flight.top_speed
			return "released"
	_time += delta
	if _time < APPROACH_TIME:
		var t := smoothstep(0.0, 1.0, _time / APPROACH_TIME)
		var now := _along(t)
		_stand_on(flight, now, _blend(_from, parked, smoothstep(0.0, 0.8, _time / APPROACH_TIME)))
		return ""
	var s := smoothstep(0.0, 1.0, (_time - APPROACH_TIME) / SETTLE_TIME)
	_stand_on(flight, _path[-1] * (1.0 - s), parked)
	if _time < APPROACH_TIME + SETTLE_TIME:
		return ""
	phase = Phase.PARKED
	cleared = false
	return "docked"


## The outpost has no hangar: come close and slow, and its beam sets you on the deck.
func _picket(flight: Flight) -> String:
	var down := picket() + Vector3(0, -PICKET_ROCK - 4.0, 0)
	var off := flight.position - down
	if off.length() < PICKET_ROCK + SHIP_SIZE:
		_push(flight, off.normalized(), PICKET_ROCK + SHIP_SIZE - off.length())
		return "bumped"
	if _solid(flight, design(rock), flight.position - picket()):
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
	var over := picket_park() + Vector3(0, PICKET_LIFT, 0)
	_path = PackedVector3Array([flight.position, flight.position.lerp(over, 0.5) + Vector3(0, 30, 0), over])
	_still(flight)
	return "taken"


func _take(flight: Flight) -> void:
	port = host
	_claim_pad()
	phase = Phase.INBOUND
	_time = 0.0
	# Everything from here is in the hangar's own frame, which in a hub turns.
	var back := turn().inverse()
	_from = back * flight.basis
	_roll = Vector3.UP.signed_angle_to(turn() * shape().pad_up(pad), Vector3.FORWARD)
	_taken_at = flight.basis.get_euler()
	_heading = Vector2(_taken_at.x, _taken_at.y)
	var target := shape().pad_at(pad)
	var up := shape().pad_up(pad)
	var over := target + up * LIFT_HEIGHT
	var start := back * (flight.position - mouth())
	var first := shape().tunnel + 30.0
	var ahead := Vector3(start.x * 0.5, -8, first + 80.0)
	var bend := Vector3(target.x * 0.4, -10, maxf(target.z - 90.0, first + 90.0))
	if shape().hub():
		ahead = Vector3(start.x * 0.3, start.y * 0.3, first + 80.0)
		bend = Vector3(over.x * 0.35, over.y * 0.35, maxf(target.z - 160.0, first + 90.0))
	_path = PackedVector3Array([start, ahead, bend, over])
	_still(flight)


func _inbound(delta: float, flight: Flight) -> String:
	_time += delta
	var outpost := StarSystem.outpost(port)
	var down := picket_park() if outpost else _pad_eye(pad)
	var parked := Basis.IDENTITY if outpost else park_basis(pad)
	var frame := Basis.IDENTITY if outpost else turn()
	var origin := Vector3.ZERO if outpost else mouth()
	if _time < APPROACH_TIME:
		var up := Vector3.UP if outpost else shape().pad_up(pad)
		var t := smoothstep(0.0, 1.0, _time / APPROACH_TIME)
		var at := _along(t)
		var ahead := _along(minf(t + 0.08, 1.0)) - at
		var heading := parked
		if (ahead - up * ahead.dot(up)).length() > 0.5:
			heading = Basis.looking_at(ahead.normalized(), up)
		var basis := _blend(_from, heading, clampf(_time / 1.0, 0.0, 1.0))
		flight.basis = frame * _blend(basis, parked, smoothstep(0.55, 1.0, _time / APPROACH_TIME))
		if not outpost and shape().hub():
			flight.basis = _hub_view(frame * ahead)
		var now := origin + frame * at
		flight.velocity = (now - flight.position) / maxf(delta, 0.001)
		flight.position = now
		return ""
	var s := smoothstep(0.0, 1.0, (_time - APPROACH_TIME) / SETTLE_TIME)
	flight.position = origin + frame * _path[-1].lerp(down, s)
	flight.basis = frame * parked
	if not outpost and shape().hub():
		flight.basis = _hub_view(Vector3.ZERO)
	flight.velocity = Vector3.ZERO
	if _time < APPROACH_TIME + SETTLE_TIME:
		return ""
	flight.position = origin + frame * down
	phase = Phase.PARKED
	cleared = false
	return "docked"


## Where the pilot looks while a hub parks them: level with the entrance as they
## head in and turn round, rolling onto the pad's floor only as they set down.
## Built from angles, because blending whole orientations would tip the view.
func _hub_view(way: Vector3) -> Basis:
	if (way - Vector3.UP * way.y).length() > 0.5:
		var ahead := way.normalized()
		# Followed from where it was, so the turn round never changes sides.
		_heading.y += angle_difference(_heading.y, atan2(-ahead.x, -ahead.z))
		_heading.x = asin(clampf(ahead.y, -1.0, 1.0))
	var start := clampf(_time / 1.0, 0.0, 1.0)
	var stay := 1.0 - smoothstep(0.55, 1.0, _time / APPROACH_TIME)
	var pitch := lerpf(_taken_at.x, _heading.x, start) * stay
	var yaw := lerpf(_taken_at.y, _heading.y, start) * stay
	# Likewise the floor, so a pad passing overhead does not flip the roll.
	var floor_up := turn() * shape().pad_up(pad)
	_roll += angle_difference(_roll, Vector3.UP.signed_angle_to(floor_up, Vector3.FORWARD))
	var onto := smoothstep(APPROACH_TIME * 0.55, APPROACH_TIME + SETTLE_TIME, _time)
	return Basis.from_euler(Vector3(pitch, yaw, lerp_angle(_taken_at.z, 0.0, start) - _roll * onto))


func _lift(delta: float, flight: Flight) -> String:
	_time += delta
	var t := clampf(_time / LIFT_TIME, 0.0, 1.0)
	var outpost := StarSystem.outpost(port)
	var up := Vector3.UP if outpost else shape().pad_up(pad)
	var frame := Basis.IDENTITY if outpost else turn()
	# A station lines you up with its door; an outpost points you towards Kestrel.
	var goal := mouth() + Vector3(0, 0, -200) if outpost else Vector3(0, 0, 40)
	if not outpost and shape().hub():
		goal = Vector3(_path[1].x, _path[1].y, 0)
	var out := (goal - _path[1]).normalized()
	var at := _path[0].lerp(_path[1], smoothstep(0.0, 0.8, t))
	flight.position = at if outpost else mouth() + frame * at
	flight.basis = frame * _blend(_from, Basis.looking_at(out, up), smoothstep(0.25, 1.0, t))
	if not outpost and shape().hub():
		# Off the floor and level with the exit, which stands still.
		var floor_up := turn() * up
		_roll += angle_difference(_roll, Vector3.UP.signed_angle_to(floor_up, Vector3.FORWARD))
		flight.basis = Basis(Vector3.FORWARD, _roll * (1.0 - smoothstep(0.0, 1.0, t)))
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
	var here := shape()
	if inside or (local.z >= 0.0 and local.z < minf(here.tunnel, 90.0) and here.within(local)):
		var move := here.held(local, SHIP_SIZE) - local
		# Out through the door is the one way that is open.
		if move.length() < 0.001 or (local.z <= 0.0 and absf(local.x) < here.door.x and absf(local.y) < here.door.y):
			return ""
		_push(flight, move.normalized(), move.length())
		return "bumped"
	return "bumped" if _solid(flight, here, local) else ""


func _solid(flight: Flight, here: Port, local: Vector3) -> bool:
	var move := here.push(local, SHIP_SIZE, ring)
	if move.length() < 0.001:
		return false
	_push(flight, move.normalized(), move.length())
	return true


func _push(flight: Flight, normal: Vector3, depth: float) -> void:
	flight.position += normal * depth
	flight.bounce(normal)
