## The galaxy getting on with its own life while you play: the factions fight, buy and
## break apart, and the news of it crawls from gate to gate. You know only what has
## reached a station you were parked at, and what you have seen with your own eyes.
## No scene code here, so it can be tested alone.
class_name History
extends RefCounted

const MONTH := 36000.0        ## seconds of play for a month of galaxy time, as released
const MONTHS: Array = [MONTH, 600.0, 30.0]   ## what the debug menu can switch between
## The factions make their moves this many times a month, so something real happens
## every hour or so of play and nobody waits a month for news.
const TURNS := 20
const SMALL_PER_MONTH := 60.0 ## dispatches in a month, between the big news
const SMALL_SOONEST := 10.0   ## but never closer together than this
const HOP := 20.0             ## seconds the news takes through one gate
const AWAY_LONGEST := 8 * 3600.0   ## the galaxy runs on this long with the game closed
const KEPT := 40              ## headlines remembered
const AID := 0.6              ## how much a won skirmish adds to that side's fleet
const LONG_AGO := 1.0e7       ## seconds: news this old has reached everyone

var atlas: Atlas
var sim: GalaxySim
var next := 0.0               ## the clock time of the factions' next turn
var next_small := 0.0         ## and of the next dispatch
var month_length := MONTH     ## shorter only when testing
## Set once there is a market to feed the shipyards: from then on the warships are
## built there, out of goods.
var yards := false
## What happens, and the news of it on its way: {t, at, date} with one of "text" (a
## headline, with "weight"), "star" and "owner" (a system changing hands) or "war"
## [a, b] and "on". A turn is worked out as it starts; t is when in it each thing
## happens, date is in galaxy months, and "done" marks what already has happened.
var pending: Array = []
var news: Array = []          ## headlines heard, newest first: {date, at, text, weight, new}
var held := PackedInt32Array()    ## who really holds each star just now
var known := PackedInt32Array()   ## who you believe holds each star
var taken := {}               ## star -> {"from": power, "date": date}, as you heard it
var wars := {}                ## "a:b" -> true, the wars you have heard of
var campaign: Campaign        ## the fleets on the move
var tharn: Tharn              ## and what is asleep out beyond them
var player_at := -1           ## a system does not open up round the pilot: it waits until they leave
var opened := Callable()      ## the market's turn to open a newly settled system for business
var _clock := 0.0             ## the time as last told
var _hops := {}               ## gates from `_from` to each settled system
var _from := -1
var _rng := RandomNumberGenerator.new()


func _init(its_atlas: Atlas) -> void:
	atlas = its_atlas
	sim = atlas.sim
	sim.expands = false
	sim.settles = true
	sim.months_per_turn = 1.0 / TURNS
	sim.nest = Vector2(1.0e6, 0)   # the Tharn are for later
	_rng.randomize()
	_take_stock()
	atlas.held = held
	campaign = Campaign.new(self)
	tharn = Tharn.new(self)


## Who holds what at this moment, with nothing still to come.
func _take_stock() -> void:
	held.resize(sim.map.stars.size())
	for s in sim.map.stars:
		held[s.id] = s.owner


## A new game: nothing has happened yet. No wars, no system has changed hands and there
## is no news; all of it comes after you arrive.
func begin(clock: float) -> void:
	# Nobody has been out past the settled systems yet, either.
	sim.settles = false
	known = held.duplicate()
	_turn(clock)
	sim.settles = true
	next = clock + turn_length()
	next_small = clock + maxf(month_length / SMALL_PER_MONTH, SMALL_SOONEST)
	tharn.begin(clock)


func turn_length() -> float:
	return month_length / TURNS


## The date, in galaxy months since the sim began.
func now(clock: float) -> float:
	return (sim.month - 1 + clampf(1.0 - (next - clock) / turn_length(), 0.0, 1.0)) / TURNS


## Time passes: turns are worked out as they begin, things happen in their turn,
## and small news crops up between them. True if anything changed hands or a war did.
func advance(clock: float) -> bool:
	_clock = clock
	while clock >= next:
		_turn(next)
		next += turn_length()
	var every := maxf(month_length / SMALL_PER_MONTH, SMALL_SOONEST)
	# After a long gap only the latest are worth telling.
	next_small = maxf(next_small, clock - every * KEPT)
	while clock >= next_small:
		_dispatch(next_small)
		next_small += every * _rng.randf_range(0.5, 1.5)
	var fought := campaign.step(clock)
	return _happen(clock) or fought


