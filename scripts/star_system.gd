## One star system at its real size: the sun, its planets and moons, the two stations,
## the jump gates, and where all of it is from where you are. No scene code here, so it
## can be tested alone.
##
## The numbers are far too big for the renderer, or for Vector3, so places are kept in
## full precision and everything handed out is measured from a point near the ship.
class_name StarSystem
extends RefCounted

const AU := 1.496e11            ## metres from the Earth to its sun
const LS := 2.998e8             ## metres light goes in a second
const NEAR := 20000.0           ## this close to a station, it holds still and the rest turns
const APPROACHING := 3.0e6   ## closer than this, positions are measured from a station
const DRIFT := 10000.0          ## further than this from the measuring point, measure anew
const NOWHERE := Vector3(0, 2.0e8, 0)  ## where a station is in a system that has none
const PORTS := ["kestrel", "picket"]
static var NAMES := {}          ## place -> what it is called here

var time := 0.0:
	set(value):
		if value != time:
			time = value
			_known.clear()
var _known := {}                ## name -> where it is, until the clock moves on
var anchor := "kestrel"
var offset := PackedFloat64Array([0.0, 0.0, 0.0])
var mark := PackedFloat64Array([0.0, 0.0, 0.0])  ## where a cry for help comes from
var marked := false             ## someone is there
var wild := false               ## nobody has settled here: no stations and no gates
var places := {}                ## name -> what it is and where, round its parent


func _init() -> void:
	build(home_layout())


## One place: its kind ("star", "planet", "giant", "moon", "station" or "gate"), what it
## circles, how far out, at what angle and tilt, how big, and seconds for one orbit.
static func place(name: String, kind: String, parent: String, distance: float, angle: float,
		radius := 0.0, label := "", tilt := 0.0, period := 0.0) -> Dictionary:
	return {"name": name, "kind": kind, "parent": parent, "distance": distance, "angle": angle,
		"tilt": tilt, "radius": radius, "period": period, "label": label}


## Kestrel's own system, and what any system is until another is built.
static func home_layout() -> Array:
	return [
		place("sun", "star", "", 0.0, 0.0, 5.5e8, "SUN"),
		place("p1", "planet", "sun", 0.38 * AU, 4.1, 2.6e6, "EMBERLY", 0.05),
		place("planet", "planet", "sun", 0.92 * AU, 0.9, 6.1e6, "TALLOW", 0.02),
		place("giant", "giant", "sun", 2.1 * AU, 1.9, 6.4e7, "BRONTE", 0.03),
		place("moon", "moon", "giant", 9.0e8, 0.7, 1.9e6, "CINDER", 0.08),
		place("m2", "moon", "giant", 1.6e9, 3.6, 1.1e6, "WICK", -0.05),
		place("p4", "giant", "sun", 5.4 * AU, 4.9, 2.6e7, "PALLID", -0.04),
		place("kestrel", "station", "planet", 7.6e6, 4.6, 0.0, "KESTREL", 0.45, 86400.0),
		place("picket", "station", "moon", 2.2e6, 5.0, 0.0, "PICKET", 0.3, 86400.0),
		place("gate", "gate", "sun", 1.3 * AU, 2.9, 0.0, "GATE", 0.04),
	]


func build(layout: Array) -> void:
	places.clear()
	_known.clear()
	NAMES = {"distress": "MAYDAY"}
	for p: Dictionary in layout:
		places[p.name] = p
		NAMES[p.name] = p.label
	anchor = "kestrel"
	offset = PackedFloat64Array([0.0, 0.0, 0.0])
	marked = false


## A station with a hangar to fly into. Every settled system's first is "kestrel".
static func hangar(name: String) -> bool:
	return name.begins_with("kestrel")


## A small outpost in a rock, with a deck. Every settled system's first is "picket".
static func outpost(name: String) -> bool:
	return name.begins_with("picket")


func is_station(name: String) -> bool:
	return places.has(name) and places[name].radius == 0.0


func is_body(name: String) -> bool:
	return places.has(name) and places[name].radius > 0.0


## The sun, planets and moons.
func bodies() -> Array:
	return places.keys().filter(is_body)


## Stations and gates: the places a ship can be called to.
func calls() -> Array:
	return [] if wild else places.keys().filter(func(n: String) -> bool: return is_station(n) and not places[n].get("hidden", false))


func gates() -> Array:
	return calls().filter(func(n: String) -> bool: return places[n].kind == "gate")


func radius(name: String) -> float:
	return places[name].radius if places.has(name) else 0.0


