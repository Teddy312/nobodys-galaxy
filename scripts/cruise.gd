## Super cruise: the fast drive between places, and the autopilot that can fly it.
## No scene or input code here, so it can be tested and balanced alone.
##
## There is no top speed. Throttle up and the ship keeps gaining, throttle in the
## middle holds, throttle down brakes. The drive eases off by itself for whatever is
## dead ahead, so nothing is ever flown into or through.
class_name Cruise
extends RefCounted

enum State { OFF, SPOOL, ON }

const SPOOL_TIME := 3.0
const ACCEL := 1200.0        ## metres per second, every second, before engine upgrades
const BRAKE := 1800.0        ## how hard the drive counts on braking when it plans a stop
const SLOW := 120.0          ## the speed it drops out at
const TURN := 0.9            ## radians per second; the ship is heavy at these speeds
const EXIT_THROTTLE := 0.35  ## slow enough to dock
const HOLD_LOW := 0.45       ## the throttle between these two holds the speed
const HOLD_HIGH := 0.55

## Mass lock: nobody can cruise within this far of the middle of a place, and cruise ends there.
const LOCK := {"kestrel": 1100.0, "picket": 500.0, "planet": 112000.0, "moon": 35000.0, "distress": 500.0, "gate": 700.0, "sun": 170000.0}

var system := StarSystem.new()
var state := State.OFF
var autopilot := false
var target := "picket"
var speed := 0.0
var charge := 0.0            ## seconds left before the drive catches
var doing := ""              ## "ACCELERATING", "HOLDING", "BRAKING" or "SLOWING"


func centre(place: String) -> Vector3:
	# Kestrel's lock covers the whole station, hull to ring.
	if place == "kestrel":
		return system.local(place) + Docking.MOUTH_AT + Vector3(0, 0, 400)
	return system.local(place)


## Everything that can hold the drive down just now.
func places() -> Array:
	return LOCK.keys().filter(func(p: String) -> bool:
		if system.wild and StarSystem.STATIONS.has(p):
			return false
		return p != "distress" or system.marked)


## Where the autopilot lets go: in front of Kestrel's door, on Kestrel's side of the
## outpost, or straight above the ground of a planet or moon.
func approach(place: String, at: Vector3) -> Vector3:
	match place:
		"kestrel":
			return centre(place) + Vector3(0, 0, -LOCK[place])
		"picket":
			return centre(place) + (centre("kestrel") - centre(place)).normalized() * LOCK[place]
	return centre(place) + (at - centre(place)).normalized() * LOCK[place]


## Metres still to go before a place locks the drive; below zero means locked.
func clear_of(place: String, at: Vector3) -> float:
	return at.distance_to(centre(place)) - LOCK[place]


## The place holding the drive down here, or "". A planet lets go of a nose pointed away.
func locked_by(at: Vector3, forward: Vector3) -> String:
	for place in places():
		if clear_of(place, at) < -0.5:
			if StarSystem.BODIES.has(place) and forward.dot((at - centre(place)).normalized()) > 0.3:
				continue
			return place
	return ""


## The place to head for: the one the nose points at, else the usual course.
func pick(flight: Flight, course: String) -> String:
	var best := ""
	var best_angle := 0.8
	var calls: Array = ([] if system.wild else StarSystem.STATIONS) + (["distress"] if system.marked else [])
	for place: String in calls:
		var angle := flight.forward().angle_to(centre(place) - flight.position)
		if clear_of(place, flight.position) > 0.0 and angle < best_angle:
			best = place
			best_angle = angle
	# A planet or moon, when the nose is on it and nearer its middle than any station.
	for body in StarSystem.BODIES:
		var to := centre(body) - flight.position
		# A far sun is a small target, so it is given some slack.
		var size := maxf(asin(minf(StarSystem.RADIUS[body] / to.length(), 1.0)), 0.08 if body == "sun" else 0.0)
		var angle := flight.forward().angle_to(to)
		if clear_of(body, flight.position) > 0.0 and angle < size * 0.8 and angle < best_angle:
			best = body
			best_angle = angle
	if best != "":
		return best
	if clear_of(course, flight.position) > 0.0:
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


## Back to ordinary flight, at a speed a station will accept.
func drop(flight: Flight) -> void:
	var was := state
	stop()
	if was != State.ON:
		return
	flight.throttle = EXIT_THROTTLE
	flight.velocity = flight.forward() * flight.throttle * flight.top_speed
	flight._turn = Vector2.ZERO


