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
const J2000 := 946728000.0      ## the calendar's zero, noon on 1 January 2000, in Unix seconds
const G := 6.674e-11
const SUN_PULL := 1.32712e20    ## our own sun's gravity, G times its mass
const SUN_RADIUS := 6.96e8
## Kilograms to the cubic metre, to weigh a world by its size.
const DENSITY := {"planet": 5500.0, "giant": 1330.0, "moon": 3000.0}
## How oval an orbit is when nobody has said: least and most.
const OVAL := {"planet": [0.01, 0.09], "giant": [0.01, 0.06], "moon": [0.003, 0.03],
	"station": [0.002, 0.012], "gate": [0.0, 0.0], "star": [0.0, 0.0]}
static var NAMES := {}          ## place -> what it is called here

var time := 0.0:
	set(value):
		if value != time:
			time = value
			_known.clear()
var _known := {}                ## name -> where it is, until the clock moves on
var anchor := "kestrel"
var offset := PackedFloat64Array([0.0, 0.0, 0.0])
var mark := PackedFloat64Array([0.0, 0.0, 0.0])  ## where a cry for help comes from,
var mark_by := "sun"         ## measured from this world, which it rides along with
var marked := false             ## someone is there
var hole := false             ## a black hole stands where the sun would
var wild := false               ## nobody has settled here: no stations and no gates
var places := {}                ## name -> what it is and where, round its parent
var sites := {}                 ## things adrift: name -> {"by": world, "offset"}
var belt := 0.0                 ## how far out the asteroid belt runs, 0 for none


func _init() -> void:
	build(home_layout())


## One place: its kind ("star", "planet", "giant", "moon", "station" or "gate"), what it
## circles, how far out, where round it was when the calendar began, how big, and how far
## its orbit is tipped. The rest of the orbit (how long it takes, how oval it is and which
## way it leans) is worked out by build(), unless `more` says.
static func place(name: String, kind: String, parent: String, distance: float, angle: float,
		radius := 0.0, label := "", tilt := 0.0, more := {}) -> Dictionary:
	var out := {"name": name, "kind": kind, "parent": parent, "distance": distance, "angle": angle,
		"tilt": tilt, "radius": radius, "label": label}
	out.merge(more, true)
	return out


## The calendar everything turns by: seconds since it began, from the device's clock.
static func calendar() -> float:
	return Time.get_unix_time_from_system() - J2000


## What a sun or world pulls with: G times its mass, judged from its size.
static func pull(p: Dictionary) -> float:
	if p.kind == "star":
		return SUN_PULL * p.mass if p.has("mass") else SUN_PULL * pow(p.radius / SUN_RADIUS, 1.25)
	return G * DENSITY[p.kind] * 4.0 / 3.0 * PI * pow(p.radius, 3)


## A fraction from 0 to 1 that is always the same for the same place.
static func _chance(p: Dictionary, what: String) -> float:
	return (hash("%s %s %d %s" % [p.name, p.label, int(p.distance), what]) % 100000) / 100000.0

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
		place("kestrel", "station", "planet", 7.6e6, 4.6, 0.0, "KESTREL", 0.45),
		place("picket", "station", "moon", 2.2e6, 5.0, 0.0, "PICKET", 0.3),
		place("gate", "gate", "sun", 1.3 * AU, 2.9, 0.0, "GATE", 0.04),
	]


func build(layout: Array) -> void:
	places.clear()
	_known.clear()
	NAMES = {"distress": "MAYDAY"}
	for p: Dictionary in layout:
		places[p.name] = p.duplicate()
		NAMES[p.name] = p.label
	for p: Dictionary in places.values():
		if p.parent != "":
			_set_orbit(p, places[p.parent])
	anchor = "kestrel"
	offset = PackedFloat64Array([0.0, 0.0, 0.0])
	marked = false
	sites = {}


## One more place in a system already built: a gate to a new colony.
func add(p: Dictionary) -> void:
	places[p.name] = p.duplicate()
	NAMES[p.name] = p.label
	_set_orbit(places[p.name], places[p.parent])


