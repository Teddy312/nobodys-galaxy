## Super cruise: the fast drive between places, and the autopilot that can fly it.
## No scene or input code here, so it can be tested and balanced alone.
##
## Throttle up and the ship keeps gaining, throttle in the middle holds, throttle
## down brakes. Planets and stars pull: near one the drive cannot go fast, so a wide
## way round pays. Coming up on a station the throttle sets how hard the drive
## pushes in: at three quarters it arrives in about seven seconds and settles, any
## harder and it cannot shed speed in time, flies past, and has to come round.
class_name Cruise
extends RefCounted

enum State { OFF, SPOOL, ON }

const SPOOL_TIME := 3.0
const ACCEL := 1200.0        ## metres per second, every second, to get under way
const RAMP := 4.0            ## the drive also gains by itself: e times faster every this many seconds
const BRAKE := 1800.0
const APPROACH := 5.0        ## never faster than would take this many seconds to get there
const TOP := 6.0e11          ## two thousand times the speed of light
const SLOW := 120.0          ## the speed it drops out at
const TURN := 0.9            ## radians per second; the ship is heavy at these speeds
const EXIT_THROTTLE := 0.35  ## slow enough to dock
const HOLD_LOW := 0.45       ## the throttle between these two holds the speed
const HOLD_HIGH := 0.55

## Mass lock: nobody can cruise within this far of the middle of these, and cruise ends
## there. Gates and planets have their own; see lock_of().
const LOCK := {"kestrel": 1100.0, "picket": 500.0, "distress": 500.0}
const GATE_LOCK := 700.0
const TOWN_LOCK := 4000.0
const POD_LOCK := 400.0

## A gate you are making for does not drop you out: the drive only eases to this,
## and the autopilot takes the ship through the middle of the ring.
const GATE_SPEED := 600.0
const GATE_TAKE := 1500.0    ## how near the autopilot takes over, if the nose is on it

## Arriving at a station, an outpost or a site.
const SWEET := 0.75          ## the throttle that arrives cleanly
const ARRIVE_SECONDS := 7.0  ## and the time to go that it holds
const FAST_SECONDS := 4.0    ## the time to go that full throttle pushes for
const SHED := 6.0            ## on the last stretch, speed is only lost e times in this many seconds
const LAST := 20000.0        ## how long that stretch is
const DROP_MAX := 600.0      ## any faster than this at the edge and you fly past

## Gravity: this near a world or a sun, no faster than would climb its height, and a
## tenth of its radius, in GRAVITY seconds. It fades out past WELL radii.
const GRAVITY := 4.0
const WELL := 30.0

var system := StarSystem.new()
var state := State.OFF
var autopilot := false
var target := "picket"
var speed := 0.0
var charge := 0.0            ## seconds left before the drive catches
var doing := ""              ## "ACCELERATING", "HOLDING", "BRAKING", "SLOWING" or "GATE"
var threading := false       ## the autopilot has the ship for the run through a ring
var passing := ""            ## a place flown past too fast, until you are clear of it


func centre(place: String) -> Vector3:
	# A city or a camp is made for from straight above it, as high as the drive goes.
	if system.on_ground(place):
		var world := system.world_of(place)
		var middle := system.local(world)
		return middle + (system.local(place) - middle).normalized() * system.radius(world) * 1.05
	# A station's lock covers the whole of it, from the door to the far end.
	if StarSystem.hangar(place):
		return system.local(place) + Docking.MOUTH_AT + Vector3(0, 0, _design(place).bounds.get_center().z)
	return system.local(place)


func lock_of(place: String) -> float:
	if system.on_ground(place):
		return TOWN_LOCK
	if StarSystem.hangar(place):
		# Always the same room in front of the door, however deep the station.
		var box := _design(place).bounds
		return maxf(LOCK.kestrel, maxf(box.get_center().z + 700.0, box.size.z / 2.0 + 300.0))
	if StarSystem.outpost(place):
		return LOCK.picket
	if LOCK.has(place):
		return LOCK[place]
	if system.sites.has(place):
		return POD_LOCK
	if not system.is_body(place):
		return GATE_LOCK
	if place == "sun" and system.hole:
		return system.radius(place) * BlackHoles.LOCK
	return system.radius(place) * (1.6 if system.places[place].kind == "star" else 1.05)