## No flying lower than this over a body.
func floor_of(name: String) -> float:
	var r := radius(name)
	return r * 0.1 if places[name].kind == "star" else maxf(r * 0.004, 1000.0)


## A ship can draw fuel from the sun from this close to its middle.
func scoop_range() -> float:
	return radius("sun") * 1.75


## Where something is from the middle of the sun, in full precision.
func absolute(name: String) -> PackedFloat64Array:
	if name == "distress":
		return mark
	var seen: Variant = _known.get(name)
	if seen != null:
		return seen
	if not places.has(name):
		return PackedFloat64Array([0.0, 0.0, 0.0])
	var p: Dictionary = places[name]
	if p.parent == "":
		return PackedFloat64Array([0.0, 0.0, 0.0])
	var out := absolute(p.parent).duplicate()
	var angle: float = p.angle
	if p.period > 0.0:
		angle += fmod(time / p.period, 1.0) * TAU
	var d: float = p.distance
	out[0] += d * cos(p.tilt) * cos(angle)
	out[1] += d * sin(p.tilt)
	out[2] += d * cos(p.tilt) * sin(angle)
	_known[name] = out
	return out


## From b to a.
func offset_between(a: String, b: String) -> Vector3:
	var x := absolute(a)
	var y := absolute(b)
	return Vector3(x[0] - y[0], x[1] - y[1], x[2] - y[2])


## Where something is in the ship's own measurements.
func local(name: String) -> Vector3:
	if name != "distress" and (not places.has(name) or (wild and is_station(name))):
		return NOWHERE
	var x := absolute(name)
	var y := absolute(anchor)
	return Vector3(x[0] - y[0] - offset[0], x[1] - y[1] - offset[1], x[2] - y[2] - offset[2])


## Measure from `to`, plus `extra`. Returns what to add to every position held.
func reframe(to: String, extra := Vector3.ZERO) -> Vector3:
	return _measure(to, PackedFloat64Array([extra.x, extra.y, extra.z]))


func _measure(to: String, extra: PackedFloat64Array) -> Vector3:
	var old := absolute(anchor)
	var new := absolute(to)
	var shift := Vector3(old[0] + offset[0] - new[0] - extra[0],
		old[1] + offset[1] - new[1] - extra[1], old[2] + offset[2] - new[2] - extra[2])
	anchor = to
	offset = extra
	return shift


## Keeps the measurements close to the ship.
func keep(at: Vector3) -> Vector3:
	# At a station or a cry for help, it is the thing that holds still; coming up on one
	# it is what positions are measured from, or it would slide out of your sights.
	var want := anchor
	var closest := APPROACHING
	for name: String in calls() + (["distress"] if marked else []):
		var d := at.distance_to(local(name))
		if d < NEAR:
			return reframe(name) if name != anchor or offset != PackedFloat64Array([0.0, 0.0, 0.0]) else Vector3.ZERO
		if d < closest:
			closest = d
			want = name
	if closest == APPROACHING:
		for body: String in bodies():
			if at.distance_to(local(body)) < radius(body) * 1.5:
				want = body
	if want == anchor and at.length() <= DRIFT:
		return Vector3.ZERO
	var old := absolute(anchor)
	var new := absolute(want)
	return _measure(want, PackedFloat64Array([old[0] + offset[0] + at.x - new[0],
		old[1] + offset[1] + at.y - new[1], old[2] + offset[2] + at.z - new[2]]))


## A point part of the way from one place to another, clear of every body.
func between(from: String, to: String, part: float) -> PackedFloat64Array:
	var a := absolute(from)
	var b := absolute(to)
	var at := PackedFloat64Array([lerpf(a[0], b[0], part), lerpf(a[1], b[1], part), lerpf(a[2], b[2], part)])
	for body: String in bodies():
		var c := absolute(body)
		var x: float = at[0] - c[0]
		var y: float = at[1] - c[1]
		var z: float = at[2] - c[2]
		var d := sqrt(x * x + y * y + z * z)
		var clear: float = radius(body) * 1.3 + 8000.0
		if d < clear:
			d = maxf(d, 1.0)
			at = PackedFloat64Array([c[0] + x / d * clear, c[1] + y / d * clear, c[2] + z / d * clear])
	return at


## Keeps the ship out of the sun, planets and moons. The one it had to, or "".
func hold_off(flight: Flight) -> String:
	for body: String in bodies():
		var off := flight.position - local(body)
		var lowest: float = radius(body) + floor_of(body)
		if off.length() < lowest:
			flight.position = local(body) + off.normalized() * lowest
			flight.bounce(off.normalized())
			return body
	return ""
