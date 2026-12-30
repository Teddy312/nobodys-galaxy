## The galaxy as the player meets it: the simulation's 300 systems, the gates between
## the settled ones, and what each system looks like. No scene code here.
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

var seed_value := 0
var _plots := {}        ## (from, to) -> the way, once worked out
var sim: GalaxySim
var stars: Array[GalaxyMap.Star]
var _gates := {}               ## settled id -> Array[int]


func _init(new_seed: int) -> void:
	seed_value = new_seed
	sim = GalaxySim.new(new_seed)
	stars = sim.map.stars
	_link_gates()


## Where a star is, in light years from Sol, up being out of the galaxy's plane.
func at(id: int) -> Vector3:
	return Vector3(stars[id].pos.x, stars[id].height, stars[id].pos.y)


func settled(id: int) -> bool:
	return stars[id].owner >= 0


func owner(id: int) -> int:
	return stars[id].owner


## Where a new pilot starts: the Combine's capital.
func home() -> int:
	return sim.factions[Faction.Culture.COMBINE].capital


## The systems a gate here leads to.
func gates(id: int) -> Array:
	return _gates.get(id, [])


func _link_gates() -> void:
	var all := stars.filter(func(s: GalaxyMap.Star) -> bool: return s.owner >= 0)
	for s: GalaxyMap.Star in all:
		_gates[s.id] = s.links.filter(func(other: int) -> bool: return settled(other))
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
	var key := Vector2i(from, to)
	if _plots.has(key):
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


func look(id: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d star %d" % [seed_value, id])
	var sun := 0
	if REAL_SUNS.has(stars[id].name):
		sun = REAL_SUNS[stars[id].name]
	else:
		var roll := rng.randf()
		while roll > SUNS[sun][2] and sun < SUNS.size() - 1:
			roll -= SUNS[sun][2]
			sun += 1
	var first := rng.randi() % PLACES.size()
	var out := {"name": stars[id].name, "class": SUNS[sun][0], "sun": SUNS[sun][1],
		"hue": rng.randf(), "moon_hue": rng.randf(), "turn": rng.randf() * TAU,
		"planet": "%s I" % stars[id].name.to_upper(), "moon": "%s IA" % stars[id].name.to_upper(),
		"station": PLACES[first], "outpost": "%s ROCK" % PLACES[(first + 1 + rng.randi() % (PLACES.size() - 1)) % PLACES.size()]}
	if id == home():
		out.merge({"hue": 0.0, "moon_hue": 0.0, "turn": 0.0, "sun": Color("#ffe3b8"),
			"planet": "TALLOW", "moon": "CINDER", "station": "KESTREL", "outpost": "PICKET ROCK"}, true)
	return out


## What a system's two places normally hold, per good. Rich soil and ore show in the shops.
func natural(id: int) -> Dictionary:
	if id == home():
		return Economy.HOME_NATURAL.duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d goods %d" % [seed_value, id])
	var out := {}
	var food := stars[id].food / 3.0
	var ore := stars[id].ore / 3.0
	for port in Economy.PORTS:
		var shelf := []
		for good in Economy.GOODS.size():
			var usual: float = Economy.HOME_NATURAL[port][good] * rng.randf_range(0.75, 1.25)
			if good == 0:
				usual *= 0.7 + food * 0.8
			elif good == 1:
				usual *= 0.7 + ore * 0.8
			shelf.append(clampf(roundf(usual), 20.0, 160.0))
		out[port] = shelf
	return out
