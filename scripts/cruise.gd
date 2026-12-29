## Super cruise: the fast drive between places, and the autopilot that can fly it.
## No scene or input code here, so it can be tested and balanced alone.
class_name Cruise
extends RefCounted

enum State { OFF, SPOOL, ON }

const SPOOL_TIME := 3.0
const TOP := 3000.0          ## metres per second at full throttle, before engine upgrades
const ACCEL := 700.0
const SLOW := 120.0          ## the speed it drops out at
const BRAKE := 0.6           ## extra speed allowed per metre still clear of a place
const TURN := 0.9            ## radians per second; the ship is heavy at these speeds
const EXIT_THROTTLE := 0.35  ## slow enough to dock

## Mass lock: nobody can cruise within this far of a place, and cruise ends there.
const LOCK := {"kestrel": 1100.0, "picket": 500.0}

var state := State.OFF
var autopilot := false
var target := "picket"
var speed := 0.0
var charge := 0.0            ## seconds left before the drive catches


static func centre(place: String) -> Vector3:
	# Kestrel's lock covers the whole station, hull to ring.
	return Docking.MOUTH_AT + Vector3(0, 0, 400) if place == "kestrel" else Docking.PICKET_AT


## Where the autopilot lets go: in front of Kestrel's door, or on the near side of the outpost.
static func approach(place: String) -> Vector3:
	if place == "kestrel":
		return Docking.MOUTH_AT + Vector3(0, 0, -700)
	return Docking.PICKET_AT + (centre("kestrel") - Docking.PICKET_AT).normalized() * LOCK["picket"]


## Metres still to go before a place locks the drive; below zero means locked.
static func clear_of(place: String, at: Vector3) -> float:
	return at.distance_to(centre(place)) - LOCK[place]


## The place holding the drive down here, or "".
static func locked_by(at: Vector3) -> String:
	for place in LOCK:
		if clear_of(place, at) < -0.5:
			return place
	return ""


## The place to head for: the one the nose points at, else the usual course.
static func pick(flight: Flight, course: String) -> String:
	var best := course
	var best_angle := 0.8
	for place in LOCK:
		var angle := flight.forward().angle_to(centre(place) - flight.position)
		if clear_of(place, flight.position) > 0.0 and angle < best_angle:
			best = place
			best_angle = angle
	if clear_of(best, flight.position) <= 0.0:
		best = Economy.other(best)
	return best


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


## Back to ordinary flight, at a speed a station will accept.
func drop(flight: Flight) -> void:
	var was := state
	stop()
	if was != State.ON:
		return
	flight.throttle = EXIT_THROTTLE
	flight.velocity = flight.forward() * flight.throttle * flight.top_speed
	flight._turn = Vector2.ZERO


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

	var room := INF
	for place in LOCK:
		room = minf(room, maxf(clear_of(place, flight.position), 0.0))
	var wanted := minf(TOP * flight.boost * maxf(flight.throttle, 0.1), SLOW + room * BRAKE)
	# Slow right down to swing round, so the autopilot never overshoots.
	if autopilot:
		wanted *= clampf(1.0 - off_course / 0.8, 0.05, 1.0)
	speed = move_toward(speed, wanted, (ACCEL if wanted > speed else ACCEL * 4.0) * delta)
	var before := flight.position
	flight.velocity = flight.forward() * speed
	flight.position += flight.velocity * delta

	# However fast, a place is never flown through: stop where its lock begins.
	for place in LOCK:
		var near := Geometry3D.get_closest_point_to_segment(centre(place), before, flight.position)
		if clear_of(place, near) < 0.0 and clear_of(place, flight.position) < clear_of(place, before):
			var out: Vector3 = (near - centre(place)).normalized()
			flight.position = centre(place) + out * LOCK[place]
			target = place
			drop(flight)
			return "arrived"
	return ""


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


## What to point at: the approach, lined up with Kestrel's door, or a way round a station.
static func waypoint(at: Vector3, place: String) -> Vector3:
	var goal := approach(place)
	if place == "kestrel":
		# Aim short of the approach, so the path swings in from dead ahead of the door.
		goal += Vector3(0, 0, -minf(at.distance_to(goal) * 0.4, 4000.0))
	for other in LOCK:
		var c := centre(other)
		var near := Geometry3D.get_closest_point_to_segment(c, at, goal)
		if clear_of(other, near) < 150.0 and near.distance_to(goal) > 1.0:
			var side := near - c
			if side.length() < 1.0:
				side = Vector3.UP
			return c + side.normalized() * (LOCK[other] * 1.6)
	return goal