func _happen(clock: float) -> bool:
	var changed := false
	for item: Dictionary in pending:
		if item.get("done", false) or float(item.t) > clock:
			continue
		if item.has("star"):
			if item.owner >= 0 and not atlas.settled(item.star):
				if item.star == player_at:
					continue
				_open(item.star)
			held[item.star] = item.owner
			changed = true
		elif item.has("war"):
			changed = true
		item["done"] = true
	atlas.held = held
	return changed


## Settlers have finished their station: gates, ports and trade come to the system.
func _open(star: int) -> void:
	atlas.held = held
	_christen(star)
	atlas.settle(star)
	_from = -1
	if opened.is_valid():
		opened.call(star)


## Puts the settlers' name for a system on the map.
func _christen(star: int) -> void:
	var s := sim.map.stars[star]
	var culture: int = Faction.Culture.COMBINE if s.owner < 0 else sim.factions[s.owner].culture
	s.given = sim.name_colony(star, culture)


## The goods got there and the station is built (see Market).
func colony_done(star: int) -> void:
	var clock := _clock
	var seen := sim.events.size()
	sim.colony_done(star)
	for e: Dictionary in sim.events.slice(seen):
		pending.append({"t": clock, "at": e.at, "date": now(clock), "text": e.text, "weight": e.weight})
		pending.append({"t": clock, "at": star, "date": now(clock), "star": star, "owner": sim.map.stars[star].owner})
	sim.events.resize(seen)


## The game was closed: the galaxy went on for a while, and its news is waiting.
func away(seconds: float, clock: float) -> void:
	var gone := clampf(seconds, 0.0, AWAY_LONGEST)
	for item: Dictionary in pending:
		item.t -= gone
	next -= gone
	next_small -= gone
	campaign.shift(-gone)
	advance(clock)


## Changes how long a month lasts, keeping how far this one has got.
func set_month_length(seconds: float, clock: float) -> void:
	var ratio := seconds / month_length
	for item: Dictionary in pending:
		if float(item.t) > clock:
			item.t = clock + (float(item.t) - clock) * ratio
	next = clock + (next - clock) * ratio
	next_small = minf(next_small, clock + maxf(seconds / SMALL_PER_MONTH, SMALL_SOONEST))
	month_length = seconds


## Galaxy months forced past, with the news already everywhere. For the debug menu.
func skip(months: int, clock: float) -> void:
	for item: Dictionary in pending:
		item.t = minf(item.t, clock - LONG_AGO)
	var turns := months * TURNS
	var manned := yards
	yards = false
	for i in turns:
		_turn(clock - LONG_AGO + i - turns * turn_length())
	yards = manned
	# Whatever was on its way has long since got there.
	campaign.shift(-LONG_AGO)
	campaign.step(clock)
	_happen(clock)
	next = clock + turn_length()
	next_small = clock


func _turn(start: float) -> void:
	var owners := PackedInt32Array()
	owners.resize(sim.map.stars.size())
	for s in sim.map.stars:
		owners[s.id] = s.owner
	var fighting := _wars_now()
	var seen := sim.events.size()
	# At the debug menu's speeds no freighter could keep up, so the sim builds.
	sim.yards_outside = yards and month_length == MONTH
	sim.step()
	var events: Array = sim.events.slice(seen).filter(func(e: Dictionary) -> bool: return e.at >= 0)
	# The headlines keep their order, spread over the turn. What goes with each one
	# happens at the same moment.
	var at_star := {}
	var at_war: Array = []
	var splits := {}
	for i in events.size():
		var e: Dictionary = events[i]
		var share := (i + _rng.randf()) / events.size()
		var t := start + share * turn_length()
		var date := (sim.month - 1 + share) / TURNS
		pending.append({"t": t, "at": e.at, "date": date, "text": e.text, "weight": e.weight})
		at_star[e.at] = [t, date]
		if e.kind == "war" or e.kind == "peace":
			at_war.append([t, date, e.kind == "war"])
		if e.kind == "split":
			splits[sim.map.stars[e.at].owner] = [t, date]
	var late := [start + turn_length() * 0.99, (sim.month - 0.01) / TURNS]
	for s in sim.map.stars:
		if s.owner != owners[s.id]:
			var when: Array = at_star.get(s.id, splits.get(s.owner, late))
			pending.append({"t": when[0], "at": s.id, "date": when[1], "star": s.id, "owner": s.owner})
	var wars_now := _wars_now()
	for on: bool in [true, false]:
		var after: Dictionary = wars_now if on else fighting
		var before: Dictionary = fighting if on else wars_now
		var headlines := at_war.filter(func(w: Array) -> bool: return w[2] == on)
		var n := 0
		for key: String in after:
			if not before.has(key):
				var when: Array = headlines[n] if n < headlines.size() else late
				n += 1
				pending.append({"t": when[0], "at": after[key][2], "date": when[1], "war": after[key].slice(0, 2), "on": on})
	# The sim's own diary is not needed once the news is on its way.
	sim.events.clear()