func _design(place: String) -> Port:
	return system.places.get(place, {}).get("design", Port.usual(false))


## Everything that can hold the drive down just now.
func places() -> Array:
	var out: Array = system.calls() + system.bodies() + system.sites.keys()
	if system.marked:
		out.append("distress")
	return out


## Where the autopilot lets go: in front of Kestrel's door, on Kestrel's side of the
## outpost, or straight above the ground of a planet or moon.
func approach(place: String, at: Vector3) -> Vector3:
	if system.on_ground(place):
		return centre(place)
	if StarSystem.hangar(place):
		return centre(place) + Vector3(0, 0, -lock_of(place))
	if StarSystem.outpost(place):
			return centre(place) + (centre("kestrel") - centre(place)).normalized() * lock_of(place)
	return centre(place) + (at - centre(place)).normalized() * lock_of(place)


## Metres still to go before a place locks the drive; below zero means locked.
func clear_of(place: String, at: Vector3) -> float:
	return at.distance_to(centre(place)) - lock_of(place)


## The place holding the drive down here, or "". A planet lets go of a nose pointed away.
func locked_by(at: Vector3, forward: Vector3) -> String:
	for place in places():
		if clear_of(place, at) < -0.5 and not system.on_ground(place):
			if system.is_body(place) and not too_low(place, at) and forward.dot((at - centre(place)).normalized()) > 0.3:
				continue
			return place
	return ""


## Down among the hills of a world the drive will not catch, whichever way you point.
func too_low(body: String, at: Vector3) -> bool:
	return at.distance_to(centre(body)) < system.radius(body) + system.floor_of(body)


## The place to head for: what the nose is squarely on, else your course.
func pick(flight: Flight, course: String) -> String:
	# A cry for help often lies right on the way to a station: a nose on it means it.
	if system.marked and clear_of("distress", flight.position) > 0.0:
		var cry := flight.forward().angle_to(centre("distress") - flight.position)
		if cry < 0.06 and (not places().has(course) or cry < flight.forward().angle_to(centre(course) - flight.position) + 0.002):
			return "distress"
	var best := ""
	# Squarely: with a sky full of stations, a near miss means your course.
	var best_angle := 0.06
	for place: String in places():
		if system.is_body(place) or system.on_ground(place) and place != course or clear_of(place, flight.position) <= 0.0:
			continue
		var angle := flight.forward().angle_to(centre(place) - flight.position)
		if angle < best_angle:
			best = place
			best_angle = angle
	# Your course, if the nose is about as near it as anything.
	if places().has(course) and clear_of(course, flight.position) > 0.0 \
			and flight.forward().angle_to(centre(course) - flight.position) < best_angle + 0.05:
		best = course
		best_angle = flight.forward().angle_to(centre(course) - flight.position)
	# A planet or moon, when the nose is on it. A far one is given some slack.
	for body: String in system.bodies():
		var to := centre(body) - flight.position
		var size := maxf(asin(minf(system.radius(body) / to.length(), 1.0)), 0.05)
		var angle := flight.forward().angle_to(to)
		if clear_of(body, flight.position) > 0.0 and angle < size and angle < best_angle:
			best = body
			best_angle = angle
	if best != "":
		return best
	if places().has(course) and clear_of(course, flight.position) > 0.0:
		return course
	if system.wild:
		return "planet" if course == "sun" else "sun"
	return Economy.other(course)


func active() -> bool:
	return state != State.OFF


func cruising() -> bool:
	return state == State.ON


func engage(flight: Flight, course: String) -> void:
	state = State.SPOOL
	charge = SPOOL_TIME
	autopilot = false
	target = pick(flight, course)


func stop() -> void:
	state = State.OFF
	autopilot = false
	speed = 0.0
	doing = ""
	threading = false
	passing = ""


