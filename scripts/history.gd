## The galaxy getting on with its own life while you play: the factions fight, buy and
## break apart, and the news of it crawls from gate to gate. You know only what has
## reached a station you were parked at, and what you have seen with your own eyes.
## No scene code here, so it can be tested alone.
class_name History
extends RefCounted

const MONTH := 120.0          ## seconds of play for a month of galaxy time
const HOP := 20.0             ## seconds the news takes through one gate
const PRELUDE := 24           ## months already gone by when a new game starts
const AWAY_MONTH := 1200.0    ## seconds with the game closed for a month to pass
const AWAY_MOST := 24         ## and no more months than this, however long it was
const KEPT := 40              ## headlines remembered
const LONG_AGO := 1.0e7       ## seconds: news this old has reached everyone

var atlas: Atlas
var sim: GalaxySim
var next := MONTH             ## the clock time of the next month
## News on its way: {t, at, month} with one of "text" (a headline, with "weight"),
## "star" and "owner" (a system changing hands) or "war" [a, b] and "on".
var pending: Array = []
var news: Array = []          ## headlines heard, newest first: {month, at, text, weight, new}
var known := PackedInt32Array()   ## who you believe holds each star
var taken := {}               ## star -> {"from": power, "month": month}, as you heard it
var wars := {}                ## "a:b" -> true, the wars you have heard of
var _hops := {}               ## gates from `_from` to each settled system
var _from := -1


func _init(its_atlas: Atlas) -> void:
	atlas = its_atlas
	sim = atlas.sim
	sim.expands = false
	sim.nest = Vector2(1.0e6, 0)   # the Tharn are for later


## A new game: the galaxy has been at it for a while already, and what happened more
## than the last year ago is common knowledge.
func begin(clock: float) -> void:
	for i in PRELUDE:
		_month(clock - (PRELUDE - i) * MONTH)
	next = clock + MONTH
	for item: Dictionary in pending:
		item.t -= LONG_AGO
	known.resize(sim.map.stars.size())
	for s in sim.map.stars:
		known[s.id] = s.owner
	hear(atlas.home(), clock)
	for item: Dictionary in news:
		item.new = item.month > sim.month - 6


## Months pass as the clock reaches them.
func advance(clock: float) -> bool:
	var passed := false
	while clock >= next:
		_month(next)
		next += MONTH
		passed = true
	return passed


## The game was closed: a little time has gone by, and its news is waiting.
func away(seconds: float, clock: float) -> void:
	var months := mini(int(seconds / AWAY_MONTH), AWAY_MOST)
	for i in months:
		_month(clock - LONG_AGO + i)


## Months forced past, with the news already everywhere. For the debug menu.
func skip(months: int, clock: float) -> void:
	for i in months:
		_month(clock - LONG_AGO + i)


func _month(t: float) -> void:
	var owners := PackedInt32Array()
	owners.resize(sim.map.stars.size())
	for s in sim.map.stars:
		owners[s.id] = s.owner
	var fighting := _wars_now()
	var seen := sim.events.size()
	sim.step()
	for e: Dictionary in sim.events.slice(seen):
		if e.at >= 0:
			pending.append({"t": t, "at": e.at, "month": e.month, "text": e.text, "weight": e.weight})
	for s in sim.map.stars:
		if s.owner != owners[s.id]:
			pending.append({"t": t, "at": s.id, "month": sim.month, "star": s.id, "owner": s.owner})
	var now := _wars_now()
	for key: String in now:
		if not fighting.has(key):
			pending.append({"t": t, "at": now[key][2], "month": sim.month, "war": now[key].slice(0, 2), "on": true})
	for key: String in fighting:
		if not now.has(key):
			pending.append({"t": t, "at": fighting[key][2], "month": sim.month, "war": fighting[key].slice(0, 2), "on": false})
	# The sim's own diary is not needed once the news is on its way.
	sim.events.clear()


## "a:b" -> [a, b, the star the news of it starts from].
func _wars_now() -> Dictionary:
	var out := {}
	for f in sim.factions:
		for other: int in f.wars:
			if f.id < other:
				out["%d:%d" % [f.id, other]] = [f.id, other, sim.factions[(f.wars[other] as GalaxySim.War).a].capital]
	return out


## Gates between two systems; a star with no gate counts as a long way.
func hops(from: int, to: int) -> int:
	if from != _from:
		_from = from
		_hops = {from: 0}
		var queue := [from]
		while not queue.is_empty():
			var id: int = queue.pop_front()
			for other: int in atlas.gates(id):
				if not _hops.has(other):
					_hops[other] = _hops[id] + 1
					queue.append(other)
	return _hops.get(to, 20)


## Parked at a station: whatever has got this far by now is heard. Returns how many
## headlines were new.
func hear(here: int, clock: float) -> int:
	var waiting: Array = []
	var count := 0
	for item: Dictionary in pending:
		if clock - float(item.t) < hops(here, item.at) * HOP:
			waiting.append(item)
			continue
		if item.has("star"):
			var star: int = item.star
			if known[star] != item.owner:
				taken[star] = {"from": known[star], "month": item.month}
				known[star] = item.owner
		elif item.has("war"):
			var key := "%d:%d" % [item.war[0], item.war[1]]
			if item.on:
				wars[key] = true
			else:
				wars.erase(key)
		else:
			news.append({"month": item.month, "at": item.at, "text": item.text, "weight": item.weight, "new": true})
			count += 1
	pending = waiting
	if count > 0:
		news.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.month > b.month)
		if news.size() > KEPT:
			news.resize(KEPT)
	return count


## What you see for yourself where you are.
func witness(system: int) -> void:
	var owner: int = sim.map.stars[system].owner
	if known[system] != owner:
		taken[system] = {"from": known[system], "month": sim.month}
		known[system] = owner


func unread() -> int:
	return news.filter(func(n: Dictionary) -> bool: return n.new).size()


func read_all() -> void:
	for item: Dictionary in news:
		item.new = false


func power_name(power: int) -> String:
	return "" if power < 0 else sim.factions[power].name


## The colour a power is drawn in: its culture's, paler for one that broke away.
func colour(power: int) -> Color:
	var c: Color = StarMap.COLOURS[sim.factions[power].culture]
	return c if power < 5 else c.lerp(Color.WHITE, 0.55)


## Names of those you have heard this power is fighting.
func foes(power: int) -> Array:
	var out := []
	for pair: Array in war_pairs():
		if pair.has(power):
			out.append(power_name(pair[1] if pair[0] == power else pair[0]))
	return out


func war_pairs() -> Array:
	return wars.keys().map(func(key: String) -> Array:
		return [int(key.get_slice(":", 0)), int(key.get_slice(":", 1))])


## The last time this system was heard to change hands, if that was within a year.
func lately(system: int) -> Dictionary:
	var t: Dictionary = taken.get(system, {})
	return t if not t.is_empty() and sim.month - int(t.month) <= 12 and int(t.from) >= 0 else {}


# --- saving ---

func pack(clock: float, unix: float) -> Dictionary:
	return {"sim": sim.to_state(), "next": next - clock, "pending": pending, "news": news,
		"known": known, "taken": taken, "wars": wars, "at": unix}


func unpack(data: Dictionary, clock: float, unix: float) -> void:
	sim.from_state(data.sim)
	next = clock + float(data.next)
	pending = data.pending.duplicate(true)
	news = data.news.duplicate(true)
	known = data.known.duplicate()
	taken = data.taken.duplicate(true)
	wars = data.wars.duplicate(true)
	away(unix - float(data.at), clock)