## A small piece of news from somewhere, true to how things stand. It moves no borders.
func _dispatch(t: float) -> void:
	var settled: Array = []
	for s in sim.map.stars:
		if held[s.id] >= 0:
			settled.append(s)
	var told := news.map(func(n: Dictionary) -> String: return n.text)
	told.append_array(pending.filter(func(p: Dictionary) -> bool: return p.has("text")).map(
		func(p: Dictionary) -> String: return p.text))
	for attempt in 8:
		var s: GalaxyMap.Star = settled[_rng.randi() % settled.size()]
		var f: Faction = sim.factions[held[s.id]]
		var text := _small(s, f)
		if text != "" and not told.has(text):
			pending.append({"t": t, "at": s.id, "date": now(t), "text": text, "weight": 0})
			return


## What might be said about this system today.
func _small(s: GalaxyMap.Star, f: Faction) -> String:
	var lines: Array = []
	var foe := -1
	var truce := -1
	for other: int in s.links:
		var o := held[other]
		if o < 0 or o == f.id:
			continue
		if f.wars.has(o):
			foe = o
		elif int(f.truce.get(o, 0)) > sim.month:
			truce = o
	if foe >= 0:
		var them: String = sim._mid(sim.factions[foe])
		lines = ["PATROLS OF %s AND %s TRADE FIRE NEAR %s." % [sim._mid(f), them, s.title()],
			"FAMILIES LEAVE %s AS THE WAR COMES CLOSE." % s.title(),
			"CONVOYS THROUGH %s NOW TRAVEL UNDER ESCORT." % s.title(),
			"RAIDERS FROM %s ARE SEEN PROBING THE DEFENCES AT %s." % [them, s.title()]]
	else:
		for fleet in sim.fleets:
			if fleet.target == s.id:
				lines.append("A WAR FLEET OF %s IS SAID TO BE HEADING FOR %s." % [sim._mid(sim.factions[fleet.faction]), s.title()])
		if truce >= 0:
			lines.append("ENVOYS OF %s AND %s MEET AT %s TO KEEP THE TRUCE." % [sim._mid(f), sim._mid(sim.factions[truce]), s.title()])
		if s.loyalty < 0.5:
			lines.append("PROTESTS AT %s AGAINST %s." % [s.title(), sim._mid(f)])
		if f.hunger > 0.15:
			lines.append("FOOD IS SHORT. %s STARTS RATIONING." % s.title())
		if s.food > 2.2:
			lines.append("A RICH HARVEST AT %s. FOOD SHIPS ARE QUEUING." % s.title())
		if s.ore > 2.2:
			lines.append("THE MINERS OF %s REPORT A NEW SEAM." % s.title())
		if s.pop > 6.0:
			lines.append("%s IS CROWDED. NEW ARRIVALS SLEEP IN THE DOCKS." % s.title())
		if not f.wars.is_empty() and s.id == f.capital:
			lines.append("THE SHIPS OF %s ARE MUSTERING AT %s." % [sim._mid(f), s.title()])
		lines.append("A PIRATE CREW IS WORKING THE LANES NEAR %s." % s.title())
	return lines[_rng.randi() % lines.size()]


## "a:b" -> [a, b, the star the news of it starts from].
func _wars_now() -> Dictionary:
	var out := {}
	for f in sim.factions:
		for other: int in f.wars:
			if f.id < other:
				out["%d:%d" % [f.id, other]] = [f.id, other, sim.factions[(f.wars[other] as GalaxySim.War).a].capital]
	return out


## The war fleets that have got to a system, one for each system: {id, star, att,
## def, left, att_ships, def_ships}, with `left` the seconds the fight may still take.
func fronts(clock: float) -> Array:
	return _attacks(clock).filter(func(f: Dictionary) -> bool: return f.landed)