## Out of the far ring with the drive still running.
func carry_on(flight: Flight, course: String, steering: bool) -> void:
	state = State.ON
	charge = 0.0
	threading = false
	target = course
	autopilot = steering
	speed = GATE_SPEED
	doing = "ACCELERATING" if steering else "HOLDING"
	# By hand, the drive holds its speed until it is told otherwise.
	flight.throttle = 1.0 if steering else (HOLD_LOW + HOLD_HIGH) / 2.0
	flight.drifting = false
	# The autopilot comes out already facing its next leg, so it need not slow to turn.
	if steering:
		flight.basis = Basis.looking_at((waypoint(flight.position, course) - flight.position).normalized())
	flight.velocity = flight.forward() * speed


## Whether a place can be flown past: the small ones. Worlds pull you up instead, and
## a gate is flown through.
func overshoots(place: String) -> bool:
	if system.on_ground(place):
		return false
	return StarSystem.hangar(place) or StarSystem.outpost(place) or system.sites.has(place) or place == "distress"


## Seconds to the edge of where you are going, at this speed.
func seconds_to_go(at: Vector3) -> float:
	return maxf(clear_of(target, at), 0.0) / maxf(speed, 1.0)


## The fastest the pull of the worlds and suns round here allows.
func gravity_limit(at: Vector3) -> float:
	var limit := INF
	for body: String in system.bodies():
		var size := maxf(system.radius(body), 1.0)
		var height := maxf(at.distance_to(centre(body)) - size, 0.0)
		var out := height / (WELL * size)
		limit = minf(limit, SLOW + (height + size * 0.1) / GRAVITY * (1.0 + out * out))
	return limit


func is_gate(place: String) -> bool:
	return system.places.has(place) and system.places[place].kind == "gate"


## Back to ordinary flight, at a speed a station will accept.
func drop(flight: Flight) -> void:
	var was := state
	stop()
	if was != State.ON:
		return
	flight.throttle = EXIT_THROTTLE
	flight.velocity = flight.forward() * flight.throttle * flight.top_speed
	flight._turn = Vector2.ZERO


## Seconds to the place, roughly, flying it as the autopilot would.
func eta(at: Vector3) -> float:
	# Coming in, it is the figure the seven second rule goes by: distance over speed.
	if state == State.ON and overshoots(target) and speed > DROP_MAX and seconds_to_go(at) < 30.0:
		return seconds_to_go(at)
	return time_for(at.distance_to(approach(target, at)), speed)


static func time_for(left: float, from: float) -> float:
	var peak := clampf(left / (RAMP + APPROACH), maxf(from, SLOW), TOP)
	var cruising_time := maxf(left - peak * (RAMP + APPROACH), 0.0) / peak
	var floor_speed := ACCEL * RAMP
	return RAMP * log((peak + floor_speed) / (from + floor_speed)) + cruising_time + APPROACH * log(peak / SLOW)


