## The planet, its moon and the two stations that orbit them, and where all of it is
## from where you are. No scene code here, so it can be tested alone.
##
## The numbers are too big for the renderer to place exactly, so everything is measured
## from an "anchor" near the ship. A station you are at never moves; the rest turns round it.
class_name StarSystem
extends RefCounted

const STATIONS := ["kestrel", "picket"]
const BODIES := ["planet", "moon"]
const NAMES := {"kestrel": "KESTREL", "picket": "PICKET", "planet": "TALLOW", "moon": "CINDER"}
const RADIUS := {"planet": 100000.0, "moon": 30000.0}
const FLOOR := {"planet": 3000.0, "moon": 1000.0}   ## no flying lower than this
const NEAR := 20000.0           ## this close to something, positions are measured from it

## Where each thing starts, measured from what it circles, and seconds for one orbit.
const ORBITS := {
	"kestrel": {"round": "planet", "at": Vector3(108000, 45000, 137000), "period": 2400.0},
	"moon": {"round": "planet", "at": Vector3(300000, 56000, -396000), "period": 10800.0},
	"picket": {"round": "moon", "at": Vector3(30000, 8000, 46000), "period": 1800.0},
}

var time := 0.0
var anchor := "kestrel"
var offset := Vector3.ZERO      ## only used far from everything


## Position from the middle of the planet.
func orbit_position(name: String) -> Vector3:
	if not ORBITS.has(name):
		return Vector3.ZERO
	var o: Dictionary = ORBITS[name]
	var start: Vector3 = o.at
	var out := start.normalized()
	var axis := (Vector3.UP - out * out.y).normalized()
	return orbit_position(o.round) + start.rotated(axis, fmod(time / o.period, 1.0) * TAU)


## Where something is in the ship's own measurements.
func local(name: String) -> Vector3:
	if name == anchor:
		return -offset
	return orbit_position(name) - orbit_position(anchor) - offset


## Measure from somewhere else. Returns what to add to every position held.
func reframe(to: String, extra := Vector3.ZERO) -> Vector3:
	var shift := offset - extra
	if to != anchor:
		shift += orbit_position(anchor) - orbit_position(to)
	anchor = to
	offset = extra
	return shift


## Keeps the measurements close to the ship. `bound_for` is where the drive is heading.
func keep(at: Vector3, bound_for := "") -> Vector3:
	var want := ""
	for station in STATIONS:
		if at.distance_to(local(station)) < NEAR:
			want = station
	# Under way, and clear of everything else: measure from where we are going.
	if bound_for != "" and (want == "" or want == bound_for):
		want = bound_for
	if want == "":
		for body in BODIES:
			if at.distance_to(local(body)) < RADIUS[body] + NEAR:
				want = body
	if want != "":
		return reframe(want) if want != anchor or offset != Vector3.ZERO else Vector3.ZERO
	return reframe(anchor, offset + at) if at.length() > NEAR / 2.0 else Vector3.ZERO


## Keeps the ship out of the planet and the moon. True if it had to.
func hold_off(flight: Flight) -> String:
	for body in BODIES:
		var off := flight.position - local(body)
		var lowest: float = RADIUS[body] + FLOOR[body]
		if off.length() < lowest:
			flight.position = local(body) + off.normalized() * lowest
			flight.bounce(off.normalized())
			return body
	return ""