## Every war fleet out to take a system, landed or on its way: as fronts(), with
## "landed" and, for one not there yet, `left` the seconds until it is.
func massing(clock: float) -> Array:
	return _attacks(clock)


func _attacks(clock: float) -> Array:
	var out: Array = []
	var seen := {}
	var fleets := sim.fleets.duplicate()
	# The one that is there before any on its way.
	fleets.sort_custom(func(a: GalaxySim.Fleet, b: GalaxySim.Fleet) -> bool:
		return a.id < b.id if a.landed == b.landed else a.landed)
	for fleet: GalaxySim.Fleet in fleets:
		var s: GalaxyMap.Star = sim.map.stars[fleet.target]
		var att: Faction = sim.factions[fleet.faction]
		if seen.has(s.id) or s.owner < 0 or not att.wars.has(s.owner):
			continue
		seen[s.id] = true
		var left := fleet.land + Campaign.SIEGE - clock if fleet.landed else fleet.land - clock
		out.append({"id": fleet.id, "star": s.id, "att": att.id, "def": s.owner, "landed": fleet.landed,
			"aided": fleet.aid_att > 0.0 or fleet.aid_def > 0.0, "left": maxf(left, 0.0),
			"att_ships": Warship.count(fleet.hulls), "def_ships": Warship.count(sim.posted(sim.factions[s.owner], s.id))})
	return out


## A fleet has set out: the word of it starts from where it left.
func warn_of(fleet: GalaxySim.Fleet) -> void:
	var t := fleet.out
	pending.append({"t": t, "at": fleet.from, "date": now(t), "weight": 2,
		"text": "A WAR FLEET OF %s HAS SET OUT FOR %s." % [sim._mid(sim.factions[fleet.faction]), sim.map.stars[fleet.target].title()]})


func _fleet(id: int) -> GalaxySim.Fleet:
	for fleet in sim.fleets:
		if fleet.id == id:
			return fleet
	return null


## What the capital keeps by it, and the most any other system is posted.
const GUARD := [4, 2, 1]             ## corvettes, frigates, capital ships
const POSTED := [6, 2, 1]


## The warships in a system that are not in a fight there: fleets on their way
## somewhere, and what the holder has posted here. {"power", "next", "force"}; next is
## the system the passing fleet is making for, or -1 for a guard or a patrol. A fleet
## that travels has "fleet", its number, "kind", "prev", "frac" and "gathering" too.
func present(system: int, atlas: Atlas) -> Array:
	var out: Array = []
	for fleet: GalaxySim.Fleet in sim.fleets + sim.columns:
		if fleet.hulls.is_empty() or fleet.out == 0.0 or fleet.kind == GalaxySim.HUNT or _clock < fleet.out - Campaign.GATHER:
			continue
		var at := campaign.where(fleet, _clock)
		# One that has arrived to attack is part of the fighting.
		if at.system != system or at.landed:
			continue
		var next: int = at.next if at.next >= 0 else (at.prev if at.prev >= 0 else fleet.target)
		out.append({"power": fleet.faction, "next": next, "force": Warship.count(fleet.hulls), "fleet": fleet.id,
			"kind": fleet.kind, "prev": at.prev, "frac": at.frac, "gathering": at.gathering, "target": fleet.target})
	for fleet: GalaxySim.Fleet in sim.raids:
		var way: Array = [fleet.from] + atlas.route(fleet.from, fleet.target)
		if way.size() < 2:
			continue
		var span := maxi(fleet.arrives - fleet.left, 1)
		var along := clampf((sim.month - fleet.left + 0.5) / span, 0.0, 0.999)
		var i := int(along * (way.size() - 1))
		if way[i] == system and not fleet.hulls.is_empty():
			out.append({"power": fleet.faction, "next": way[i + 1], "force": Warship.count(fleet.hulls)})
	for f in sim.factions:
		if f.alive and f.capital == system and not f.navy.is_empty():
			out.append({"power": f.id, "next": -1, "force": Warship.count(garrison(f.id, system))})
	var holder: int = sim.map.stars[system].owner if system < sim.map.stars.size() else -1
	if holder >= 0 and sim.factions[holder].alive and sim.factions[holder].capital != system:
		var force := Warship.count(garrison(holder, system))
		if force != [0, 0, 0]:
			out.append({"power": holder, "next": -1, "force": force, "patrol": true})
	return out