## Call once per frame. Returns "" , "engaged", "arrived", "through" (a gate) or
## "overshot".
## While it is only charging, the ship still flies the ordinary way.
func step(delta: float, flight: Flight) -> String:
	if state == State.SPOOL:
		charge -= delta
		if charge > 0.0:
			return ""
		state = State.ON
		speed = maxf(flight.velocity.length(), SLOW)
		flight.throttle = 1.0
		flight.drifting = false
		return "engaged"
	if state != State.ON:
		return ""
	flight.drifting = false
	if not threading and is_gate(target) and _takes_gate(flight):
		threading = true
	if threading:
		return _thread(delta, flight)
	# A firm drag takes the ship back from the autopilot.
	if autopilot and flight.stick.length() > 0.3:
		autopilot = false
	var off_course := 0.0
	if autopilot:
		off_course = _steer(delta, flight)
	else:
		_fly_by_hand(delta, flight)
	_throttle(delta, flight, off_course)
	var before := flight.position
	flight.velocity = flight.forward() * speed
	flight.position += flight.velocity * delta

	# The miss is over once you are well clear, or slow enough to stop there after all.
	if passing != "" and (not places().has(passing) or speed <= DROP_MAX \
			or clear_of(passing, flight.position) > 1000.0 and flight.forward().dot(centre(passing) - flight.position) < 0.0):
		passing = ""
	# Too fast where you were going: straight past it.
	if passing == "" and places().has(target) and overshoots(target) and speed > DROP_MAX:
		var by := Geometry3D.get_closest_point_to_segment(centre(target), before, flight.position)
		if clear_of(target, by) < 0.0 and clear_of(target, before) >= 0.0 \
				and flight.forward().dot(centre(target) - before) > 0.0:
			passing = target
			return "overshot"

	# A miss goes by beside the place, not through the middle of it.
	if passing != "":
		var from := flight.position - centre(passing)
		var side := from - flight.forward() * from.dot(flight.forward())
		var wide := lock_of(passing) - side.length()
		if wide > 0.0 and from.length() < lock_of(passing) * 1.5:
			var way := side.normalized() if side.length() > 1.0 else flight.basis.y
			flight.position += way * minf(wide, 3.0 * speed * delta)

	# Otherwise a place is never flown through: stop where its lock begins.
	for place in places():
		if place == passing:
			continue
		# Only the one you are making for stops you, of the towns: you pass over the rest.
		if system.on_ground(place) and place != target:
			continue
		var near := Geometry3D.get_closest_point_to_segment(centre(place), before, flight.position)
		if clear_of(place, near) < 0.0 and clear_of(place, flight.position) < clear_of(place, before):
			var out: Vector3 = (near - centre(place)).normalized()
			flight.position = centre(place) + out * lock_of(place)
			# The autopilot only ever arrives where it was sent: anything else it slides round.
			if autopilot and place != target:
				continue
			# The gate you were making for is flown through, not stopped at.
			if place == target and is_gate(place):
				threading = true
				return ""
			target = place
			drop(flight)
			return "arrived"
	return ""


## Near the gate and heading for it, or already inside its reach.
func _takes_gate(flight: Flight) -> bool:
	var to := centre(target) - flight.position
	if to.length() < GATE_LOCK:
		return flight.forward().angle_to(to) < PI / 2.0
	return to.length() < GATE_TAKE and flight.forward().angle_to(to) < (0.5 if autopilot else 0.25)


## Straight at the middle of the ring, whatever the stick is doing.
func _thread(delta: float, flight: Flight) -> String:
	var to := centre(target) - flight.position
	var left := to.length()
	var way := to / maxf(left, 0.001)
	flight._turn = Vector2.ZERO
	var angle := flight.forward().angle_to(way)
	if angle > 0.0001:
		var up := Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
		var want := Basis.looking_at(way, up).get_rotation_quaternion()
		flight.basis = Basis(flight.basis.get_rotation_quaternion().slerp(want, minf(1.0, 3.0 * delta / angle)))
	speed = move_toward(speed, GATE_SPEED, maxf(BRAKE * 2.0, speed) * delta)
	doing = "GATE"
	flight.velocity = way * speed
	if left <= maxf(speed * delta, 30.0):
		flight.position = centre(target)
		return "through"
	flight.position += flight.velocity * delta
	return ""


## The speed the drive eases to for a place: a gate on your course is flown at speed.
func _pace(place: String, distance: float) -> float:
	var slowest := GATE_SPEED if place == target and is_gate(place) else SLOW
	return slowest + maxf(distance, 0.0) / APPROACH