## Seconds to the place, flying it as the autopilot would.
func eta(at: Vector3) -> float:
	var left := maxf(at.distance_to(approach(target, at)), 0.0)
	var gain := ACCEL
	var peak := maxf(sqrt((2.0 * gain * BRAKE * left + BRAKE * speed * speed) / (gain + BRAKE)), speed)
	return (peak - speed) / gain + peak / BRAKE


## Call once per frame. Returns "" , "engaged" or "arrived".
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

	# However fast, a place is never flown through: stop where its lock begins.
	for place in places():
		var near := Geometry3D.get_closest_point_to_segment(centre(place), before, flight.position)
		if clear_of(place, near) < 0.0 and clear_of(place, flight.position) < clear_of(place, before):
			var out: Vector3 = (near - centre(place)).normalized()
			flight.position = centre(place) + out * LOCK[place]
			# The autopilot only ever arrives where it was sent: anything else it slides round.
			if autopilot and place != target:
				continue
			target = place
			drop(flight)
			return "arrived"
	return ""


func _throttle(delta: float, flight: Flight, off_course: float) -> void:
	var gain := ACCEL * flight.boost
	var limit := _ahead(flight)
	var wanted := speed
	var rate := gain
	if autopilot:
		wanted = _stopping(flight.position.distance_to(approach(target, flight.position)))
		# Gently near a station, and slowly enough to swing round when pointing the wrong way.
		for station in StarSystem.STATIONS:
			wanted = minf(wanted, SLOW + maxf(clear_of(station, flight.position), 0.0))
		wanted = minf(wanted, 400.0 / maxf(off_course - 0.05, 0.001))
		rate = gain if wanted > speed else BRAKE * 2.0
		doing = "ACCELERATING" if wanted > speed + 1.0 else "BRAKING"
	elif flight.throttle > HOLD_HIGH:
		rate = gain * (flight.throttle - HOLD_HIGH) / (1.0 - HOLD_HIGH)
		wanted = speed + rate * delta
		doing = "ACCELERATING"
	elif flight.throttle < HOLD_LOW:
		rate = BRAKE * (HOLD_LOW - flight.throttle) / HOLD_LOW
		wanted = maxf(speed - rate * delta, SLOW)
		doing = "BRAKING" if speed > SLOW else "HOLDING"
	else:
		doing = "HOLDING"
	if limit < wanted:
		wanted = limit
		if limit < speed:
			rate = BRAKE * 2.0
			doing = "SLOWING"
	speed = move_toward(speed, wanted, rate * delta)


## The fastest that can still stop in this distance.
static func _stopping(distance: float) -> float:
	return sqrt(SLOW * SLOW + 2.0 * BRAKE * maxf(distance, 0.0))


## The speed limit set by whatever lies ahead. Open space has none.
func _ahead(flight: Flight) -> float:
	var limit := INF
	var forward := flight.forward()
	for place in places():
		var to := centre(place) - flight.position
		var along := to.dot(forward)
		if along <= 0.0:
			continue
		var lock: float = LOCK[place]
		var miss := (to - forward * along).length()
		if miss < lock:
			limit = minf(limit, _stopping(along - sqrt(lock * lock - miss * miss)))
		elif place == target and forward.angle_to(to) < 0.2:
			# Roughly pointed at where you are going: ease off, so you can line it up.
			limit = minf(limit, _stopping(to.length() - lock))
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
	if place == "kestrel":
		# Aim short of the approach, so the path swings in from dead ahead of the door.
		goal += Vector3(0, 0, -minf(at.distance_to(goal) * 0.4, 4000.0))
	# Deal with whatever comes first along the way.
	var blocker := ""
	var first := INF
	for other in places():
		var body: bool = StarSystem.BODIES.has(other)
		if body and other == place:
			continue
		var c := centre(other)
		var lock: float = LOCK[other]
		var near := Geometry3D.get_closest_point_to_segment(c, at, goal)
		if near.distance_to(c) > lock + (lock * 0.03 if body else 150.0) or near.distance_to(goal) <= 1.0:
			continue
		if c.distance_to(at) - lock < first:
			first = c.distance_to(at) - lock
			blocker = other
	if blocker == "":
		return goal
	return _round(at, goal, blocker)


## A point to fly at that passes just outside a place.
func _round(at: Vector3, goal: Vector3, blocker: String) -> Vector3:
	var c := centre(blocker)
	var lock: float = LOCK[blocker]
	# Head just past the edge of it, on the side nearest the way on.
	var wide := lock * (1.1 if StarSystem.BODIES.has(blocker) else 1.6)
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
