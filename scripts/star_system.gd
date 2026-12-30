## The planet, its moon and the two stations that orbit them, and where all of it is
## from where you are. No scene code here, so it can be tested alone.
##
## The numbers are too big for the renderer to place exactly, so everything is measured
## from an "anchor" near the ship. A station you are at never moves; the rest turns round it.
class_name StarSystem
extends RefCounted

const STATIONS := ["kestrel", "picket", "gate"]
const BODIES := ["planet", "moon", "sun"]
## The sun, in the direction the light comes from, from the planet's middle.
const SUN_AT := Vector3(3552000.0, 3387000.0, 3450000.0)
const SCOOP := 180000.0          ## this close to the middle of a sun, a ship can draw fuel
const NOWHERE := Vector3(0, 2.0e8, 0)  ## where a station is in a system that has none
static var NAMES := {"kestrel": "KESTREL", "picket": "PICKET", "planet": "TALLOW", "moon": "CINDER", "distress": "MAYDAY", "gate": "GATE", "sun": "SUN"}
const RADIUS := {"planet": 100000.0, "moon": 30000.0, "sun": 120000.0}
const FLOOR := {"planet": 3000.0, "moon": 1000.0, "sun": 15000.0}   ## no flying lower than this
const NEAR := 20000.0           ## this close to something, positions are measured from it

## Where each thing starts, measured from what it circles, and seconds for one orbit.
const ORBITS := {
	"kestrel": {"round": "planet", "at": Vector3(108000, 45000, 137000), "period": 2400.0},
	"moon": {"round": "planet", "at": Vector3(300000, 56000, -396000), "period": 10800.0},
	"picket": {"round": "moon", "at": Vector3(30000, 8000, 46000), "period": 1800.0},
	"gate": {"round": "planet", "at": Vector3(-170000, 30000, 100000), "period": 1.0e12},
}

var time := 0.0
var turn := 0.0                 ## how this system's orbits are swung round
var anchor := "kestrel"
var offset := Vector3.ZERO      ## only used far from everything
var mark := Vector3.ZERO        ## where a cry for help comes from, from the planet's middle
var marked := false             ## someone is there
var wild := false               ## nobody has settled here: no stations and no gate


## Position from the middle of the planet.
func orbit_position(name: String) -> Vector3:
	if name == "distress":
		return mark
	if name == "sun":
		return SUN_AT
	if not ORBITS.has(name):
		return Vector3.ZERO
	var o: Dictionary = ORBITS[name]
	var start: Vector3 = (o.at as Vector3).rotated(Vector3.UP, turn)
	var out := start.normalized()
	var axis := (Vector3.UP - out * out.y).normalized()
	return orbit_position(o.round) + start.rotated(axis, fmod(time / o.period, 1.0) * TAU)


## Where something is in the ship's own measurements.
func local(name: String) -> Vector3:
	if wild and STATIONS.has(name):
		return NOWHERE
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
	if marked and at.distance_to(local("distress")) < NEAR:
		want = "distress"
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


## A point part of the way from one station to the other, clear of the planet and moon.
func between(from: String, to: String, part: float) -> Vector3:
	var at := orbit_position(from).lerp(orbit_position(to), part)
	for body in BODIES:
		var c := orbit_position(body)
		var clear: float = RADIUS[body] * 1.3 + 8000.0
		if at.distance_to(c) < clear:
			at = c + (at - c).normalized() * clear
	return at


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