## The ships of a power's home navy that are on watch in a system, no more than can
## be seen: the capital shows more than any other.
func garrison(power: int, system: int) -> Array:
	var f: Faction = sim.factions[power]
	var most: Array = GUARD if system == f.capital else POSTED
	var out: Array = []
	var taken := [0, 0, 0]
	for ship: Warship in sim.posted(f, system):
		if taken[ship.kind] < most[ship.kind]:
			taken[ship.kind] += 1
			out.append(ship)
	return out


## One ship of a home navy, lost where it kept watch.
func lose_warship(power: int, id: int) -> void:
	if power < 0:
		return
	var f: Faction = sim.factions[power]
	for i in f.navy.size():
		if f.navy[i].id == id:
			f.ships = maxf(f.ships - Warship.STRENGTH[f.navy[i].kind], 0.0)
			f.navy.remove_at(i)
			f.lost += 1
			return


## The raiding parties out just now: star -> the power they belong to.
func raided() -> Dictionary:
	var out := {}
	for raid in sim.raids:
		out[raid.target] = raid.faction
	return out


## Every warship a power has, at home and away: [corvettes, frigates, capital ships].
func navy(power: int) -> Array:
	var all: Array = sim.factions[power].navy.duplicate()
	for fleet in sim.fleets + sim.raids:
		if fleet.faction == power:
			all.append_array(fleet.hulls)
	return Warship.count(all)


## Ships destroyed in a battle were real ships: the attacker's come out of the fleet,
## the defender's out of those posted where it was. Each is [corvettes, frigates,
## capital ships].
func casualties(id: int, defender: int, att_down: Array, def_down: Array) -> void:
	var fleet := _fleet(id)
	if fleet != null:
		var att := sim.factions[fleet.faction]
		for kind in 3:
			var sunk := sim.strike(att, fleet.hulls, att_down[kind], kind)
			fleet.ships = maxf(fleet.ships - sunk, 0.0)
			att.away = maxf(att.away - sunk, 0.0)
	losses(defender, def_down, fleet.target if fleet != null else -1)


## The fight the pilot came upon is over, and that settles it.
func settle(id: int, attacker_won: bool) -> void:
	var fleet := _fleet(id)
	if fleet == null:
		return
	var star: int = fleet.target
	var before: int = sim.map.stars[star].owner
	var seen := sim.events.size()
	sim.settle(fleet, attacker_won)
	_told(star, before, seen)


## A fight nobody was there to see: the sim's own numbers decide it.
func resolve(fleet: GalaxySim.Fleet) -> void:
	var star: int = fleet.target
	var before: int = sim.map.stars[star].owner
	var seen := sim.events.size()
	sim.fleets.erase(fleet)
	sim._battle(fleet)
	_told(star, before, seen)


func _told(star: int, before: int, seen: int) -> void:
	# It happens now, and the news sets out from here.
	for e: Dictionary in sim.events.slice(seen):
		if e.at >= 0:
			pending.append({"t": _clock, "at": e.at, "date": now(_clock), "text": e.text, "weight": e.weight})
	sim.events.resize(seen)
	if sim.map.stars[star].owner != before:
		pending.append({"t": _clock, "at": star, "date": now(_clock), "star": star, "owner": sim.map.stars[star].owner})


## Warships of a power lost away from any war fleet: out of its navy, those in the
## system where it happened before any others.
func losses(power: int, down: Array, system := -1) -> void:
	var f := sim.factions[power]
	for kind in 3:
		var wanted: int = down[kind]
		if system >= 0:
			for ship: Warship in sim.posted(f, system):
				if wanted > 0 and ship.kind == kind:
					f.navy.erase(ship)
					f.ships = maxf(f.ships - Warship.STRENGTH[kind], 0.0)
					f.lost += 1
					wanted -= 1
		f.ships = maxf(f.ships - sim.strike(f, f.navy, wanted, kind), 0.0)


## The pilot won the skirmish for one side, which counts for it when the numbers
## come to decide.
func aid(id: int, power: int) -> void:
	var fleet := _fleet(id)
	if fleet == null:
		return
	if power == fleet.faction:
		fleet.aid_att += AID
	else:
		fleet.aid_def += AID


