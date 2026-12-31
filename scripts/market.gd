## Every shelf in the galaxy. Goods are made by works, carried from where there are many
## to where there are few, and used up. Nothing refills by itself. No scene code here.
class_name Market
extends RefCounted

const PERIOD := 30.0          ## seconds: how often each far system is worked out
const NEAR_PERIOD := 2.0      ## and the one you are in
const LOCAL_RATE := 15.0       ## units of a good a minute that can move inside a system
const GATE_RATE := 15.0        ## and through one gate
const GATE_PULL := 0.2       ## share of the difference that moves through a gate in a minute
const AWAY_LONGEST := 4 * 3600.0   ## the trade goes on this long with the game closed
const AWAY_STEPS := 24


class Place:
	var id := ""
	var works: Array = []                 ## numbers into Industry.WORKS
	var stock: Array[float] = []
	var want := PackedFloat32Array()      ## how full each shelf is kept
	var make := PackedFloat32Array()      ## what the works can make in a minute
	var use := PackedFloat32Array()       ## what people use up in a minute


class Sys:
	var id := -1
	var places: Array[Place] = []
	var links: Array = []
	var want := PackedFloat32Array()      ## summed over the places


var systems := {}                ## star id -> Sys
var atlas: Atlas
var history: History             ## for who holds what and who is at war
var made := PackedFloat64Array()     ## tallies, for balancing
var used := PackedFloat64Array()
var unmet := PackedFloat64Array()
var _order: Array = []
var _cursor := 0
var _due := 0.0
var _near := 0.0


func _init(its_atlas: Atlas = null) -> void:
	made.resize(Industry.COUNT)
	used.resize(Industry.COUNT)
	unmet.resize(Industry.COUNT)
	atlas = its_atlas
	if atlas == null:
		_add(-1, [{"id": "kestrel", "den": false, "hub": false}, {"id": "picket", "den": false, "hub": false}],
			1.5, 1.5, true, [], 0)
	else:
		for star in atlas.stars:
			if atlas.settled(star.id):
				_add(star.id, atlas.ports(star.id), star.food, star.ore, star.id == atlas.home(), atlas.gates(star.id),
					atlas.seed_value)
	_size_works()
	_order = systems.keys()


func _add(id: int, ports: Array, food: float, ore: float, home: bool, links: Array, seed_value: int) -> Sys:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d works %d" % [seed_value, id])
	var out := Sys.new()
	out.id = id
	out.links = links
	var works := Industry.works(ports, food, ore, home, rng)
	out.want.resize(Industry.COUNT)
	for p: Dictionary in ports:
		var place := Place.new()
		place.id = p.id
		place.works = works[p.id]
		place.want.resize(Industry.COUNT)
		place.make.resize(Industry.COUNT)
		place.use.resize(Industry.COUNT)
		var use := Industry.use_of(Economy.kind(p.id))
		for good in Industry.COUNT:
			place.use[good] = use.get(good, 0.0) * (2.0 if p.hub else 1.0)
			var level := Industry.PASSING
			if place.use[good] >= 0.15:
				level = Industry.USED_HERE
			for n: int in place.works:
				if Industry.WORKS[n].needs.has(good):
					level = Industry.PUT_IN
			for n: int in place.works:
				if Industry.WORKS[n].makes == good:
					level = Industry.MADE_HERE
			# No two places are quite the same, except the two a new pilot learns on.
			if not home:
				level *= rng.randf_range(0.85, 1.15) * (1.3 if p.hub else 1.0)
			place.want[good] = roundf(level)
			place.stock.append(place.want[good])
			out.want[good] += place.want[good]
		out.places.append(place)
	systems[id] = out
	return out


## Builds the works big enough, all told, for what is asked of them.
func _size_works() -> void:
	var asked := PackedFloat64Array()
	asked.resize(Industry.COUNT)
	var weight := PackedFloat64Array()
	weight.resize(Industry.COUNT)
	for sys: Sys in systems.values():
		for place in sys.places:
			for good in Industry.COUNT:
				asked[good] += place.use[good]
			for n: int in place.works:
				weight[Industry.WORKS[n].makes] += 1.0
	# What the factories eat is asked for too: last works first, as each feeds on earlier ones.
	for n in range(Industry.WORKS.size() - 1, -1, -1):
		var w: Dictionary = Industry.WORKS[n]
		for need: int in w.needs:
			asked[need] += asked[w.makes] * w.needs[need]
	for sys: Sys in systems.values():
		for place in sys.places:
			for n: int in place.works:
				var good: int = Industry.WORKS[n].makes
				place.make[good] = asked[good] * Industry.SPARE / maxf(weight[good], 1.0)


func place(system: int, port: String) -> Place:
	var sys: Sys = systems.get(system)
	if sys != null:
		for p in sys.places:
			if p.id == port:
				return p
	return null


## The shelf of a port. A port nobody has heard of gets an empty one of its own.
func shelf(system: int, port: String) -> Array[float]:
	var at := place(system, port)
	if at != null:
		return at.stock
	var sys: Sys = systems.get(system)
	if sys == null:
		sys = Sys.new()
		sys.id = system
		sys.want.resize(Industry.COUNT)
		systems[system] = sys
	at = Place.new()
	at.id = port
	at.want.resize(Industry.COUNT)
	at.make.resize(Industry.COUNT)
	at.use.resize(Industry.COUNT)
	for good in Industry.COUNT:
		at.want[good] = Industry.PASSING
		at.stock.append(Industry.PASSING)
		sys.want[good] += at.want[good]
	sys.places.append(at)
	return at.stock