## Something adrift above a world, a little further out than cruise lets you in. The
## number picks which side of it.
func set_site(name: String, by: String, number: int, label: String) -> void:
	if not places.has(by):
		return
	var angle := (number % 3600) / 3600.0 * TAU
	var lift := ((number / 3600) % 100) / 100.0 - 0.5
	var out := Vector3(cos(angle), lift, sin(angle)).normalized() * radius(by) * 1.12
	sites[name] = {"by": by, "offset": PackedFloat64Array([out.x, out.y, out.z])}
	NAMES[name] = label


## A station with a hangar to fly into. Every settled system's first is "kestrel".
static func hangar(name: String) -> bool:
	return name.begins_with("kestrel")


## A small outpost in a rock, with a deck. Every settled system's first is "picket".
static func outpost(name: String) -> bool:
	return name.begins_with("picket")


## Whether a place stands on a world's ground: a city or a camp.
func on_ground(name: String) -> bool:
	return places.get(name, {}).has("ground") or sites.get(name, {}).has("ground")


## The world a city, camp or site stands on.
func world_of(name: String) -> String:
	return sites[name].by if sites.has(name) else places[name].parent


## The way to it from that world's middle, in the world's own ground.
func ground_way(name: String) -> Vector3:
	return sites[name].ground if sites.has(name) else places[name].ground


## How far from that middle it stands.
func ground_high(name: String) -> float:
	return sites[name].distance if sites.has(name) else places[name].distance


func _set_orbit(p: Dictionary, parent: Dictionary) -> void:
	if p.has("ground"):
		# It goes nowhere of its own: it stays on its spot as the world turns.
		p.merge({"period": 1.0e12, "oval": 0.0, "node": 0.0, "near": 0.0, "start": 0.0})
		return
	if not p.has("period"):
		p.period = TAU * sqrt(pow(p.distance, 3) / pull(parent))
	if not p.has("oval"):
		var span: Array = OVAL[p.kind]
		p.oval = lerpf(span[0], span[1], _chance(p, "oval"))
	# Which way it leans: where it crosses the flat, and where it comes closest in.
	if not p.has("node"):
		p.node = _chance(p, "node") * TAU
	if not p.has("near"):
		p.near = _chance(p, "near") * TAU
	p.start = p.angle - p.node - p.near


## Where a place is from the middle of what it circles: an oval, tipped its own way.
func _round_parent(p: Dictionary) -> PackedFloat64Array:
	var e: float = p.oval
	var mean := fposmod(p.start + fmod(time / p.period, 1.0) * TAU, TAU)
	var swung := mean
	for i in 5:
		swung -= (swung - e * sin(swung) - mean) / (1.0 - e * cos(swung))
	var a: float = p.distance
	var x := a * (cos(swung) - e)
	var y := a * sqrt(1.0 - e * e) * sin(swung)
	var u := x * cos(p.near) - y * sin(p.near)
	var v := x * sin(p.near) + y * cos(p.near)
	return PackedFloat64Array([u * cos(p.node) - v * cos(p.tilt) * sin(p.node), v * sin(p.tilt),
		u * sin(p.node) + v * cos(p.tilt) * cos(p.node)])


## A place in the asteroid belt to make for.
func set_belt(number: int) -> void:
	if belt <= 0.0:
		return
	var angle := (number % 3600) / 3600.0 * TAU
	sites["belt"] = {"by": "sun", "offset": PackedFloat64Array([cos(angle) * belt, 0.0, sin(angle) * belt])}
	NAMES["belt"] = "ASTEROID BELT"


## Whether somewhere, measured as the ship is, lies among the rocks of the belt.
func in_belt(at: Vector3) -> bool:
	if belt <= 0.0:
		return false
	var from := at - local("sun")
	# A belt drawn close round a small star is as much narrower.
	var wide := minf(0.06 * AU, belt * 0.03)
	return absf(Vector2(from.x, from.z).length() - belt) < wide and absf(from.y) < wide / 3.0