## For the debug menu: a war over this system, and the word of it already here. The
## fleet is there at once, or with `inbound` that many seconds away.
func stage_war(at: int, clock: float, inbound := 0.0) -> bool:
	var fleet := sim.stage_war(at)
	if fleet == null:
		return false
	if inbound > 0.0:
		# From next door, so that it is soon here.
		var near := atlas.gates(at)
		if not near.is_empty():
			fleet.from = near[0]
		campaign.inbound(fleet, clock, inbound)
	else:
		campaign.land_now(fleet, clock)
	_clock = clock
	var def: int = sim.map.stars[at].owner
	pending.append({"t": clock - LONG_AGO, "at": at, "date": now(clock), "war": [mini(fleet.faction, def), maxi(fleet.faction, def)], "on": true})
	# One still on its way is reported as it sets out (see warn_of).
	if inbound <= 0.0:
		pending.append({"t": clock - LONG_AGO, "at": at, "date": now(clock), "weight": 2,
			"text": "A WAR FLEET OF %s IS SAID TO BE HEADING FOR %s." % [sim._mid(sim.factions[fleet.faction]), sim.map.stars[at].title()]})
	sim.events.clear()
	_happen(clock)
	return true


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
		# What the allies pass on to everyone does not wait at gates.
		var far := 0 if item.get("shared", false) else hops(here, item.at)
		if not item.get("done", false) or clock - float(item.t) < far * HOP:
			waiting.append(item)
			continue
		if item.has("star"):
			var star: int = item.star
			if known[star] != item.owner:
				taken[star] = {"from": known[star], "date": item.date}
				known[star] = item.owner
		elif item.has("war"):
			var key := "%d:%d" % [item.war[0], item.war[1]]
			if item.on:
				wars[key] = true
			else:
				wars.erase(key)
		else:
			news.append({"date": item.date, "at": item.at, "text": item.text, "weight": item.weight, "new": true})
			count += 1
	pending = waiting
	if count > 0:
		news.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.date > b.date)
		# When the page is full, the oldest small talk goes before any headline.
		for i in range(news.size() - 1, -1, -1):
			if news.size() <= KEPT:
				break
			if news[i].weight == 0:
				news.remove_at(i)
		if news.size() > KEPT:
			news.resize(KEPT)
	return count


## What you see for yourself where you are.
func witness(system: int) -> void:
	# Nobody holds anything out in the Milky Way.
	if system >= held.size():
		return
	var owner := held[system]
	if known[system] != owner:
		taken[system] = {"from": known[system], "date": float(sim.month) / TURNS}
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
	if power < 0:
		return StarMap.DARK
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


## The last time this system was heard to change hands, if that was a few hours ago.
func lately(system: int) -> Dictionary:
	var t: Dictionary = taken.get(system, {})
	return t if not t.is_empty() and float(sim.month) / TURNS - float(t.date) <= 12.0 / TURNS and int(t.from) >= 0 else {}


# --- saving ---

func pack(clock: float, unix: float) -> Dictionary:
	return {"colonised": atlas.colonies.keys(), "names": sim.given_names, "sim": sim.to_state(), "next": next - clock, "small": next_small - clock, "length": month_length,
		"clock": clock, "tharn": tharn.pack(), "pending": pending, "news": news, "held": held, "known": known, "taken": taken, "wars": wars, "at": unix}


func unpack(data: Dictionary, clock: float, unix: float) -> void:
	sim.from_state(data.sim)
	_clock = clock
	# Fleet clocks go by the game's.
	campaign.shift(clock - float(data.get("clock", clock)))
	# In the order they were settled, so that the gates come out the same.
	# Colonies from before they were named get theirs now.
	sim.given_names = data.get("names", {}).duplicate()
	for star: int in data.get("colonised", []):
		_christen(star)
		atlas.settle(star)
	pending = data.pending.duplicate(true)
	news = data.news.duplicate(true)
	known = data.known.duplicate()
	taken = data.taken.duplicate(true)
	wars = data.wars.duplicate(true)
	if data.has("held"):
		held = data.held.duplicate()
	else:
		_take_stock()
	# 0.29 took a turn every two minutes, called it a month, and dated things by it.
	var length: float = data.get("length", 120.0 * TURNS)
	for item: Dictionary in pending + news + taken.values():
		if not item.has("date"):
			item["date"] = float(item.month) / TURNS
	next = clock + float(data.next)
	next_small = clock + float(data.get("small", 0.0))
	var wanted := month_length
	month_length = length
	set_month_length(wanted, clock)
	atlas.held = held
	away(unix - float(data.at), clock)
	# The Tharn wait while the game is closed. A save from before them starts them asleep.
	tharn.begin(clock)
	if data.has("tharn"):
		tharn.unpack(data.tharn, clock - float(data.get("clock", clock)))