func _throttle(delta: float, flight: Flight, off_course: float) -> void:
	var gain := ACCEL * flight.boost + speed / RAMP
	var limit := minf(minf(_ahead(flight), gravity_limit(flight.position)), TOP)
	var wanted := speed
	var rate := gain
	if autopilot:
		wanted = TOP if overshoots(target) else minf(_pace(target, flight.position.distance_to(approach(target, flight.position))), TOP)
		# Gently near a station, and slowly enough to swing round when pointing the wrong way.
		for station: String in system.calls().filter(func(n: String) -> bool: return not system.on_ground(n) or n == target):
			# A ring already behind you, the one you just came out of, holds nothing back.
			if is_gate(station) and station != target and flight.forward().dot(centre(station) - flight.position) < 0.0:
				continue
			if station == passing or station == target and overshoots(station):
				continue
			wanted = minf(wanted, _pace(station, clear_of(station, flight.position)))
		if off_course > 0.05:
			wanted = minf(wanted, 400.0 / maxf(off_course - 0.05, 0.001))
		rate = gain if wanted > speed else maxf(BRAKE * 2.0, speed)
		doing = "ACCELERATING" if wanted > speed * 1.001 + 1.0 else "BRAKING"
	elif flight.throttle > HOLD_HIGH:
		rate = gain * (flight.throttle - HOLD_HIGH) / (1.0 - HOLD_HIGH)
		wanted = minf(speed + rate * delta, TOP)
		doing = "ACCELERATING"
	elif flight.throttle < HOLD_LOW:
		rate = maxf(BRAKE, speed / 2.0) * (HOLD_LOW - flight.throttle) / HOLD_LOW
		wanted = maxf(speed - rate * delta, SLOW)
		doing = "BRAKING" if speed > SLOW else "HOLDING"
	else:
		doing = "HOLDING"
	if limit < wanted:
		wanted = limit
		if limit < speed:
			rate = maxf(BRAKE * 2.0, speed)
			doing = "SLOWING"
	# Where you are going, the throttle says how hard to push in, and the drive can only
	# shed speed so fast.
	if places().has(target) and overshoots(target) and passing != target \
			and (autopilot or _heading_for(flight, target)):
		var left := maxf(clear_of(target, flight.position), 0.0)
		# The autopilot comes in briskly and holds the seven seconds for the end of it.
		var seconds := ARRIVE_SECONDS if left < LAST * 5.0 else APPROACH
		if not autopilot:
			seconds = lerpf(ARRIVE_SECONDS, FAST_SECONDS, clampf((flight.throttle - SWEET) / (1.0 - SWEET), 0.0, 1.0))
		var soft := SLOW + left / seconds
		if wanted > soft:
			wanted = soft
			if soft < speed:
				rate = maxf(BRAKE * 2.0, speed)
				doing = "SLOWING"
		# On the last stretch no throttle stops you dead either.
		if wanted < speed and left < LAST and limit >= speed:
			rate = minf(rate, speed / SHED + 100.0)
	# Just gone by: the drive gains nothing until you are clear, so the way round is short.
	if passing != "":
		wanted = minf(wanted, DROP_MAX if autopilot else speed)
		rate = maxf(rate, speed / SHED + 100.0)
	speed = move_toward(speed, wanted, rate * delta)


## The fastest that still arrives gently from this distance.
static func _stopping(distance: float) -> float:
	return SLOW + maxf(distance, 0.0) / APPROACH


## Whether the nose is on a place, or near enough that the ship would run into it.
func _heading_for(flight: Flight, place: String) -> bool:
	var to := centre(place) - flight.position
	var along := to.dot(flight.forward())
	var angle := flight.forward().angle_to(to)
	# Close in, a nose anywhere near it counts: the way in to a door is not at its middle.
	return along > 0.0 and (angle < 0.2 or to.length() < LAST * 2.0 and angle < 1.0 \
			or (to - flight.forward() * along).length() < lock_of(place))


## The speed limit set by whatever lies ahead. Open space has none.
func _ahead(flight: Flight) -> float:
	var limit := INF
	var forward := flight.forward()
	for place in places():
		if system.on_ground(place) and place != target:
			continue
		# Where you are going has its own rule, and what you have just missed has none.
		if place == passing or place == target and overshoots(place):
			continue
		var to := centre(place) - flight.position
		var along := to.dot(forward)
		if along <= 0.0:
			continue
		var lock := lock_of(place)
		var miss := (to - forward * along).length()
		if miss < lock:
			limit = minf(limit, _pace(place, along - sqrt(lock * lock - miss * miss)))
		elif place == target and forward.angle_to(to) < 0.2:
			# Roughly pointed at where you are going: ease off, so you can line it up.
			limit = minf(limit, _pace(place, to.length() - lock))
	return limit