## The inner and outer edge of a ring, in the planet's radii, and how far above or below
## its middle still counts as in it.
const RING_IN := 1.3
const RING_OUT := 2.3
const RING_DEEP := 6000.0


## The two directions across a ring and the one out of its flat face.
func ring_frame(name: String) -> Basis:
	var up := (turn(name) * Vector3.UP).normalized()
	var a := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	return Basis(a, up, a.cross(up))


## The ring round the ship, if it is in one: whose it is, how far out in radii, where
## in the ring's own plane ("u", "v" and the height "h"), and the plane's directions.
func ring_at(at: Vector3) -> Dictionary:
	for name: String in places:
		var p: Dictionary = places[name]
		if not p.has("ring"):
			continue
		# In full precision: a few metres matter a hundred thousand kilometres out.
		var from := absolute(name)
		var here := absolute(anchor)
		var x: float = here[0] + offset[0] + at.x - from[0]
		var y: float = here[1] + offset[1] + at.y - from[1]
		var z: float = here[2] + offset[2] + at.z - from[2]
		if sqrt(x * x + y * y + z * z) > p.radius * RING_OUT + RING_DEEP:
			continue
		var frame := ring_frame(name)
		var u: float = x * frame.x.x + y * frame.x.y + z * frame.x.z
		var v: float = x * frame.z.x + y * frame.z.y + z * frame.z.z
		var h: float = x * frame.y.x + y * frame.y.y + z * frame.y.z
		var out: float = sqrt(u * u + v * v) / p.radius
		if absf(h) < RING_DEEP and out > RING_IN and out < RING_OUT:
			return {"world": name, "out": out, "u": u, "v": v, "h": h,
				"a": frame.x, "up": frame.y, "b": frame.z}
	return {}


## A place in each ring to make for, on the sunny side, just over the rocks.
func set_rings() -> void:
	for name: String in places:
		var p: Dictionary = places[name]
		if not p.has("ring"):
			continue
		var frame := ring_frame(name)
		var sun := offset_between("sun", name).normalized()
		var out := sun - frame.y * sun.dot(frame.y)
		if out.length() < 0.01:
			out = frame.x
		var over: Vector3 = out.normalized() * float(p.radius) * 1.62 + frame.y * 60.0
		sites["ring:" + name] = {"by": name, "offset": PackedFloat64Array([over.x, over.y, over.z])}
		NAMES["ring:" + name] = "%s RINGS" % p.label


## Which way a world is turned just now. Moons keep one face to what they circle, and
## so does a world marked "locked".
func turn(name: String) -> Basis:
	if not places.has(name):
		return Basis.IDENTITY
	var p: Dictionary = places[name]
	if p.kind == "moon" or p.has("locked"):
		var face := offset_between(p.parent, name).normalized()
		var up := Vector3(sin(p.node) * sin(p.tilt), cos(p.tilt), -cos(p.node) * sin(p.tilt))
		var side := face.cross(up).normalized()
		return Basis(face, side.cross(face), side)
	var day: float = p.get("day", lerpf(9.0, 40.0, _chance(p, "day")) * 3600.0)
	var lean: float = p.get("lean", _chance(p, "lean") * 0.5)
	var axis := Basis(Vector3.RIGHT.rotated(Vector3.UP, _chance(p, "axis") * TAU), lean)
	return axis * Basis(Vector3.UP, fmod(time / day, 1.0) * TAU)


## Whether a station is there at all: out in the wild only what you built is.
func open(name: String) -> bool:
	return not wild or places[name].get("own", false)


func is_station(name: String) -> bool:
	return places.has(name) and places[name].radius == 0.0


func is_body(name: String) -> bool:
	return places.has(name) and places[name].radius > 0.0


## The sun, planets and moons.
func bodies() -> Array:
	return places.keys().filter(is_body)