## Time passes. The system you are in moves smoothly; the rest take turns.
func tick(delta: float, here: int) -> void:
	_near += delta
	if _near >= NEAR_PERIOD:
		var sys: Sys = systems.get(here)
		if sys != null:
			_work(sys, _near / 60.0, false)
		_near = 0.0
	_due += delta * _order.size() / PERIOD
	var turns := mini(int(_due), _order.size())
	_due -= turns
	for i in turns:
		_cursor = (_cursor + 1) % _order.size()
		var id: int = _order[_cursor]
		# The one you are in has had its own making and using, but still trades.
		if id == here:
			_freight(systems[id], PERIOD / 60.0)
		else:
			_work(systems[id], PERIOD / 60.0, true)


## The game was closed, or hours are being skipped.
func away(seconds: float) -> void:
	var gone := clampf(seconds, 0.0, AWAY_LONGEST)
	if gone < PERIOD:
		return
	var steps := clampi(ceili(gone / 600.0), 1, AWAY_STEPS)
	for i in steps:
		step(gone / steps)


## Every system at once.
func step(seconds: float) -> void:
	for id: int in _order:
		_work(systems[id], seconds / 60.0, true)


func _faction(system: int) -> Faction:
	if history == null or system < 0:
		return null
	var holder := atlas.holder(system)
	return null if holder < 0 else history.sim.factions[holder]


## One system: its works make, its people use, and goods move.
func _work(sys: Sys, minutes: float, freight: bool) -> void:
	var owner := _faction(sys.id)
	var war := owner != null and not owner.wars.is_empty()
	for p in sys.places:
		var stock := p.stock
		for good in Industry.COUNT:
			var wanted := p.use[good] * minutes
			if wanted <= 0.0:
				continue
			if war:
				wanted *= Industry.WAR_USE.get(good, 1.0)
			var got := minf(wanted, stock[good])
			stock[good] -= got
			used[good] += got
			unmet[good] += wanted - got
		for n: int in p.works:
			var w: Dictionary = Industry.WORKS[n]
			var good: int = w.makes
			# Works stop when the shelf is full, or when there is nothing to feed them.
			var amount := minf(p.make[good] * minutes, p.want[good] - stock[good])
			if amount <= 0.0:
				continue
			var needs: Dictionary = w.needs
			for need: int in needs:
				amount = minf(amount, stock[need] / needs[need])
			for need: int in needs:
				stock[need] -= amount * needs[need]
				used[need] += amount * needs[need]
			stock[good] += amount
			made[good] += amount
	_move_inside(sys, minutes)
	if freight:
		_freight(sys, minutes)


## Shuttles take from the shelves that can spare it to those that are short.
func _move_inside(sys: Sys, minutes: float) -> void:
	if sys.places.size() < 2:
		return
	for good in Industry.COUNT:
		var spare := 0.0
		var short := 0.0
		for p in sys.places:
			var keep := p.want[good] * (0.6 if p.make[good] > 0.0 else 1.0)
			spare += maxf(p.stock[good] - keep, 0.0)
			if p.make[good] <= 0.0:
				short += maxf(p.want[good] - p.stock[good], 0.0)
		var moved := minf(minf(spare, short), LOCAL_RATE * minutes)
		if moved <= 0.0:
			continue
		for p in sys.places:
			var keep := p.want[good] * (0.6 if p.make[good] > 0.0 else 1.0)
			var over := maxf(p.stock[good] - keep, 0.0)
			if p.make[good] <= 0.0:
				p.stock[good] += maxf(p.want[good] - p.stock[good], 0.0) * moved / short
			p.stock[good] -= over * moved / spare


## Freighters through the gates, from the fuller system to the emptier. None cross
## between powers at war. Each gate is worked from its lower end.
func _freight(sys: Sys, minutes: float) -> void:
	var owner := _faction(sys.id)
	for other: int in sys.links:
		if other < sys.id:
			continue
		var far: Sys = systems.get(other)
		if far == null:
			continue
		if owner != null and not owner.wars.is_empty() and owner.wars.has(atlas.holder(other)):
			continue
		for good in Industry.COUNT:
			var a := 0.0
			var b := 0.0
			for p in sys.places:
				a += p.stock[good]
			for p in far.places:
				b += p.stock[good]
			var gap := a / sys.want[good] - b / far.want[good]
			if absf(gap) < 0.04:
				continue
			var from := sys if gap > 0.0 else far
			var to := far if gap > 0.0 else sys
			var have := a if gap > 0.0 else b
			var moved := minf(absf(gap) * minf(sys.want[good], far.want[good]) * minf(GATE_PULL * minutes, 0.4), GATE_RATE * minutes)
			moved = minf(moved, have * 0.5)
			if moved <= 0.01:
				continue
			var share := moved / have
			for p in from.places:
				p.stock[good] -= p.stock[good] * share
			var short := 0.0
			for p in to.places:
				short += maxf(p.want[good] - p.stock[good], 0.0)
			if short > 0.0:
				# One pass, worked from the shares as they were.
				var each := moved / short
				for p in to.places:
					p.stock[good] += maxf(p.want[good] - p.stock[good], 0.0) * each
			else:
				for p in to.places:
					p.stock[good] += moved / to.places.size()


## Only the shelves are kept: everything else follows from the galaxy.
func pack() -> Dictionary:
	var out := {}
	for id: int in systems:
		var row := PackedFloat32Array()
		for p: Place in systems[id].places:
			row.append_array(PackedFloat32Array(p.stock))
		out[id] = row
	return out


func unpack(data: Dictionary) -> void:
	for id: int in data:
		var sys: Sys = systems.get(id)
		var row: PackedFloat32Array = data[id]
		if sys == null or row.size() != sys.places.size() * Industry.COUNT:
			continue
		var i := 0
		for p in sys.places:
			for good in Industry.COUNT:
				p.stock[good] = row[i]
				i += 1