func _fly_by_hand(delta: float, flight: Flight) -> void:
	flight._turn = flight._turn.lerp(flight.stick.limit_length(1.0), 1.0 - exp(-10.0 * delta))
	flight.basis = Basis(flight.basis.y.normalized(), -flight._turn.x * TURN * delta) * flight.basis
	flight.basis = Basis(flight.basis.x.normalized(), flight._turn.y * TURN * delta) * flight.basis
	var level := 1.0 - absf(flight.forward().y)
	var tilt := asin(clampf(flight.basis.x.y, -1.0, 1.0))
	flight.basis = Basis(flight.basis.z.normalized(), -tilt * level * minf(1.5 * delta, 1.0)) * flight.basis
	flight.basis = flight.basis.orthonormalized()


## Turns towards the target. Returns how far off the nose still is, in radians.
func _steer(delta: float, flight: Flight) -> float:
	flight._turn = Vector2.ZERO
	var goal := waypoint(flight.position, target)
	var to := (goal - flight.position).normalized()
	var angle := flight.forward().angle_to(to)
	if angle > 0.0001:
		var up := Vector3.UP if absf(to.y) < 0.98 else Vector3.RIGHT
		var want := Basis.looking_at(to, up).get_rotation_quaternion()
		var turn := minf(1.0, TURN * delta / angle)
		flight.basis = Basis(flight.basis.get_rotation_quaternion().slerp(want, turn))
	return angle


## What to point at: the approach, lined up with Kestrel's door, or the edge of
## whatever is in the way.
func waypoint(at: Vector3, place: String) -> Vector3:
	var goal := approach(place, at)
	if StarSystem.hangar(place):
		# Aim short of the approach, so the path swings in from dead ahead of the door.
		goal += Vector3(0, 0, -minf(at.distance_to(goal) * 0.4, 4000.0))
	# Deal with whatever comes first along the way, then with whatever lies on the way
	# round that: going round a giant must not lead back into the moon you just left.
	var aim := goal
	var passed := {}
	for turn in 3:
		var blocker := _in_the_way(at, aim, place, passed)
		if blocker == "":
			break
		passed[blocker] = true
		aim = _round(at, aim, blocker)
	return aim


## The first thing between here and there that has to be gone round, or "".
func _in_the_way(at: Vector3, goal: Vector3, place: String, passed: Dictionary) -> String:
	var blocker := ""
	var first := INF
	for other in places():
		var body: bool = system.is_body(other)
		if body and other == place or passed.has(other) or system.on_ground(other):
			continue
		var c := centre(other)
		var lock: float = lock_of(other)
		# Just out of a ring there is nothing to go round: it is only behind you.
		if is_gate(other) and other != place and at.distance_to(c) < 300.0:
			continue
		var near := Geometry3D.get_closest_point_to_segment(c, at, goal)
		if near.distance_to(c) > lock + (lock * 0.03 if body else 150.0) or near.distance_to(goal) <= 1.0:
			continue
		# Already clear of it and heading away: nothing to go round.
		if (goal - at).dot(at - c) > 0.0 and at.distance_to(c) >= lock * 0.999:
			continue
		if c.distance_to(at) - lock < first:
			first = c.distance_to(at) - lock
			blocker = other
	return blocker


## A point to fly at that passes just outside a place.
func _round(at: Vector3, goal: Vector3, blocker: String) -> Vector3:
	var c := centre(blocker)
	var lock: float = lock_of(blocker)
	# Head just past the edge of it, on the side nearest the way on.
	var wide := lock * (1.1 if system.is_body(blocker) else 1.6)
	var out := at - c
	var far := out.length()
	out /= far
	var side := (goal - c) - out * (goal - c).dot(out)
	side = side.normalized() if side.length() > 1.0 else out.cross(Vector3.RIGHT).normalized()
	if far <= wide:
		return at + (side + out * 0.5) * lock
	var cosine := wide / far
	var tangent := c + (out * cosine + side * sqrt(1.0 - cosine * cosine)) * wide
	return at + (tangent - at) * 1.2