## Stations and gates: the places a ship can be called to.
func calls() -> Array:
	return places.keys().filter(func(n: String) -> bool: return is_station(n) and open(n) and not places[n].get("hidden", false))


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
		var base := absolute(mark_by)
		return PackedFloat64Array([base[0] + mark[0], base[1] + mark[1], base[2] + mark[2]])
	if sites.has(name):
		var under := absolute(sites[name].by)
		var up: PackedFloat64Array = sites[name].get("offset", PackedFloat64Array())
		if sites[name].has("ground"):
			# It goes round with the ground it lies on.
			var out: Vector3 = turn(sites[name].by) * (sites[name].ground as Vector3) * float(sites[name].distance)
			up = PackedFloat64Array([out.x, out.y, out.z])
		return PackedFloat64Array([under[0] + up[0], under[1] + up[1], under[2] + up[2]])
	var seen: Variant = _known.get(name)
	if seen != null:
		return seen
	if not places.has(name):
		return PackedFloat64Array([0.0, 0.0, 0.0])
	var p: Dictionary = places[name]
	if p.parent == "":
		return PackedFloat64Array([0.0, 0.0, 0.0])
	var out := absolute(p.parent).duplicate()
	var round := _round_parent(p) if not p.has("ground") else PackedFloat64Array([0.0, 0.0, 0.0])
	if p.has("ground"):
		var stand: Vector3 = turn(p.parent) * (p.ground as Vector3)
		var far: float = p.distance
		round = PackedFloat64Array([stand.x * far, stand.y * far, stand.z * far])
	for i in 3:
		out[i] += round[i]
	_known[name] = out
	return out


## From b to a.
func offset_between(a: String, b: String) -> Vector3:
	var x := absolute(a)
	var y := absolute(b)
	return Vector3(x[0] - y[0], x[1] - y[1], x[2] - y[2])


## Where something is in the ship's own measurements.
func local(name: String) -> Vector3:
	if name != "distress" and not sites.has(name) and (not places.has(name) or (is_station(name) and not open(name))):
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


## Keeps the measurements close to the ship. Everything is on the move, so what they are
## taken from is what the ship goes along with: the station, world or sun it is by.
## `heading` is what the drive is making for.
func keep(at: Vector3, heading := "") -> Vector3:
	# At a station or a cry for help, it is the thing that holds still; coming up on one
	# it is what positions are measured from, or it would slide out of your sights.
	var want := anchor
	var closest := APPROACHING
	var called := INF
	for name: String in calls() + sites.keys() + (["distress"] if marked else []):
		var d := at.distance_to(local(name))
		if d < NEAR:
			return reframe(name) if name != anchor or offset != PackedFloat64Array([0.0, 0.0, 0.0]) else Vector3.ZERO
		called = minf(called, d)
		if d < closest:
			closest = d
			want = name
	# In a ring you go round with its planet, so that the rocks hold still.
	var ringed := ring_at(at)
	if not ringed.is_empty():
		want = ringed.world
	# A world wins when you are nearer its ground than any of those, and near enough
	# for its size.
	var ground := called if ringed.is_empty() else -INF
	for body: String in bodies():
		var height := at.distance_to(local(body)) - radius(body)
		if height < ground and height < radius(body) + APPROACHING:
			ground = height
			want = body
	# What you are making for, once near enough that its own motion matters.
	if ringed.is_empty() and called > NEAR * 10.0 and (places.has(heading) or sites.has(heading) or heading == "distress" and marked):
		if at.distance_to(local(heading)) < maxf(radius(heading) * 6.0, APPROACHING):
			want = heading
	if want == anchor and at.length() <= DRIFT:
		return Vector3.ZERO
	var old := absolute(anchor)
	var new := absolute(want)
	return _measure(want, PackedFloat64Array([old[0] + offset[0] + at.x - new[0],
		old[1] + offset[1] + at.y - new[1], old[2] + offset[2] + at.z - new[2]]))


## Puts the cry for help part of the way from one station to another.
func set_mark(from: String, to: String, part: float) -> void:
	var at := between(from, to, part)
	var near := from if part < 0.5 else to
	mark_by = places[near].parent if places.has(near) else "sun"
	var base := absolute(mark_by)
	mark = PackedFloat64Array([at[0] - base[0], at[1] - base[1], at[2] - base[2]])
	marked = true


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
