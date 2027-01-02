## The galaxy as the player meets it: the simulation's systems, the gates and stations
## in the settled ones, and what each system looks like. No scene code here.
class_name Atlas
extends RefCounted

const SUNS := [  ## class, colour, how common among made-up stars
	["RED DWARF", Color("#ff9a70"), 0.45], ["ORANGE", Color("#ffc184"), 0.2], ["YELLOW", Color("#ffe3b8"), 0.2],
	["WHITE", Color("#e8eeff"), 0.12], ["BLUE", Color("#a8c4ff"), 0.03],
]
## What the named stars really are.
const REAL_SUNS := {
	"Sol": 2, "Alpha Centauri": 2, "Barnard's Star": 0, "Wolf 359": 0, "Sirius": 3, "Epsilon Eridani": 1,
	"Procyon": 2, "Tau Ceti": 2, "Luyten's Star": 0, "Altair": 3, "Vega": 3, "Fomalhaut": 3,
	"Pollux": 1, "Arcturus": 1, "Capella": 2, "Castor": 3, "Aldebaran": 1, "Regulus": 4,
}
const PLACES := ["ANVIL", "BEACON", "CROW", "DUNLIN", "EMBER", "FERRY", "GRANITE", "HARBOUR", "IVORY",
	"JACKDAW", "LOOM", "MERLIN", "NIMBUS", "OSPREY", "PILGRIM", "QUARRY", "RAVEN", "SEXTANT", "TERN", "UMBER"]

const JUMP_MAX := 17.0   ## light years in one jump
const MOONS_MOST := 16
const PLOT_FAR := 600.0    ## furthest a course can be plotted out in the wild
const PLOT_TRIES := 700    ## stars looked out from before giving up
const LEG := 150.0         ## how much of a long way is worked out at a time
const DRY := 12.0          ## added to the cost of a jump to a star with no fuel
const HUBS := 8          ## great stations: the five capitals, Sol and the busiest crossroads

## The one galaxy every game is played in: the same stars, worlds and places each time.
## Only its history differs.
const STARS := 2400

var seed_value := 0      ## this game's history
var star_seed := 0       ## the map and what is in each system
var _plots := {}        ## [from, to] -> the way, once worked out
var _kinds := {}        ## id -> what StarKinds says of it
var galaxy := MilkyWay.new()   ## every star beyond the simulation's
var sim: GalaxySim
var stars: Array[GalaxyMap.Star]
var _gates := {}               ## settled id -> Array[int]
var hubs := {}                 ## system id -> true
var extra := {}                ## system -> [port]: stations the player has built
var founded := {}              ## system -> [port]: stations the powers have put up since
var colonies := {}             ## system id -> true: settled since the game began, in that order
## Borders move as the game goes on; these stay as they were when the galaxy was made.
var _capitals := {}
var _home := 0
## Who holds each star at this moment, when the galaxy is being lived through; the
## sim is always worked out a month ahead.
var lost := {}                  ## system -> culture that built there, for one nobody holds now
var held := PackedInt32Array()


func _init(new_seed: int, stars_of := 0) -> void:
	seed_value = new_seed
	star_seed = new_seed if stars_of == 0 else stars_of
	sim = GalaxySim.new(new_seed, star_seed)
	stars = sim.map.stars
	for f in sim.factions:
		_capitals[f.capital] = true
	_home = sim.factions[Faction.Culture.COMBINE].capital
	_link_gates()
	_pick_hubs()


func _pick_hubs() -> void:
	for f in sim.factions:
		hubs[f.capital] = true
	var rest: Array = _gates.keys()
	for id: int in rest:
		if star(id).name == "Sol":
			hubs[id] = true
	rest.sort_custom(func(a: int, b: int) -> bool:
		return a < b if _gates[a].size() == _gates[b].size() else _gates[a].size() > _gates[b].size())
	for id: int in rest:
		if hubs.size() >= HUBS:
			break
		hubs[id] = true


## A star of the whole galaxy: the first are the simulation's own, the rest the
## Milky Way's.
func star(id: int) -> GalaxyMap.Star:
	return stars[id] if id < stars.size() else galaxy.star(id)


## Every star within `reach` light years of a place, by id.
func near(place: Vector3, reach: float) -> Array:
	var out: Array = galaxy.near(place, reach)
	for s in stars:
		if at(s.id).distance_to(place) <= reach:
			out.append(s.id)
	return out


## What the dice for a star are thrown with: the simulation's own go by the map the save
## was made on, the rest of the galaxy is the same for everyone.
func _seed(id: int) -> int:
	return star_seed if id < stars.size() else STARS


## Whether a system was one of the five powers' capitals.
func capital(id: int) -> bool:
	return _capitals.has(id)


## Where you can dock in a system, the main station first: one to three stations with a
## hangar, one to three outposts in rocks, now and then one of those a pirates' den.
## {id, name, hub, den}
func ports(id: int) -> Array:
	var look := look(id)
	var rock: String = (look.outpost as String).trim_suffix(" ROCK")
	var out: Array = [{"id": "kestrel", "name": look.station, "hub": hubs.has(id), "den": false}]
	var picket := {"id": "picket", "name": rock, "hub": false, "den": false}
	# A young colony has its station and its rock, and no more.
	if not settled(id) or colonies.has(id):
		return out + [picket] + founded.get(id, []) + extra.get(id, [])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d ports %d" % [_seed(id), id])
	var free := PLACES.filter(func(n: String) -> bool: return n != look.station and n != rock)
	for i in range(free.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var keep: String = free[i]
		free[i] = free[j]
		free[j] = keep
	var roll := rng.randf()
	var stations := 3 if hubs.has(id) else 1 + int(roll > 0.55) + int(roll > 0.82)
	for n in range(2, stations + 1):
		out.append({"id": "kestrel%d" % n, "name": free.pop_back(), "hub": false, "den": false})
	out.append(picket)
	roll = rng.randf()
	var rocks := 1 + int(roll > 0.72) + int(roll > 0.95)
	for n in range(2, rocks + 1):
		out.append({"id": "picket%d" % n, "name": free.pop_back(), "hub": false, "den": false})
	if rocks > 1 and id != home() and rng.randf() < 0.25:
		out[-1].den = true
	return out + _ground_ports(id, free) + founded.get(id, []) + extra.get(id, []) + _special_ports(id, out)


## Stations with one job, next to the ordinary ones: the capitals and home have
## shipyards and defences, and other systems now and then one of the rest. Hubs
## build ships themselves.
func _special_ports(id: int, there: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d special %d" % [_seed(id), id])
	var taken := there.map(func(p: Dictionary) -> String: return p.name)
	taken.append_array((_ground_ports(id, []) + founded.get(id, []) + extra.get(id, [])).map(func(p: Dictionary) -> String: return p.name))
	var free := PLACES.filter(func(n: String) -> bool: return not taken.has(n))
	var at_home := id == home()
	var out: Array = []
	for row: Array in [["kestrel_yard", at_home or (not hubs.has(id) and rng.randf() < 0.07)],
			["kestrel_wharf", at_home or (not hubs.has(id) and rng.randf() < 0.18)],
			["kestrel_dock", at_home or rng.randf() < 0.15],
			["kestrel_trade", at_home or rng.randf() < 0.18],
			["kestrel_guard", at_home or capital(id) or rng.randf() < 0.07]]:
		if row[1] and not free.is_empty():
			out.append({"id": row[0], "name": free.pop_at(rng.randi() % free.size()), "hub": false, "den": false})
	return out

var _on_ground := {}   ## system -> its cities and camps


## Places on the ground: now and then a city on a world fit to live on, and more often
## a mining camp on a moon or a harsh planet. Both are ports like any other, with
## "on" naming the world and "dir" the way to it from that world's middle.
func _ground_ports(id: int, free: Array) -> Array:
	if _on_ground.has(id):
		return _on_ground[id]
	var out: Array = []
	if not BlackHoles.is_hole(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d ground %d" % [_seed(id), id])
		var liveable: Array = []
		var harsh: Array = []
		for p: Dictionary in _worlds(id):
			if not Surface.solid(p):
				continue
			if p.get("look", -1) in [Worlds.EARTHLIKE, Worlds.OCEAN, 101]:
				liveable.append(p)
			else:
				harsh.append(p)
		var spare := free.duplicate()
		for sort: Array in [["picket_city", liveable, 0.6, true], ["picket_camp", harsh, 0.7, false]]:
			var roll := rng.randf()
			var pick := rng.randi()
			var dir := Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()).normalized()
			var worlds: Array = sort[1]
			if worlds.is_empty() or spare.is_empty() or (roll > sort[2] and id != home()):
				continue
			out.append({"id": sort[0], "name": spare.pop_front(), "hub": false, "den": false,
				"on": worlds[pick % worlds.size()].name, "city": sort[3], "dir": dir})
	_on_ground[id] = out
	return out


## Puts the stations beyond the first two round worlds and moons of their own.
func _more_stations(out: Array, id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d orbits %d" % [_seed(id), id])
	var by := {}
	for p: Dictionary in out:
		by[p.name] = p
	var used := {by.kestrel.parent: true, by.picket.parent: true}
	for port: Dictionary in ports(id):
		if by.has(port.id):
			continue
		if port.has("on"):
			# Its height is the land's, which whoever draws it works out.
			if by.has(port.on):
				out.append(StarSystem.place(port.id, "station", port.on, by[port.on].radius, 0.0, 0.0, port.name, 0.0,
					{"ground": port.dir, "city": port.city}))
			continue
		var small := StarSystem.outpost(port.id)
		var wanted: Array = ["moon"] if small else ["planet", "giant"]
		var spots: Array = out.filter(func(p: Dictionary) -> bool: return wanted.has(p.kind) and not used.has(p.name))
		if spots.is_empty():
			spots = out.filter(func(p: Dictionary) -> bool: return p.kind == "planet" or p.kind == "giant" or p.kind == "moon")
		var host: Dictionary = spots[rng.randi() % spots.size()]
		if port.has("at") and by.has(port.at[0]):
			# Put where whoever built it chose.
			var away: float = port.at[1]
			if port.at[0] == "sun":
				away = maxf(away, by.sun.radius * 3.0)
			out.append(StarSystem.place(port.id, "station", port.at[0], away, port.at[2], 0.0, port.name, 0.3))
			continue
		used[host.name] = true
		# Starting on the day side, wherever its world is on its way round the sun.
		var top := host
		while top.parent != "sun":
			top = by[top.parent]
		var height: float = host.radius + maxf(3.0e5 if small else 1.5e6, host.radius * (0.2 if small else 0.3))
		var made := StarSystem.place(port.id, "station", host.name, height, top.angle + PI + rng.randf_range(-0.7, 0.7),
			0.0, port.name, 0.3 if small else 0.45)
		if port.den:
			made.hidden = true
		out.append(made)


## Where a star is, in light years from Sol, up being out of the galaxy's plane.
func at(id: int) -> Vector3:
	return Vector3(star(id).pos.x, star(id).height, star(id).pos.y)


func settled(id: int) -> bool:
	return _gates.has(id)


## Settlers have built here: it gets gates to the settled systems next to it.
func settle(id: int) -> void:
	if settled(id):
		return
	var near: Array = star(id).links.filter(func(other: int) -> bool: return settled(other))
	if near.is_empty():
		var best := -1
		for other: int in _gates:
			if best < 0 or distance(id, other) < distance(id, best):
				best = other
		near = [best]
	_gates[id] = near
	for other: int in near:
		_gates[other].append(id)
	colonies[id] = true
	_plots.clear()


## The culture that holds a system now, or -1. A breakaway keeps its parent's ways.
func owner(id: int) -> int:
	var power := holder(id)
	if power >= 0:
		return int(sim.factions[power].culture)
	# What was built there still stands, in somebody's style.
	return int(lost.get(id, Faction.Culture.COMBINE)) if settled(id) else -1


## The name of the power that holds it, which may be a breakaway.
func power(id: int) -> String:
	return "" if holder(id) < 0 else sim.factions[holder(id)].name


func holder(id: int) -> int:
	return star(id).owner if held.is_empty() or id >= held.size() else held[id]


## Where a new pilot starts: the Combine's capital.
func home() -> int:
	return _home


## The systems a gate here leads to.
func gates(id: int) -> Array:
	return _gates.get(id, [])


func _link_gates() -> void:
	var all := stars.filter(func(s: GalaxyMap.Star) -> bool: return s.owner >= 0)
	for s: GalaxyMap.Star in all:
		_gates[s.id] = s.links.filter(func(other: int) -> bool: return star(other).owner >= 0)
	# Every settled system must be reachable: join any island to its nearest neighbour.
	while true:
		var seen := _spread(all[0].id)
		if seen.size() == all.size():
			return
		var best := [-1, -1]
		var near := INF
		for s: GalaxyMap.Star in all:
			if seen.has(s.id):
				continue
			for id: int in seen:
				var d := at(s.id).distance_to(at(id))
				if d < near:
					near = d
					best = [s.id, id]
		_gates[best[0]].append(best[1])
		_gates[best[1]].append(best[0])


## Breadth first over the gates: id -> the id it was reached from.
func _spread(from: int) -> Dictionary:
	var came := {from: from}
	var queue := [from]
	while not queue.is_empty():
		var id: int = queue.pop_front()
		for next: int in gates(id):
			if not came.has(next):
				came[next] = id
				queue.append(next)
	return came


## The star nearest a place in the galaxy, with `fuel` the nearest to draw fuel from.
func nearest(place: Vector3, fuel := false) -> int:
	var best := -1
	var least := INF
	var reach := 20.0
	while best < 0 and reach <= 2560.0:
		for id: int in near(place, reach):
			var d := at(id).distance_to(place)
			if d < least and (not fuel or fuel_star(id)):
				least = d
				best = id
		reach *= 2.0
	return best


## As scoopable(), but without working out what the system looks like.
func fuel_star(id: int) -> bool:
	var sun := star(id).sun
	return sun >= 1 and sun <= 3


## Whether somewhere is too far to plot all the way: the course is then worked out a
## stretch at a time, as you go.
func long_way(from: int, to: int) -> bool:
	return (from >= stars.size() or to >= stars.size()) and distance(from, to) > PLOT_FAR


## Roughly how many jumps a long way is.
func jumps_about(from: int, to: int) -> int:
	return ceili(distance(from, to) / (JUMP_MAX * 0.85))


## The first stretch of a long way: to a star a good distance towards the goal.
func _plot_leg(from: int, to: int) -> Array:
	for stretch: float in [LEG, LEG / 3.0]:
		var waypoint := nearest(at(from).move_toward(at(to), stretch), true)
		if waypoint >= 0 and waypoint != from and distance(waypoint, to) < distance(from, to):
			var path := _plot_wild(from, waypoint)
			if not path.is_empty():
				return path
	return []


## The systems to pass through to get there, ending with it; empty if no gates lead there.
func route(from: int, to: int) -> Array:
	var came := _spread(from)
	var path := []
	if not came.has(to):
		return path
	while to != from:
		path.push_front(to)
		to = came[to]
	return path


## Everything that makes a system look and sound like itself. The same every visit.
## A star the drive can draw fuel from.
func scoopable(id: int) -> bool:
	return ["ORANGE", "YELLOW", "WHITE"].has(look(id)["class"])


func distance(from: int, to: int) -> float:
	return at(from).distance_to(at(to))


## The best way there by any means: gates where they run, jumps of JUMP_MAX where not.
## Lists the systems passed through, ending at the destination; empty if there is no way.
func plot(from: int, to: int) -> Array:
	var key := [from, to]
	if _plots.has(key):
		return _plots[key]
	if from >= stars.size() or to >= stars.size():
		_plots[key] = _plot_leg(from, to) if long_way(from, to) else _plot_wild(from, to)
		return _plots[key]
	var cost := {from: 0.0}
	var came := {}
	var open := {from: true}
	while not open.is_empty():
		var here: int = -1
		for id: int in open:
			if here < 0 or cost[id] < cost[here]:
				here = id
		open.erase(here)
		if here == to:
			break
		var linked: Array = gates(here)
		for star in stars:
			var next: int = star.id
			var step := INF
			if linked.has(next):
				step = 1.0
			elif next != here and distance(here, next) <= JUMP_MAX:
				step = 5.0 + distance(here, next)
			if cost[here] + step < cost.get(next, INF):
				cost[next] = cost[here] + step
				came[next] = here
				open[next] = true
	var path: Array = []
	if came.has(to):
		var at_id := to
		while at_id != from:
			path.push_front(at_id)
			at_id = came[at_id]
	_plots[key] = path
	return path


## The way when an end of it is out in the Milky Way: always looking from whichever star
## seems closest to the goal. Empty if it is too far to work out.
func _plot_wild(from: int, to: int) -> Array:
	var goal := at(to)
	if from == to:
		return []
	var cost := {from: 0.0}
	var came := {}
	var done := {}
	var open: Array = [[0.0, from]]
	for attempt in PLOT_TRIES:
		if open.is_empty():
			break
		var here: int = _pop(open)[1]
		if here == to:
			var path: Array = []
			while here != from:
				path.push_front(here)
				here = came[here]
			return path
		if done.has(here):
			continue
		done[here] = true
		var middle := at(here)
		var around := near(middle, JUMP_MAX)
		# Where stars crowd, only those that make good ground are worth a look.
		if around.size() > 60:
			var far := middle.distance_to(goal)
			var good := around.filter(func(id: int) -> bool: return id == to or far - at(id).distance_to(goal) > JUMP_MAX * 0.7)
			if not good.is_empty():
				around = good
		var steps := {}
		for next: int in around:
			if next != here:
				steps[next] = 5.0 + middle.distance_to(at(next)) + (0.0 if next == to or fuel_star(next) else DRY)
		for next: int in gates(here):
			steps[next] = 1.0
		for next: int in steps:
			var so_far: float = cost[here] + steps[next]
			if so_far < cost.get(next, INF):
				cost[next] = so_far
				came[next] = here
				_push(open, [so_far + at(next).distance_to(goal) * 2.0, next])
	return []


## A heap of [cost, id], cheapest first.
static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0 and heap[(i - 1) / 2][0] > item[0]:
		heap[i] = heap[(i - 1) / 2]
		i = (i - 1) / 2
	heap[i] = item


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	var i := 0
	while i * 2 + 1 < heap.size():
		var low := i * 2 + 1
		if low + 1 < heap.size() and heap[low + 1][0] < heap[low][0]:
			low += 1
		if heap[low][0] >= last[0]:
			break
		heap[i] = heap[low]
		i = low
	if not heap.is_empty():
		heap[i] = last
	return top


## Fills the worlds with moons: a crowd round each giant, now and then one round a rock.
## "moon" and "m2", where people live, are always moons of the first giant.
func _moons(out: Array, rng: RandomNumberGenerator, richness: float) -> void:
	var made := 0
	for p: Dictionary in out.duplicate():
		if p.kind == "moon":
			made += 1
	for p: Dictionary in out.duplicate():
		if p.kind != "planet" and p.kind != "giant":
			continue
		var has: Array = out.filter(func(q: Dictionary) -> bool: return q.parent == p.name and q.kind == "moon")
		var wanted := 0
		if p.kind == "giant":
			wanted = roundi(rng.randi_range(2, 7) * richness)
		elif rng.randf() < 0.3 * richness:
			wanted = 1
		if p.name == "giant":
			wanted = maxi(wanted, 2)
		for i in range(has.size(), wanted):
			var name := "%s.%d" % [p.name, i]
			if p.name == "giant" and i < 2:
				name = "moon" if i == 0 else "m2"
			elif made >= MOONS_MOST:
				break
			var big: bool = p.kind == "giant"
			# Each further out than the last, and clear of it.
			var distance: float = p.radius * (8.0 + i * (4.5 if big else 30.0)) * rng.randf_range(0.9, 1.15)
			out.append(StarSystem.place(name, "moon", p.name, distance, rng.randf() * TAU,
				rng.randf_range(1.2e6, 2.6e6) if name == "moon" else rng.randf_range(2.0e5, 1.6e6),
				"%s %s" % [p.label, "ABCDEFGH"[mini(i, 7)]], rng.randf_range(-0.1, 0.1)))
			made += 1


## The class of a star, as an index into SUNS. `rng` is the star's own dice, thrown only
## where nothing has settled it.
func _sun_class(id: int, rng: RandomNumberGenerator) -> int:
	var sun := 0
	if star(id).sun >= 0:
		sun = star(id).sun
	elif REAL_SUNS.has(star(id).name):
		sun = REAL_SUNS[star(id).name]
	else:
		var roll := rng.randf()
		while roll > SUNS[sun][2] and sun < SUNS.size() - 1:
			roll -= SUNS[sun][2]
			sun += 1
	return sun


## What kind of star it is, and its partner if it has one: {kind, close, partner:
## {kind, au, name}}. See StarKinds. Not for black holes.
func kind(id: int) -> Dictionary:
	if not _kinds.has(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d star %d" % [_seed(id), id])
		var sun := _sun_class(id, rng)
		if _kinds.size() > 4000:
			_kinds.clear()
		if id >= stars.size() and id < MilkyWay.REAL:
			_kinds[id] = StarKinds.made(id, sun, star(id).name)
		else:
			_kinds[id] = StarKinds.real(star(id).name, sun)
	return _kinds[id]


## How far from a system's sun water stays wet, in metres: where people build.
func mild(id: int) -> float:
	if star(id).name == "Sol" and id != home():
		return StarSystem.AU
	return float(StarKinds.KINDS[kind(id).kind].mild) * StarSystem.AU


## The system at its real size: what circles the sun, and where the stations and the
## gates are. Sol is laid out as it really is.
## A system's sun, planets and moons, before anyone builds there.
func _worlds(id: int, rng := RandomNumberGenerator.new()) -> Array:
	if BlackHoles.is_hole(id):
		return _hole_layout(id)
	var look := look(id)
	var out: Array = []
	# A colony's worlds look as they did before anyone came.
	var old := settled(id) and not colonies.has(id)
	var au := StarSystem.AU
	rng.seed = hash("%d worlds %d" % [_seed(id), id])
	var name: String = star(id).name.to_upper()
	var class_at := 0
	for i in SUNS.size():
		if SUNS[i][0] == look["class"]:
			class_at = i
	var what: Dictionary = kind(id)
	var sun_kind: String = what.kind
	var mild: float = mild(id)
	# Round a dead or a failed star only small worlds are left.
	var small: float = 0.35 if ["WHITE_DWARF", "PULSAR", "BROWN_DWARF"].has(sun_kind) else 1.0
	if id == home():
		out = StarSystem.home_layout().filter(func(p: Dictionary) -> bool: return p.kind != "gate")
		# Kestrel's sun is a red dwarf: everything round it is drawn in close.
		for p: Dictionary in out:
			if p.name == "sun":
				p.radius = StarKinds.radius(sun_kind)
				p["mass"] = StarKinds.KINDS[sun_kind].mass
				p["star_kind"] = sun_kind
			elif p.parent == "sun":
				p.distance *= mild / (0.92 * au)
		_moons(out, rng, 1.0)
	elif star(id).name == "Sol":
		out = _sol()
	else:
		out.append(StarSystem.place("sun", "star", "", 0.0, 0.0, StarKinds.radius(sun_kind), "SUN", 0.0,
			{"mass": StarKinds.KINDS[sun_kind].mass, "star_kind": sun_kind}))
		# Red dwarfs keep small families, sun-like stars big ones, hot stars anything.
		var span: Vector2i = [Vector2i(2, 5), Vector2i(4, 9), Vector2i(4, 9), Vector2i(2, 6), Vector2i(2, 6)][class_at]
		var count := rng.randi_range(span.x, span.y)
		var worlds: Array = []
		var inner := rng.randi_range(0, mini(count - 2, 2))
		for i in inner:
			worlds.append(["p%d" % i, "planet", mild * rng.randf_range(0.25, 0.7), rng.randf_range(2.0e6, 5.0e6)])
		worlds.append(["planet", "planet", mild * rng.randf_range(0.92, 1.1), rng.randf_range(4.5e6, 8.0e6)])
		var giant := mild * rng.randf_range(2.0, 2.8)
		worlds.append(["giant", "giant", giant, rng.randf_range(3.0e7, 7.0e7)])
		var far := giant
		for i in count - inner - 2:
			far *= rng.randf_range(1.35, 1.8)
			worlds.append(["o%d" % i, "giant" if rng.randf() < 0.5 else "planet", far, rng.randf_range(3.0e6, 3.0e7)])
		worlds.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
		for i in worlds.size():
			var w: Array = worlds[i]
			out.append(StarSystem.place(w[0], w[1], "sun", w[2], rng.randf() * TAU,
				w[3] * (small if w[1] == "giant" else 1.0),
				"%s %s" % [name, ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"][i]], rng.randf_range(-0.06, 0.06)))
		_moons(out, rng, [0.6, 1.0, 1.0, 0.8, 0.8][class_at])
		var world := 0.0
		var rock := 0.0
		for p: Dictionary in out:
			if p.name == "planet":
				world = p.radius
			elif p.name == "moon":
				rock = p.radius
		var day := {}
		for p: Dictionary in out:
			day[p.name] = p.angle
		out.append(StarSystem.place("kestrel", "station", "planet", world + 1.5e6, day["planet"] + PI + rng.randf_range(-0.7, 0.7), 0.0,
			look.station, 0.45))
		out.append(StarSystem.place("picket", "station", "moon", rock + 3.0e5, day["giant"] + PI + rng.randf_range(-0.7, 0.7), 0.0,
			(look.outpost as String).trim_suffix(" ROCK"), 0.3))
	if not what.partner.is_empty():
		_add_partner(out, id, what.partner, mild)
	Worlds.dress(out, hash("%d looks %d" % [_seed(id), id]), look["class"], mild, old,
		id == home(), star(id).name == "Sol" and id != home())
	return out


## Where everything is in a system: its worlds, then the places people built.
func layout(id: int) -> Array:
	var rng := RandomNumberGenerator.new()
	var out := _worlds(id, rng)
	if BlackHoles.is_hole(id):
		return out
	var mild: float = mild(id)
	if settled(id) or extra.has(id):
		_more_stations(out, id)
	# One gate for each system this one is linked to, out on the side it lies.
	for other: int in gates(id):
		var way := at(other) - at(id)
		out.append(StarSystem.place("gate:%d" % other, "gate", "sun", mild * rng.randf_range(1.15, 1.7),
			atan2(way.z, way.x), 0.0, "%s GATE" % star(other).title().to_upper(), asin(way.y / way.length()) * 0.3))
	return out


## The second sun of a pair far apart, at its real distance: a long haul by super cruise.
## Worlds that could not have lived through it being so near are drawn in.
func _add_partner(out: Array, id: int, partner: Dictionary, mild: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d partner %d" % [_seed(id), id])
	var far: float = float(partner.au) * StarSystem.AU
	var giant := 0.0
	for p: Dictionary in out:
		if p.name == "giant" and p.parent == "sun":
			giant = p.distance
	if giant > far / 3.0:
		var lock := 0.0
		for p: Dictionary in out:
			if p.name == "sun":
				lock = p.radius * 1.6
		for p: Dictionary in out:
			if p.parent == "sun" and p.kind != "gate":
				p.distance = maxf(p.distance * far / 3.0 / giant, lock * 1.5)
	var angle := rng.randf() * TAU
	out.append(StarSystem.place("sun2", "star", "sun", far, angle, StarKinds.radius(partner.kind),
		(partner.name as String).to_upper(), rng.randf_range(-0.2, 0.2),
		{"mass": StarKinds.KINDS[partner.kind].mass, "star_kind": partner.kind, "oval": 0.0}))


## Round a black hole: the hole where a sun would be, and a few burnt-out worlds that
## lived through it, a long way out. The stations are there only for the wild to hide.
func _hole_layout(id: int) -> Array:
	var au := StarSystem.AU
	var name: String = star(id).name.to_upper()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d hole %d" % [_seed(id), id])
	var out: Array = [StarSystem.place("sun", "star", "", 0.0, 0.0, BlackHoles.radius(id), "BLACK HOLE")]
	out.append(StarSystem.place("planet", "planet", "sun", au * rng.randf_range(1.5, 2.5), rng.randf() * TAU, 2.0e6, "%s I" % name, 0.1))
	out.append(StarSystem.place("giant", "planet", "sun", au * rng.randf_range(4.0, 6.0), rng.randf() * TAU, 4.0e6, "%s II" % name, -0.2))
	out.append(StarSystem.place("moon", "moon", "giant", 4.0e8, rng.randf() * TAU, 9.0e5, "%s IIA" % name, 0.1))
	out.append(StarSystem.place("kestrel", "station", "planet", 4.0e6, 0.0, 0.0, "GALILEO", 0.45))
	out.append(StarSystem.place("picket", "station", "moon", 1.5e6, 1.0, 0.0, "CASSINI", 0.3))
	Worlds.dress(out, hash("%d looks %d" % [_seed(id), id]), "RED DWARF", au, false, false, false)
	for p: Dictionary in out:
		if p.kind == "planet" or p.kind == "moon":
			p["look"] = Worlds.CRATERED
			p.erase("ring")
			p.erase("map")
	return out


## How far from its sun a system's asteroid belt runs, or 0 if it has none.
func belt(id: int) -> float:
	if BlackHoles.is_hole(id):
		return 0.0
	return Worlds.belt(layout(id), hash("%d belt %d" % [_seed(id), id]), mild(id),
		star(id).name == "Sol" and id != home())


## Our own system, with the planets where they are on the calendar's day: NASA's figures
## for each orbit at the start of 2000 (angles in degrees), and how long a day lasts.
func _sol() -> Array:
	var au := StarSystem.AU
	var out: Array = [StarSystem.place("sun", "star", "", 0.0, 0.0, StarSystem.SUN_RADIUS, "SOL")]
	# name, kind, label, radius, AU, oval, tilt, longitude, closest at, crosses at, day in hours, lean
	for w: Array in [
			["p1", "planet", "MERCURY", 2.44e6, 0.3871, 0.2056, 7.0, 252.25, 77.46, 48.33, 1407.6, 0.0],
			["p2", "planet", "VENUS", 6.05e6, 0.7233, 0.0068, 3.39, 181.98, 131.6, 76.68, -5832.5, 3.1],
			["planet", "planet", "EARTH", 6.37e6, 1.0, 0.0167, 0.0, 100.46, 102.94, 0.0, 23.93, 23.4],
			["p4", "planet", "MARS", 3.39e6, 1.5237, 0.0934, 1.85, 355.45, 336.06, 49.56, 24.62, 25.2],
			["giant", "giant", "JUPITER", 6.99e7, 5.2029, 0.0484, 1.3, 34.4, 14.73, 100.47, 9.93, 3.1],
			["p6", "giant", "SATURN", 5.82e7, 9.5367, 0.0539, 2.49, 49.95, 92.6, 113.66, 10.66, 26.7],
			["p7", "giant", "URANUS", 2.54e7, 19.189, 0.0473, 0.77, 313.24, 170.95, 74.02, -17.24, 82.2],
			["p8", "giant", "NEPTUNE", 2.46e7, 30.07, 0.0086, 1.77, 304.88, 44.96, 131.78, 16.11, 28.3]]:
		out.append(StarSystem.place(w[0], w[1], "sun", w[4] * au, deg_to_rad(w[7]), w[3], w[2], deg_to_rad(w[6]),
			{"oval": w[5], "node": deg_to_rad(w[9]), "near": deg_to_rad(w[8] - w[9]),
			"day": w[10] * 3600.0, "lean": deg_to_rad(w[11])}))
	# The Moon is named for its month: its size alone would get it a few hours wrong.
	out.append(StarSystem.place("m0", "moon", "planet", 3.844e8, deg_to_rad(218.32), 1.737e6, "LUNA", 0.09,
		{"period": 27.321661 * 86400.0, "oval": 0.0549}))
	out.append(StarSystem.place("moon", "moon", "giant", 1.07e9, 0.8, 2.63e6, "GANYMEDE", 0.01))
	out.append(StarSystem.place("m2", "moon", "giant", 1.88e9, 3.9, 2.41e6, "CALLISTO", -0.01))
	for m: Array in [["p4", 9.38e6, 1.1e4, "PHOBOS"], ["p4", 2.35e7, 6.2e3, "DEIMOS"], ["giant", 4.22e8, 1.82e6, "IO"],
			["giant", 6.71e8, 1.56e6, "EUROPA"], ["p6", 1.22e9, 2.57e6, "TITAN"], ["p6", 2.38e8, 2.52e5, "ENCELADUS"],
			["p6", 5.27e8, 7.64e5, "RHEA"], ["p7", 4.36e8, 7.88e5, "TITANIA"], ["p7", 5.83e8, 7.61e5, "OBERON"],
			["p8", 3.55e8, 1.35e6, "TRITON"]]:
		out.append(StarSystem.place("s_%s" % (m[3] as String).to_lower(), "moon", m[0], m[1], fmod(m[1] * 1.0e-7, TAU), m[2], m[3]))
	out.append(StarSystem.place("kestrel", "station", "planet", 7.9e6, 4.3, 0.0, "GALILEO", 0.45))
	out.append(StarSystem.place("picket", "station", "moon", 2.95e6, 5.0, 0.0, "CASSINI", 0.3))
	return out


func look(id: int) -> Dictionary:
	if BlackHoles.is_hole(id):
		# No sun: the light is the disc's, or only the stars'.
		return {"class": "BLACK HOLE", "sun": Color("#ffb060") if BlackHoles.glows(id) else Color("#8090b0"),
			"station": "GALILEO", "outpost": "CASSINI ROCK", "planet": "%s I" % star(id).name,
			"moon": "%s IIA" % star(id).name}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d star %d" % [_seed(id), id])
	var sun := _sun_class(id, rng)
	var first := rng.randi() % PLACES.size()
	var what: String = kind(id).kind
	var out := {"name": star(id).name, "class": SUNS[sun][0], "kind": what, "close": kind(id).close, "sun": StarKinds.colour(what),
		"hue": rng.randf(), "moon_hue": rng.randf(), "turn": rng.randf() * TAU,
		"planet": "%s I" % star(id).name.to_upper(), "moon": "%s IA" % star(id).name.to_upper(),
		"station": PLACES[first], "outpost": "%s ROCK" % PLACES[(first + 1 + rng.randi() % (PLACES.size() - 1)) % PLACES.size()]}
	if star(id).name == "Sol":
		out.merge({"station": "GALILEO", "outpost": "CASSINI ROCK", "planet": "EARTH", "moon": "GANYMEDE"}, true)
	if id == home():
		out.merge({"hue": 0.0, "moon_hue": 0.0, "turn": 0.0,
			"planet": "TALLOW", "moon": "CINDER", "station": "KESTREL", "outpost": "PICKET ROCK"}, true)
	return out
