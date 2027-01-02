## Every shelf and every civilian ship in the galaxy. Goods are made by works or dug up
## by miners, hauled by freighters from where there are many to where there are few, and
## used up. Nothing refills by itself, and a load that is lost never arrives. No scene
## code here. Far from the player a ship is only a record, moved when its time is up.
class_name Market
extends RefCounted

const PERIOD := 30.0          ## seconds: how often each far system is worked out
const NEAR_PERIOD := 2.0      ## and the one you are in
const AWAY_LONGEST := 600.0   ## the trade goes on this long with the game closed
const AWAY_STEP := 30.0

const HOLD := 24              ## crates a ship of yours carries, unless it was bought
## Everybody else's ships: this many of them to each one the work needs, each with that
## share of the hold, so that space is busy and no more gets carried than before.
const CROWD := 2
const LOAD := HOLD / CROWD
const LEG_MIN := 120.0        ## seconds between two places in a system
const LEG_MAX := 190.0
const HOP := 40.0             ## seconds a gate adds
const DIG := 40.0             ## seconds a miner works its field
const REACH := 3              ## gates a freighter will go from home with a load
const IDLE := 45.0            ## a freighter with nothing to carry looks again after this
const DRY := 60.0             ## and the others based there take its word for this long
const MOST_AT_A_PORT := 8     ## loads' worth of freighters based at one port
const LOSS := 0.004 / CROWD   ## share of runs that never arrive: pirates and bad luck
const WAR_LOSS := 0.02 / CROWD ## and where there is war or a den
const REPLACE_PRICE := 5.0    ## what a power pays for a new civilian ship
const RAID_LOSS := 0.25 / CROWD ## and where a war party is hunting
const COUNT_FOR := 600.0         ## seconds of trading before the powers' shares are worked out
const MAYDAY_CHANCE := 0.5       ## a raid on a trader where you are reaches you this often
const STRIKE_FIRST := 0.25       ## pirates catch a ship this far along its run, or later,
const STRIKE_LAST := 0.75        ## but no later than this
const REPLACE := 600.0        ## seconds until an owner has a new ship flying
const BUCKET := 2.0           ## ships due within this many seconds are seen to together
const NAMES := ["AMBER", "GANNET", "PLODDER", "SECOND WIFE", "OXEN", "THRIFT", "MULE", "JUNIPER",
	"TINKER", "HERON", "BARLEY", "STUBBORN", "LEDGER", "PATIENCE", "SPARROW", "TALLY", "VESTA",
	"LANTERN", "BRIAR", "ROOK", "MERCY", "HALCYON", "WREN", "SABLE", "ORCHID", "DRUDGE"]

enum Job { MINER, FREIGHTER }
## What the player's own ships can be told.
enum Order { FREE, GOTO, MINE, ROUTE, AREA, FOLLOW, ESCORT, HOLD }
const WING_MOST := 3


## A civilian ship: who owns it, what it does and what it has aboard. While it flies,
## `from`, `to` and `progress` say where it is, as seen from the system you are in.
class Ship extends Trade.Hauler:
	var id := 0
	var job := 1                  ## Job
	var home := -1                ## system
	var base := ""                ## port
	var sys := -1                 ## the system this run started in
	var source := ""              ## and the port
	var dest := -1                ## the system it is bound for
	var port := ""                ## and the port, or the field a miner works
	var started := 0.0            ## by the market's clock
	var due := 0.0                ## when it next needs seeing to
	var held := false             ## the player is with it: the clock does not move it
	var gone := false
	var mine := false:            ## the player's own
		set(value):
			mine = value
			if hull.is_empty():
				hold = HOLD if value else LOAD
			Market._owning += 1
	var captain := ""             ## who flies it for them
	var runs := 0                 ## runs that got in
	var earned := 0.0             ## credits it has brought the player
	var cost := 0.0               ## what the load now aboard was bought for
	var idle := false             ## found nothing to do when it last looked
	var bound := -1               ## the player's miner: where this dig is going
	var bound_port := ""
	var order := 0                ## Order, for the player's own
	var at := -1                  ## the system the order is about
	var at2 := -1                 ## and where a route sells
	var charge := -1              ## the ship it escorts
	var reach := REACH            ## how many gates from there it may go
	var goods := 0                ## which goods it may carry, a bit each; 0 for any
	var risk := 1                 ## 0 keeps out of war, 1 out of the enemy's, 2 goes anywhere
	var hull: Dictionary = {}     ## a ship the player bought and gave a captain: as in Shipyard
	var hold := LOAD              ## crates it carries


class Place:
	var id := ""
	var works: Array = []                 ## numbers into Industry.WORKS
	var stock: Array[float] = []
	var want := PackedFloat32Array()      ## how full each shelf is kept
	var make := PackedFloat32Array()      ## what the works can make in a minute
	var use := PackedFloat32Array()       ## what people use up in a minute
	var damage := 0.0                     ## 1 when just wrecked: the works stand idle
	var added: Array = []                 ## works its owner has put up since
	var owned := false                    ## the player's own station
	var sites: Array = []                 ## being built here, the first in hand: see site()
	var modules: Dictionary = {}          ## Vector2i cell -> Industry.Module, on your own station
	var raid_at := -1.0                   ## when raiders are due at it, by the market's clock
	var raid_told := false
	var earned := 0.0                     ## and what its works have made them


## A trader or miner ordered from a shipyard and not yet out of it.
class Build:
	var yard := -1                ## system
	var port := ""                ## and the port in it
	var home := -1
	var base := ""
	var job := 1
	var mine := false
	var captain := ""
	var culture := -1
	var asked := 0.0              ## when it was ordered, by the market's clock
	var done := -1.0              ## when it will be finished; -1 while it waits


class Sys:
	var id := -1
	var places: Array[Place] = []
	var links: Array = []
	var want := PackedFloat32Array()      ## summed over the places
	var coming: Dictionary = {}           ## port id -> crates on their way, per good
	var den := false
	var den_port := ""
	var fed := -1.0      ## share of what its shipyard asked for that it got, or -1 for none yet


var systems := {}                ## star id -> Sys
var atlas: Atlas
var history: History             ## for who holds what and who is at war
var made := PackedFloat64Array()     ## tallies, for balancing
var used := PackedFloat64Array()
var unmet := PackedFloat64Array()
var delivered := PackedFloat64Array()
var clock := 0.0
var ships := {}                  ## id -> Ship
var pirates: Pirates
var reports: Array[Ship] = []    ## ships that got in and reported you
var listening := false           ## you are flying and no other call is open
var calls: Array[Ship] = []      ## raided ships calling you, for Trade to take up
var lost := 0                    ## ships lost, ever
var yard_count := {}             ## power -> shipyards it holds
var _asked := {}                 ## power -> units its yards asked for this turn
var _got := {}                   ## and what they could make of them
var _turn := -1                  ## the sim's turn these belong to
var earned := 0.0                ## made for the player and not yet handed over
var fallen: Array[Ship] = []     ## the player's ships lost since last asked
var player_at := -1              ## the system the player is in, for those told to follow
var raided := {}                 ## system -> the power raiding its shipping
var _typical := PackedFloat32Array()   ## what one works of each good makes in a minute
var _short := {}                 ## power * COUNT + good -> gone without since it last looked
var _wanted := {}                ## and asked for
var _by_system := {}             ## system -> {id: Ship}, those that start or end there
var _queue := {}                 ## bucket -> Array of ids
var _bucket := 0
static var _owning := 0          ## goes up whenever any ship becomes someone's, or stops being
var _roster := 0                 ## goes up whenever a ship is added or struck off
var _own: Array = []             ## the player's, as of `_own_as_of`
var _own_as_of := Vector2i(-1, -1)
var _dry := {}                   ## system -> until when there is nothing to carry from it
## The local craft of the systems: shuttles, tugs, escorts and guard boats that work
## one place and never leave it for long. Who they are follows from where they work,
## so only those that have been lost need writing down: key -> [times lost, and when
## the next one is on station, by the market's clock].
var lost_locals := {}
var _waiting := {}               ## ids whose time has come, in order -> the bucket they were in
const SPREAD := 45.0             ## ticks over which ships falling due together are seen to
var _new_ships: Array = []       ## [time, home, base, job]: replacements not yet ordered
var founded := {}                ## system -> [port]: stations the powers have put up since
var notices: Array[String] = []  ## for the player, about their building and their stations
var takings := {}                ## power -> worth of what it has sold or taken dues on, of late
var stolen := 0                  ## crates raiders have made off with, for balancing
var _counted_since := 0.0
var closed := false              ## true while making up for time the game was closed
var builds: Array[Build] = []    ## in the order they were asked for
var _yards_at: Array = []        ## [system, port] of every yard, as of this turn
var _yards_turn := -2
var _yard_wait := 0.0
var _numbers := 0
var _reach := {}                 ## system -> Array of [system, gates]
var _paths := {}                 ## [from, to] -> the systems passed through
var _belts := {}                 ## system -> whether it has an asteroid belt
var _rng := RandomNumberGenerator.new()
var _order: Array = []
var _cursor := 0
var _due := 0.0
var _near := 0.0


func _init(its_atlas: Atlas = null) -> void:
	made.resize(Industry.COUNT)
	used.resize(Industry.COUNT)
	unmet.resize(Industry.COUNT)
	delivered.resize(Industry.COUNT)
	atlas = its_atlas
	_rng.seed = 7 if atlas == null else hash("%d ships" % atlas.seed_value)
	if atlas == null:
		_add(-1, [{"id": "kestrel", "den": false, "hub": false}, {"id": "picket", "den": false, "hub": false}],
			1.5, 1.5, true, [], 0)
	else:
		atlas.founded = {}
		for star in atlas.stars:
			if atlas.settled(star.id):
				_add(star.id, atlas.ports(star.id), star.food, star.ore, star.id == atlas.home(), atlas.gates(star.id),
					atlas.seed_value)
	_size_works()
	_order = systems.keys()
	_launch_fleets()
	pirates = Pirates.new(self)


func _add(id: int, ports: Array, food: float, ore: float, home: bool, links: Array, seed_value: int) -> Sys:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d works %d" % [seed_value, id])
	var out := Sys.new()
	out.id = id
	out.links = links
	var works := Industry.works(ports, food, ore, home, rng)
	out.want.resize(Industry.COUNT)
	var young := atlas != null and atlas.colonies.has(id)
	if young:
		works = Industry.colony_works(food, ore)
	for p: Dictionary in ports:
		var place := Place.new()
		place.id = p.id
		place.want.resize(Industry.COUNT)
		_fit(out, place, p, works.get(p.id, []), home, rng, young)
		out.places.append(place)
		out.den = out.den or p.den
		if p.den:
			out.den_port = p.id
	systems[id] = out
	return out


## What a port is for: its works, what it uses and how full its shelves are kept.
func _fit(sys: Sys, place: Place, p: Dictionary, works: Array, home: bool, rng: RandomNumberGenerator, young: bool) -> void:
	place.works = works.duplicate()
	place.make.resize(Industry.COUNT)
	place.use.resize(Industry.COUNT)
	place.owned = p.get("own", false)
	# A city eats like a station, though you set down on it like an outpost.
	var use := Industry.use_of("kestrel" if p.get("city", false) else Economy.kind(p.id))
	for good in Industry.COUNT:
		# A station with one job is not there to eat anything.
		place.use[good] = 0.0 if Industry.special(p.id) else use.get(good, 0.0) * (2.0 if p.hub else 1.0)
		var level := Industry.PASSING
		if place.use[good] >= 0.15:
			level = Industry.USED_HERE
		for n: int in place.works:
			if Industry.WORKS[n].needs.has(good):
				level = Industry.PUT_IN
		for n: int in place.works:
			if Industry.WORKS[n].makes == good:
				level = Industry.MADE_HERE
		var kind := level
		# No two places are quite the same, except the two a new pilot learns on.
		if not home:
			level *= rng.randf_range(0.85, 1.15) * (1.3 if p.hub else 1.0)
		if p.id == "kestrel_trade":
			level = Industry.TRADE_STOCK
		sys.want[good] += roundf(level) - place.want[good]
		place.want[good] = roundf(level)
		# A port that is already there keeps what it has on its shelves.
		if place.stock.size() > good:
			continue
		# Nobody's shelves are quite full of what has to be brought in, and a colony's
		# start bare: all of it has to be hauled out there.
		var short := 0.0
		if (place.use[good] > 0.0 or kind == Industry.PUT_IN) and kind != Industry.MADE_HERE and not young:
			short = roundf(place.want[good] * rng.randf_range(0.05, 0.35))
		place.stock.append(0.0 if young else place.want[good] - short)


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
	if atlas != null:
		for good: int in Industry.WARSHIP:
			asked[good] += Industry.NAVY_PER_MINUTE * Industry.WARSHIP[good]
		for good: int in Industry.CIVIL_SHIP:
			asked[good] += Industry.CIVIL_PER_MINUTE * Industry.CIVIL_SHIP[good]
	# What the factories eat is asked for too: last works first, as each feeds on earlier ones.
	for n in range(Industry.WORKS.size() - 1, -1, -1):
		var w: Dictionary = Industry.WORKS[n]
		for need: int in w.needs:
			asked[need] += asked[w.makes] * w.needs[need]
	_typical.resize(Industry.COUNT)
	for good in Industry.COUNT:
		_typical[good] = asked[good] * Industry.SPARE / maxf(weight[good], 1.0)
	for sys: Sys in systems.values():
		for place in sys.places:
			for n: int in place.works:
				var good: int = Industry.WORKS[n].makes
				place.make[good] = _typical[good]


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
			_work(sys, _near / 60.0)
		_near = 0.0
	_due += delta * _order.size() / PERIOD
	var turns := mini(int(_due), _order.size())
	_due -= turns
	for i in turns:
		_cursor = (_cursor + 1) % _order.size()
		var id: int = _order[_cursor]
		# The one you are in has had its own making and using.
		if id != here:
			_work(systems[id], PERIOD / 60.0)
	_fly(delta)


## The game was closed, or hours are being skipped.
func away(seconds: float) -> void:
	closed = true
	listening = false
	for i in int(clampf(seconds, 0.0, AWAY_LONGEST) / AWAY_STEP):
		step(AWAY_STEP)
	# Trade goes on for ten minutes; building goes on for all of it.
	var rest := seconds - AWAY_LONGEST
	if rest > 0.0:
		for sys: Sys in systems.values():
			for p in sys.places:
				_construct(sys, p, rest)
	closed = false


## Every system and ship at once.
func step(seconds: float) -> void:
	for id: int in _order:
		_work(systems[id], seconds / 60.0)
	_fly(seconds)


func _faction(system: int) -> Faction:
	if history == null or system < 0:
		return null
	var holder := atlas.holder(system)
	return null if holder < 0 else history.sim.factions[holder]


## One system: its works make and its people use.
func _work(sys: Sys, minutes: float) -> void:
	var owner := _faction(sys.id)
	var war := owner != null and not owner.wars.is_empty()
	for p in sys.places:
		var stock := p.stock
		# Nobody mends anything under a hive.
		if p.damage > 0.0 and not (history != null and history.tharn.ruined(sys.id)):
			_repair(p, minutes)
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
			if owner != null:
				var key := owner.id * Industry.COUNT + good
				_wanted[key] = _wanted.get(key, 0.0) + wanted
				_short[key] = _short.get(key, 0.0) + wanted - got
		if p.damage > 0.0:
			continue
		for n: int in p.works:
			var w: Dictionary = Industry.WORKS[n]
			var good: int = w.makes
			# What is dug up comes in with the miners.
			if _mined(good):
				continue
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
			if p.owned:
				var gain := amount * value(good, stock[good])
				for need: int in needs:
					gain -= amount * needs[need] * value(need, stock[need])
				var share := maxf(gain, 0.0) * Industry.WORKS_SHARE
				p.earned += share
				earned += share
	for p in sys.places:
		if not p.sites.is_empty():
			_construct(sys, p, minutes * 60.0)
		if p.owned and p.sites.is_empty() or p.owned and p.sites[0].kind != "station":
			_look_after(sys, p, minutes)
	_build(sys, minutes)


## -- building ------------------------------------------------------------------

## Something being built at a port: {"kind": "station", "works" or "module"}, what it
## still needs hauled in, and the seconds of work it then takes.
static func site(kind: String, needs: Dictionary, time: float, more := {}) -> Dictionary:
	var out := {"kind": kind, "need": needs.duplicate(), "time": time, "left": time, "waited": 0.0, "asked": {}}
	out.merge(more)
	return out


func add_site(system: int, port: String, what: Dictionary) -> void:
	var at := place(system, port)
	at.sites.append(what)
	if at.sites.size() == 1:
		_ask_for(systems[system], at)


## Has the port's shelves ask for what its site is short of, so that haulers bring it.
func _ask_for(sys: Sys, at: Place) -> void:
	var what: Dictionary = at.sites[0]
	for good: int in what.need:
		var extra: float = maxf(what.need[good], 0.0)
		what.asked[good] = extra
		at.want[good] += extra
		sys.want[good] += extra


func _construct(sys: Sys, at: Place, seconds: float) -> void:
	while seconds > 0.0 and not at.sites.is_empty():
		var what: Dictionary = at.sites[0]
		var short := false
		for good: int in what.need:
			var taken: float = clampf(at.stock[good], 0.0, what.need[good])
			if taken > 0.0:
				at.stock[good] -= taken
				used[good] += taken
				what.need[good] -= taken
			if what.need[good] > 0.5:
				short = true
			# Ask for no more than is still to come.
			var over: float = what.asked.get(good, 0.0) - maxf(what.need[good], 0.0)
			if over > 0.0:
				what.asked[good] -= over
				at.want[good] -= over
				sys.want[good] -= over
		if short:
			what.waited += seconds
			if what.waited < Industry.WAIT_FOR_GOODS:
				return
		var step := minf(seconds, what.left)
		what.left -= step
		seconds -= step
		if what.left > 0.0:
			return
		for good: int in what.asked:
			at.want[good] -= what.asked[good]
			sys.want[good] -= what.asked[good]
		at.sites.pop_front()
		_finish(sys, at, what)
		if not at.sites.is_empty():
			_ask_for(sys, at)


func _finish(sys: Sys, at: Place, what: Dictionary) -> void:
	var here: String = "" if atlas == null else atlas.star(sys.id).title().to_upper()
	match what.kind:
		"station":
			if at.owned:
				notices.append("YOUR STATION AT %s IS FINISHED" % here)
		"works":
			put_up(sys.id, at.id, what.works)
		"colony":
			history.colony_done(sys.id)
		"module":
			at.modules[what.cell] = what.type
			if what.type == Industry.Module.FACTORY:
				put_up(sys.id, at.id, what.works)
			if what.type == Industry.Module.HABITAT:
				_settle_in(at)
			notices.append("A NEW %s AT %s" % [Industry.MODULES[what.type].name, here])


## People live in a habitat, and use up what people use.
func _settle_in(at: Place) -> void:
	for good: int in Industry.OUTPOST_USE:
		at.use[good] += Industry.OUTPOST_USE[good]


## A station of yours: its habitats pay rent, and raiders come by now and then.
func _look_after(sys: Sys, at: Place, minutes: float) -> void:
	var homes := at.modules.values().count(Industry.Module.HABITAT)
	if homes > 0:
		var fed: float = minf(at.stock[Industry.FOOD] / 20.0, 1.0)
		var rent := homes * Industry.HABITAT_RENT * minutes * fed
		at.earned += rent
		earned += rent
	# Nothing is lost while the game is closed.
	if closed:
		if at.raid_at >= 0.0:
			at.raid_at += minutes * 60.0
		return
	if at.raid_at < 0.0:
		at.raid_at = clock + _rng.randf_range(Industry.RAID_EVERY[0], Industry.RAID_EVERY[1])
		at.raid_told = false
		return
	var here: String = "" if atlas == null else atlas.star(sys.id).title().to_upper()
	if not at.raid_told and clock >= at.raid_at - Industry.RAID_WARNING:
		at.raid_told = true
		at.raid_at = maxf(at.raid_at, clock + Industry.RAID_WARNING)
		notices.append("RAIDERS MAKING FOR YOUR STATION AT %s" % here)
	elif at.raid_told and clock >= at.raid_at:
		at.raid_at = -1.0
		if holds(sys.id, at):
			notices.append("THE RAID ON %s IS BEATEN OFF" % here)
		else:
			_sack(sys, at)
			notices.append("RAIDERS HIT YOUR STATION AT %s" % here)


## Whether a raid on your station fails: you or a ship of yours is there, or its
## defences see to it.
func holds(system: int, at: Place) -> bool:
	if player_at == system:
		return true
	for ship: Ship in own_ships():
		if ship.state == Trade.State.PORT and ship.sys == system:
			return true
	var guns := at.modules.values().count(Industry.Module.DEFENCE)
	return guns > 0 and _rng.randf() > pow(0.4, guns)


## Raiders got in: a module is lost, or else the works stand idle until repaired.
func _sack(sys: Sys, at: Place) -> void:
	var cells := at.modules.keys()
	if cells.is_empty():
		at.damage = 1.0
		for good in Industry.COUNT:
			at.stock[good] *= 0.5
		return
	var cell: Vector2i = cells[_rng.randi() % cells.size()]
	var type: int = at.modules[cell]
	at.modules.erase(cell)
	if type == Industry.Module.HABITAT:
		for good: int in Industry.OUTPOST_USE:
			at.use[good] -= Industry.OUTPOST_USE[good]
	elif type == Industry.Module.FACTORY and not at.added.is_empty():
		var number: int = at.added.pop_back()
		at.works.erase(number)
		at.make[Industry.WORKS[number].makes] -= _typical[Industry.WORKS[number].makes]


## A system somebody has built in that had nothing: it is joined to the lanes by way
## of the nearest settled one, so that haulers can find it.
func _open_system(system: int) -> Sys:
	# A system only ever looked at has shelves, but nobody hauls to it yet.
	var out: Sys = systems.get(system)
	if out != null and _order.has(system):
		return out
	if out == null:
		out = Sys.new()
		out.id = system
		out.want.resize(Industry.COUNT)
	var near := -1
	for id: int in systems:
		if atlas != null and atlas.settled(id) and (near < 0 or atlas.distance(system, id) < atlas.distance(system, near)):
			near = id
	if near >= 0:
		out.links = [near]
		systems[near].links = systems[near].links + [system]
	systems[system] = out
	_order.append(system)
	_reach.clear()
	return out


## Drops what was noted about a star out in the Milky Way that the player left as it
## was, so that a long voyage leaves nothing behind it. True if it did.
func forget(system: int) -> bool:
	if atlas == null or system < atlas.stars.size() or _order.has(system) or atlas.extra.has(system) \
			or founded.has(system) or not (_by_system.get(system, {}) as Dictionary).is_empty():
		return false
	systems.erase(system)
	_reach.clear()
	return true


## A station with no works and nothing on its shelves, to be built at.
func found(system: int, port: String, owned: bool) -> Place:
	var at := place(system, port)
	if at == null:
		var sys := _open_system(system)
		at = Place.new()
		at.id = port
		at.want.resize(Industry.COUNT)
		at.make.resize(Industry.COUNT)
		at.use.resize(Industry.COUNT)
		for good in Industry.COUNT:
			at.stock.append(0.0)
		sys.places.append(at)
	at.owned = owned
	return at


## -- settlers --------------------------------------------------------------------

## Every colony under way has its site, asking for what a station takes.
func _send_settlers() -> void:
	if history == null or atlas == null:
		return
	for colony: Dictionary in history.sim.colonies:
		_open_system(colony.star)
		var at := found(colony.star, "kestrel", false)
		if not at.sites.any(func(w: Dictionary) -> bool: return w.kind == "colony"):
			add_site(colony.star, "kestrel", site("colony", Industry.COLONY_NEEDS, Industry.FACTION_SITE_TIME))


## The system is open: its station and its rock go into business, with gates, the
## works the ground allows, and ships ordered for them.
func colonise(system: int) -> void:
	var sys := _open_system(system)
	var works := Industry.colony_works(atlas.star(system).food, atlas.star(system).ore)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d works %d" % [atlas.seed_value, system])
	var had := sys.places.duplicate()
	var places: Array[Place] = []
	for p: Dictionary in atlas.ports(system):
		if p.id != "kestrel" and p.id != "picket":
			continue
		var at := place(system, p.id)
		if at == null:
			at = Place.new()
			at.id = p.id
			at.want.resize(Industry.COUNT)
		had.erase(at)
		for what: Dictionary in at.sites.filter(func(w: Dictionary) -> bool: return w.kind == "colony"):
			for good: int in what.asked:
				at.want[good] -= what.asked[good]
				sys.want[good] -= what.asked[good]
			at.sites.erase(what)
		_fit(sys, at, p, works.get(p.id, []), false, rng, true)
		for n: int in at.works:
			at.make[Industry.WORKS[n].makes] += _typical[Industry.WORKS[n].makes]
		places.append(at)
	places.append_array(had)
	sys.places = places
	# The lanes now run by the gates.
	for id: int in [system] + atlas.gates(system):
		var there: Sys = systems.get(id)
		if there == null:
			continue
		var links: Array = atlas.gates(id).duplicate()
		for other: int in there.links:
			if not links.has(other):
				links.append(other)
		there.links = links
	_reach.clear()
	_paths.clear()
	for at in places:
		for n: int in at.works:
			var good: int = Industry.WORKS[n].makes
			if _mined(good):
				for i in ceili(_typical[good] * 6.0 / HOLD) * CROWD:
					order_ship(system, at.id, Job.MINER)
			for i in CROWD:
				order_ship(system, at.id, Job.FREIGHTER)
	if history != null:
		_weigh(system)


## -- the shipyards --------------------------------------------------------------


## The port where a system builds warships, or null: any with a hull yard, and in a
## capital the first station there is.
func yard(system: int) -> Place:
	var sys: Sys = systems.get(system)
	var owner := _faction(system)
	if sys == null or owner == null:
		return null
	var hull: int = Industry.WORKS.find_custom(func(w: Dictionary) -> bool: return w.makes == Industry.HULL)
	for p in sys.places:
		if p.works.has(hull) and p.damage <= 0.0:
			return p
	if owner.capital == system:
		for p in sys.places:
			if not StarSystem.outpost(p.id) and p.damage <= 0.0:
				return p
	return null


## Once a turn: who has how many yards, and how well they were fed.
func _take_count() -> void:
	_turn = history.sim.month
	for f in history.sim.factions:
		if _asked.get(f.id, 0.0) > 0.0:
			f.supply = lerpf(f.supply, _got[f.id] / _asked[f.id], 0.5)
	_asked = {}
	_got = {}
	yard_count = {}
	for id: int in _order:
		if yard(id) != null:
			var holder := atlas.holder(id)
			yard_count[holder] = yard_count.get(holder, 0) + 1


## A shipyard turns goods into warship. It takes its power's share of the work, as
## far as what is on the shelves allows.
func _build(sys: Sys, minutes: float) -> void:
	if history == null or atlas == null or not history.yards or history.month_length != History.MONTH:
		return
	if history.sim.month != _turn:
		_take_count()
	var at := yard(sys.id)
	if at == null:
		return
	var owner := _faction(sys.id)
	var wanted := owner.build_rate / maxf(yard_count.get(owner.id, 1), 1.0) * minutes / (History.MONTH / History.TURNS / 60.0)
	if wanted <= 0.0:
		return
	var share := 1.0
	for good: int in Industry.WARSHIP:
		share = minf(share, at.stock[good] / (wanted * Industry.WARSHIP[good]))
	for good: int in Industry.WARSHIP:
		var taken: float = wanted * share * Industry.WARSHIP[good]
		at.stock[good] -= taken
		used[good] += taken
	history.sim.build(owner, wanted * share, sys.id)
	_asked[owner.id] = _asked.get(owner.id, 0.0) + wanted
	_got[owner.id] = _got.get(owner.id, 0.0) + wanted * share
	sys.fed = share if sys.fed < 0.0 else lerpf(sys.fed, share, minf(minutes / 5.0, 1.0))


## What a system's yard is waiting for: the good it is shortest of, or -1 when it
## has what it needs.
func yard_short(system: int) -> int:
	var sys: Sys = systems.get(system)
	var at := yard(system)
	if at == null or sys.fed < 0.0 or sys.fed > 0.7:
		return -1
	var worst := -1
	for good: int in Industry.WARSHIP:
		if worst < 0 or at.stock[good] / Industry.WARSHIP[good] < at.stock[worst] / Industry.WARSHIP[worst]:
			worst = good
	return worst


## -- the player's company ---------------------------------------------------------

## What a crate is worth where the shelf holds so many: scarce is dear.
static func value(good: int, stock: float) -> float:
	return Economy.GOODS[good][1] * clampf(Economy.USUAL / maxf(stock, 1.0), 0.45, 2.2)


## A ship of the player's own, based at this port, with a captain to fly it.
func buy_ship(system: int, port: String, job: int, culture: int) -> Ship:
	var ship := _christen(system, port, job, 5.0)
	ship.faction = culture
	ship.mine = true
	ship.captain = Industry.CAPTAINS[_rng.randi() % Industry.CAPTAINS.size()]
	return ship


## A ship the player bought, handed to a captain where it is parked.
func commission(system: int, port: String, hull: Dictionary, culture: int) -> Ship:
	var ship := buy_ship(system, port, Job.MINER if hull.hull == Shipyard.MINER else Job.FREIGHTER, culture)
	ship.hull = hull
	ship.hold = Shipyard.hold_of(hull)
	ship.name = "%s %d" % [Shipyard.name_of(hull), hull.id]
	ship.order = Order.HOLD
	return ship


## Takes a ship off the lanes, as when its captain is paid off.
func withdraw(ship: Ship) -> void:
	_unindex(ship)
	ships.erase(ship.id)
	_roster += 1
	for other: Ship in own_ships():
		if other.order == Order.ESCORT and other.charge == ship.id:
			give(other, Order.FREE)


## Whose shapes a ship is built in: its hull's, if the player bought it.
static func look(ship: Ship) -> int:
	return ship.faction if ship.hull.is_empty() else int(ship.hull.faction)


## Asked for many times a second, and there are thousands of ships to look through, so the
## answer is kept until a ship comes, goes or changes hands.
func own_ships() -> Array:
	var now := Vector2i(_owning, _roster)
	if now != _own_as_of:
		_own_as_of = now
		_own = ships.values().filter(func(s: Ship) -> bool: return s.mine)
	return _own.duplicate()


## -- local craft --------------------------------------------------------------

## Local craft number `i` of a berth, or nothing while a lost one is being replaced.
func local_ship(system: int, berth: String, i: int, owner: int) -> Dictionary:
	var key := "%d|%s|%d" % [system, berth, i]
	var gone: Array = lost_locals.get(key, [0, 0.0])
	if gone[1] > clock:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d %s %d" % [0 if atlas == null else atlas.seed_value, key, gone[0]])
	var caller: int = Traffic.CALLERS[rng.randi() % Traffic.CALLERS.size()]
	var faction := owner if caller == Faction.Culture.COMBINE or rng.randf() < 0.5 else caller
	return {"key": key, "faction": faction, "kind": rng.randi() % Traffic.KINDS, "miner": rng.randf() < 0.6,
		"name": "%s %d" % [Traffic.NAMES[rng.randi() % Traffic.NAMES.size()], rng.randi_range(2, 91)]}


## It is gone. Its owner pays for another, which takes a while to arrive.
func lose_local(key: String) -> void:
	var gone: Array = lost_locals.get(key, [0, 0.0])
	lost_locals[key] = [gone[0] + 1, clock + REPLACE]
	lost += 1
	var owner := _faction(int(key.get_slice("|", 0)))
	if owner != null:
		owner.money = maxf(owner.money - REPLACE_PRICE, 0.0)


## -- ships to order ---------------------------------------------------------

## Every yard in the galaxy, found once a turn.
func _all_yards() -> Array:
	var turn := -1 if history == null else history.sim.month
	if turn != _yards_turn or _yards_at.is_empty():
		_yards_turn = turn
		_yards_at = []
		for id: int in _order:
			var at := yard(id)
			if at != null:
				_yards_at.append([id, at.id])
	return _yards_at


## The yard a ship for a port is ordered from: the nearest its owner holds, else the
## nearest anyone does. Empty when there are none, as before there is a galaxy.
func yard_for(system: int, culture: int) -> Array:
	var best: Array = []
	var near := 1 << 30
	for row: Array in _all_yards():
		var far: int = 0 if row[0] == system else path(system, row[0]).size() * 2
		# Somebody else's yard serves, at the price of a longer flight home.
		var owner := _faction(row[0])
		if culture >= 0 and atlas.owner(row[0]) != culture or owner == null:
			far += 5
		if far < near:
			near = far
			best = row
	return best


## Orders a trader or miner for a port. It is built when a slip is free and the goods
## are there, then flies out of the yard. Without any yard it simply turns up.
func order_ship(home: int, base: String, job: int, mine := false, culture := -1) -> Build:
	var faction := culture if culture >= 0 else _owner_of(home, base)
	var at: Array = [] if atlas == null else yard_for(home, faction)
	if at.is_empty():
		var made := _christen(home, base, job, 5.0)
		if mine:
			made.mine = true
			made.faction = faction
		return null
	var b := Build.new()
	b.yard = at[0]
	b.port = at[1]
	b.home = home
	b.base = base
	b.job = job
	b.mine = mine
	b.culture = faction
	b.asked = clock
	if mine:
		b.captain = Industry.CAPTAINS[_rng.randi() % Industry.CAPTAINS.size()]
	builds.append(b)
	return b


func own_builds() -> Array:
	return builds.filter(func(b: Build) -> bool: return b.mine)


## The good a waiting order's yard is shortest of, or -1.
func build_short(b: Build) -> int:
	var at := place(b.yard, b.port)
	var worst := -1
	var share := 1.0
	for good: int in Industry.CIVIL_SHIP:
		var have: float = 0.0 if at == null else at.stock[good] / Industry.CIVIL_SHIP[good]
		if have < share:
			share = have
			worst = good
	return worst


## How one of the player's orders stands, in words.
func building(b: Build) -> String:
	var where: String = atlas.star(b.yard).title().to_upper()
	if b.done >= 0.0:
		var left := ceili(maxf(b.done - clock, 0.0))
		return "BUILDING AT %s, %d:%02d" % [where, left / 60, left % 60]
	var short := build_short(b)
	if short >= 0:
		return "%s WAITS FOR %s" % [where, Economy.GOODS[short][0]]
	return "IN THE QUEUE AT %s" % where


## Slips take the next order when they can; finished ships fly out.
func _work_yards() -> void:
	var busy := {}
	for b in builds:
		if b.done >= 0.0:
			var key := [b.yard, b.port]
			busy[key] = busy.get(key, 0) + 1
	var finished: Array[Build] = []
	for b in builds:
		if b.done >= 0.0:
			if clock >= b.done:
				finished.append(b)
			continue
		var key := [b.yard, b.port]
		if busy.get(key, 0) >= Industry.SLIPS:
			continue
		var at := place(b.yard, b.port)
		if at == null or (at.damage > 0.0 and clock - b.asked < Industry.SCRAPED_TOGETHER):
			continue
		if build_short(b) >= 0 and clock - b.asked < Industry.SCRAPED_TOGETHER:
			continue
		for good: int in Industry.CIVIL_SHIP:
			var taken := minf(at.stock[good], Industry.CIVIL_SHIP[good])
			at.stock[good] -= taken
			used[good] += taken
		b.done = clock + Industry.BUILD_TIME[b.job]
		busy[key] = busy.get(key, 0) + 1
	for b in finished:
		builds.erase(b)
		_launch(b)


func _launch(b: Build) -> Ship:
	var ship := _christen(b.home, b.base, b.job, 5.0)
	ship.faction = b.culture
	ship.mine = b.mine
	ship.captain = b.captain
	_unindex(ship)
	_park(ship, b.yard, b.port)
	_index(ship)
	return ship


## A station of the player's own: somewhere to put works.
func add_outpost(system: int, port: String) -> void:
	var at := found(system, port, true)
	for good: int in Industry.OUTPOST_USE:
		at.use[good] = Industry.OUTPOST_USE[good]
		_keep(systems[system], at, good, Industry.USED_HERE)


static func rank(ship: Ship) -> String:
	return "VETERAN" if ship.runs >= Industry.VETERAN else "ABLE" if ship.runs >= Industry.ABLE else "NEW"


## A load is in: the captain sends the player their share.
func _pay(ship: Ship, good: int, crates: float, stock: float) -> void:
	var share := maxf(crates * value(good, stock) - ship.cost, 0.0) * Industry.SHIP_SHARE
	ship.cost = 0.0
	ship.runs += 1
	ship.earned += share
	earned += share


## -- what the powers do about it ------------------------------------------------

## Joins the market to the galaxy that is running: from now on the warships are
## built here, and the powers plan around what they have.
func attach(its_history: History) -> void:
	history = its_history
	history.yards = true
	history.sim.plan = plan
	history.opened = colonise
	raided = history.raided()
	for id: int in _order:
		_weigh(id)


## How much a system is worth taking or raiding for what stands in it.
func _weigh(system: int) -> void:
	var worth := 0.0
	for p: Place in systems[system].places:
		if p.damage <= 0.0:
			worth += p.works.size()
			if p.works.has(_works_for(Industry.HULL)):
				worth += 2.0
	history.sim.value[system] = worth


static func _works_for(good: int) -> int:
	return Industry.WORKS.find_custom(func(w: Dictionary) -> bool: return w.makes == good)


## Once a turn, from the sim: stations hit in the fighting go quiet, and each power
## looks at what its people are short of and builds for the worst of it.
func plan() -> void:
	raided = history.raided()
	_share_takings()
	for system: int in history.sim.damaged:
		wreck(system)
	history.sim.damaged.clear()
	_send_settlers()
	for f in history.sim.factions:
		# Each takes its turn, so they are not all building at once.
		if f.alive and (f.id + history.sim.month) % 6 == 0:
			_provide(f)


func _provide(f: Faction) -> void:
	var worst := -1
	var share := Industry.SHORT_ENOUGH
	for good in Industry.COUNT:
		var key := f.id * Industry.COUNT + good
		var asked: float = _wanted.get(key, 0.0)
		if asked > 0.0 and _short.get(key, 0.0) / asked > share:
			share = _short[key] / asked
			worst = good
		_wanted.erase(key)
		_short.erase(key)
	if worst < 0 or f.money < Industry.WORKS_PRICE:
		return
	var best: Place = null
	var at := -1
	for id: int in _order:
		if atlas.holder(id) != f.id:
			continue
		for p: Place in systems[id].places:
			if p.damage > 0.0 or p.owned or Industry.special(p.id) or not p.sites.is_empty() or p.works.size() >= Industry.WORKS_AT_A_PORT or p.works.has(_works_for(worst)):
				continue
			# Mines go in the rocks, everything else in a station.
			if _mined(worst) != StarSystem.outpost(p.id):
				continue
			if best == null or p.works.size() < best.works.size() or (id == f.capital and p.works.size() == best.works.size()):
				best = p
				at = id
	var number := _works_for(worst)
	if best == null:
		var made := _new_station(f)
		if made.is_empty():
			return
		at = made[0]
		best = made[1]
	f.money -= Industry.WORKS_PRICE
	add_site(at, best.id, site("works", Industry.MODULE_NEEDS, Industry.FACTION_SITE_TIME, {"works": number}))
	history.sim._log(2, "works", "%s start%s building a %s at %s." % [history.sim._the(f), history.sim._s(f),
		(Industry.WORKS[number].name as String).to_lower(), atlas.star(at).title()], at)


## Every port it has is full: a power puts up a new station by one of its systems.
func _new_station(f: Faction) -> Array:
	var count := 0
	for list: Array in founded.values():
		count += list.size()
	if count >= Industry.FACTIONS_FOUND:
		return []
	for id: int in _order:
		if atlas.holder(id) == f.id and not founded.has(id):
			var port := {"id": "picket%d" % (20 + count), "name": "%s DEPOT" % atlas.star(id).title().to_upper(),
				"hub": false, "den": false}
			founded[id] = [port]
			atlas.founded = founded
			var at := found(id, port.id, false)
			for good: int in Industry.OUTPOST_USE:
				at.use[good] = Industry.OUTPOST_USE[good]
			return [id, at]
	return []


## New works at a port, with the ships it needs.
func put_up(system: int, port: String, number: int) -> void:
	var at := place(system, port)
	var sys: Sys = systems[system]
	var w: Dictionary = Industry.WORKS[number]
	var good: int = w.makes
	at.works.append(number)
	at.added.append(number)
	at.make[good] += _typical[good]
	_keep(sys, at, good, Industry.MADE_HERE)
	for need: int in w.needs:
		_keep(sys, at, need, Industry.PUT_IN)
	if _mined(good):
		for i in ceili(_typical[good] * 6.0 / HOLD) * CROWD:
			order_ship(system, port, Job.MINER)
	for i in CROWD:
		order_ship(system, port, Job.FREIGHTER)
	if history != null:
		_weigh(system)


func _keep(sys: Sys, at: Place, good: int, level: float) -> void:
	if level > at.want[good]:
		sys.want[good] += level - at.want[good]
		at.want[good] = level


## The fighting wrecks one of a system's stations: its works and its stores are lost.
## Not at home, where a new pilot learns.
func wreck(system: int) -> void:
	var sys: Sys = systems.get(system)
	if sys == null or (atlas != null and system == atlas.home()):
		return
	var standing := sys.places.filter(func(p: Place) -> bool: return p.damage <= 0.0 and not p.works.is_empty())
	if standing.is_empty():
		return
	var hit: Place = standing[_rng.randi() % standing.size()]
	hit.damage = 1.0
	for good in Industry.COUNT:
		hit.stock[good] *= 0.2
	if history != null:
		_weigh(system)


## Hull parts from its own shelf rebuild it. With none, the survivors manage in the end.
## Every station in a system smashed: for the Tharn.
func ruin(system: int) -> void:
	var sys: Sys = systems.get(system)
	if sys == null:
		return
	for at: Place in sys.places:
		at.damage = 1.0
		for good in Industry.COUNT:
			at.stock[good] *= 0.1


func _repair(at: Place, minutes: float) -> void:
	var taken := minf(at.stock[Industry.HULL], minutes * 2.0)
	at.stock[Industry.HULL] -= taken
	used[Industry.HULL] += taken
	at.damage = maxf(at.damage - taken / Industry.REPAIR_HULL - minutes / Industry.REPAIR_UNAIDED, 0.0)


## How much of a port is wrecked, 0 to 1.
func damage(system: int, port: String) -> float:
	var at := place(system, port)
	return 0.0 if at == null else at.damage


## -- the ships ------------------------------------------------------------------

static func _mined(good: int) -> bool:
	return good == Industry.ORE or good == Industry.GAS or good == Industry.CRYSTALS


## Every mine has its miners, and every port that makes something has freighters.
func _launch_fleets() -> void:
	for id: int in _order:
		for p: Place in systems[id].places:
			_crew(id, p)


## The miners and haulers a port's works keep busy.
func _crew(id: int, p: Place) -> void:
	var dug := 0.0
	var made_here := 0.0
	for good in Industry.COUNT:
		if _mined(good):
			dug += p.make[good]
		made_here += p.make[good]
	# A miner's round trip is some six minutes, a freighter's run some eight.
	for i in ceili(dug * 6.0 / HOLD) * CROWD:
		_christen(id, p.id, Job.MINER, _rng.randf_range(0.0, 90.0))
	if made_here > 0.0:
		for i in clampi(ceili(made_here * 10.0 / HOLD), 1, MOST_AT_A_PORT) * CROWD:
			_christen(id, p.id, Job.FREIGHTER, _rng.randf_range(0.0, 90.0))


func _christen(home: int, base: String, job: int, wait: float) -> Ship:
	var ship := Ship.new()
	_numbers += 1
	ship.id = _numbers
	ship.name = "%s %d" % [NAMES[_rng.randi() % NAMES.size()], _rng.randi_range(2, 89)]
	ship.faction = _owner_of(home, base)
	ship.job = job
	ship.home = home
	ship.base = base
	_park(ship, home, base)
	ships[ship.id] = ship
	_roster += 1
	_index(ship)
	_wake(ship, clock + wait)
	return ship


## Who a ship belongs to: whoever held the place it came from when it was bought.
func _owner_of(system: int, port: String) -> int:
	var culture := -1 if atlas == null or system < 0 else atlas.owner(system)
	if culture < 0:
		culture = Faction.Culture.COMBINE
	# The rocks at home are the Clans'.
	if StarSystem.outpost(port) and (atlas == null or system == atlas.home()):
		culture = Faction.Culture.CLANS
	return culture


func _park(ship: Ship, system: int, port: String) -> void:
	ship.sys = system
	ship.dest = system
	ship.source = port
	ship.port = port
	ship.from = port
	ship.to = port
	ship.load = 0
	ship.progress = 0.0
	ship.state = Trade.State.PORT


## The systems a run goes through, gate by gate, ending where it is bound.
func path(from: int, to: int) -> Array:
	var key := [from, to]
	if not _paths.has(key):
		_paths[key] = [to] if atlas == null else atlas.route(from, to)
		if _paths[key].is_empty():
			_paths[key] = [to]
	return _paths[key]


## Everywhere a ship will be on this run: it can be met in any of them.
func _on_the_way(ship: Ship) -> Array:
	if ship.sys == ship.dest:
		return [ship.sys]
	return [ship.sys] + path(ship.sys, ship.dest)


func _index(ship: Ship) -> void:
	for system: int in _on_the_way(ship):
		if not _by_system.has(system):
			_by_system[system] = {}
		_by_system[system][ship.id] = ship


func _unindex(ship: Ship) -> void:
	for system: int in _on_the_way(ship):
		if _by_system.has(system):
			_by_system[system].erase(ship.id)


func _wake(ship: Ship, at: float) -> void:
	ship.due = at
	var bucket := maxi(int(at / BUCKET), _bucket)
	if not _queue.has(bucket):
		_queue[bucket] = []
	_queue[bucket].append(ship.id)


## Sees to every ship whose time has come.
func _fly(seconds: float) -> void:
	clock += seconds
	pirates.tick(clock, player_at)
	var last := int(clock / BUCKET)
	while true:
		for id: int in _queue.get(_bucket, []):
			_waiting[id] = _bucket
		_queue.erase(_bucket)
		if _bucket >= last:
			break
		_bucket += 1
	_see_to_waiting(seconds)
	while not _new_ships.is_empty() and _new_ships[0][0] <= clock:
		var row: Array = _new_ships.pop_front()
		# A new ship costs its owner: a power bled dry is slow to find the money.
		var owner := _faction(row[1])
		if owner != null and owner.money < REPLACE_PRICE:
			_new_ships.append([clock + REPLACE, row[1], row[2], row[3]])
			continue
		if owner != null:
			owner.money -= REPLACE_PRICE
		order_ship(row[1], row[2], row[3])
	_yard_wait -= seconds
	if _yard_wait <= 0.0 or seconds >= 1.0:
		_yard_wait = 1.0
		_work_yards()


## Ships fall due a couple of hundred at a time, and choosing where to go next is slow
## enough to stall the game if they all do it at once. While you play they take turns over
## the next ticks; skipping time, all are seen to straight away.
func _see_to_waiting(seconds: float) -> void:
	var most := _waiting.size() if seconds >= 0.5 else ceili(_waiting.size() / SPREAD)
	for id: int in _waiting.keys().slice(0, most):
		var bucket: int = _waiting[id]
		_waiting.erase(id)
		var ship: Ship = ships.get(id)
		if ship == null or int(ship.due / BUCKET) > bucket:
			continue
		if ship.held or ship.state == Trade.State.ATTACKED:
			_wake(ship, clock + 10.0)
		else:
			_arrive(ship)


## A ship's time is up: it has got where it was going, or has waited long enough.
func _arrive(ship: Ship) -> void:
	if ship.state == Trade.State.PORT:
		_plan(ship)
		return
	var end := ship.started + ship.duration
	if ship.due < end - 0.5 and not ship.pirate:
		# Part of the way along: this is where pirates would catch it.
		if _raid(ship):
			return
		if clock < end:
			_wake(ship, maxf(end, clock + BUCKET))
			return
	var system := ship.dest
	var port := ship.port
	var there := place(system, port)
	if ship.load > 0 and there != null:
		if ship.mine and not (there.owned and not there.sites.is_empty()):
			_pay(ship, ship.good, ship.load, there.stock[ship.good])
		_take_in(ship, system, ship.load * value(ship.good, there.stock[ship.good]))
		there.stock[ship.good] += ship.load
		delivered[ship.good] += ship.load
		_expect(system, port, ship.good, -ship.load)
	if ship.pirate:
		# The load is sold, and whoever ran it melts away.
		ship.gone = true
		_unindex(ship)
		ships.erase(ship.id)
		_roster += 1
		return
	if ship.grudge:
		ship.grudge = false
		reports.append(ship)
	if ship.mine and ship.job == Job.MINER and there == null and ship.bound >= 0:
		# At the field: dig, then take it to whoever was after it.
		var buyer := place(ship.bound, ship.bound_port)
		var room := 0.0 if buyer == null else buyer.want[ship.good] * 1.2 - buyer.stock[ship.good] - _expected(ship.bound, ship.bound_port, ship.good)
		var got := int(clampf(room, 0.0, ship.hold))
		_set_off(ship, system, port, ship.bound, ship.bound_port, DIG)
		ship.load = got
		_expect(ship.bound, ship.bound_port, ship.good, got)
		made[ship.good] += got
		return
	if ship.job == Job.MINER and there == null:
		# At the field: dig, then take it home.
		_set_off(ship, system, port, ship.home, ship.base, DIG)
		var mine := place(ship.home, ship.base)
		var dug := 0.0
		if mine != null:
			var room := mine.want[ship.good] * 1.2 - mine.stock[ship.good] - _expected(ship.home, ship.base, ship.good)
			dug = clampf(room, 0.0, ship.hold)
		ship.load = int(dug)
		_expect(ship.home, ship.base, ship.good, ship.load)
		made[ship.good] += ship.load
		return
	_unindex(ship)
	_park(ship, system, port)
	_index(ship)
	# Where you can watch, they stay long enough to be seen.
	_wake(ship, clock + (_rng.randf_range(40.0, 110.0) if system == player_at else _rng.randf_range(10.0, 30.0)))


## The one roll of a run against pirates. True when it goes no further for now:
## lost, or stopped and calling you.
func _raid(ship: Ship) -> bool:
	# A captain who has seen it all is harder to catch.
	var skill := 1.0 if not ship.mine else 0.5 if ship.runs >= Industry.VETERAN else 0.7 if ship.runs >= Industry.ABLE else 1.0
	var guard: Array = _escorts(ship) if ship.mine else []
	if _rng.randf() >= _risk(ship) * skill * pow(0.35, guard.size()):
		return false
	# Half the time it is the escort that pays for it.
	if not guard.is_empty() and _rng.randf() < 0.5:
		lose(guard[0])
		return false
	if listening and calls.is_empty() and not ship.mine and (raided.has(player_at) or pirates.strongest(player_at) != null) \
			and visible(player_at).has(ship) and _rng.randf() < MAYDAY_CHANCE:
		stop(ship)
		calls.append(ship)
	else:
		take_cargo(ship)
		lose(ship)
	return true


## A convoy in this system did not get through. True if there was one to lose.
func raid_here(system: int) -> bool:
	var loaded := visible(system).filter(func(s: Ship) -> bool:
		return not s.mine and not s.held and s.state == Trade.State.ROUTE and s.load > 0)
	if loaded.is_empty():
		return false
	var ship: Ship = loaded[_rng.randi() % loaded.size()]
	take_cargo(ship)
	lose(ship)
	return true


## A station has been hit hard in an attack: its works stand idle until it is mended.
func battered(system: int, port: String) -> void:
	var at := place(system, port)
	if at != null:
		at.damage = maxf(at.damage, 0.6)


## Raiders do not burn a cargo they can sell. A power raiding the system sends it home
## to its capital; pirates run it to the nearest den, or to whoever will not ask.
func take_cargo(ship: Ship) -> Ship:
	if ship.load <= 0 or ship.pirate:
		return null
	var system := ship.dest if raided.has(ship.dest) else ship.sys
	var power: int = raided.get(system, -1)
	var fence: Array = []
	if power >= 0 and history != null:
		var home: int = history.sim.factions[power].capital
		if systems.has(home) and not systems[home].places.is_empty():
			fence = [home, systems[home].places[0].id]
	else:
		var near: Array = _within(ship.sys)
		for row: Array in near:
			var sys: Sys = systems.get(row[0])
			if sys != null and sys.den_port != "":
				fence = [row[0], sys.den_port]
				break
		if fence.is_empty():
			for row: Array in near:
				var sys: Sys = systems.get(row[0])
				if row[0] != ship.dest and sys != null and not sys.places.is_empty():
					fence = [row[0], sys.places[-1].id]
					break
	if fence.is_empty():
		return null
	var prize := Ship.new()
	_numbers += 1
	prize.id = _numbers
	prize.pirate = true
	prize.name = "STOLEN %s" % ship.name
	prize.faction = power if power >= 0 else Faction.Culture.CLANS
	prize.job = Job.FREIGHTER
	prize.home = fence[0]
	prize.base = fence[1]
	prize.good = ship.good
	ships[prize.id] = prize
	_roster += 1
	_set_off(prize, ship.sys, ship.source, fence[0], fence[1])
	prize.load = ship.load
	_expect(prize.dest, prize.port, prize.good, prize.load)
	stolen += prize.load
	return prize


## A load sold is a living for somebody: half to whoever carried it, half in dues to
## whoever holds the port. A cargo taken by a power is all theirs.
func _take_in(ship: Ship, system: int, worth: float) -> void:
	if history == null:
		return
	if ship.pirate:
		var taker := _power_of(ship.faction)
		if taker != null and raided.values().has(ship.faction):
			takings[ship.faction] = takings.get(ship.faction, 0.0) + worth
		return
	var carrier := _power_of(ship.faction)
	if carrier != null and not ship.mine:
		takings[carrier.id] = takings.get(carrier.id, 0.0) + worth * 0.5
	var holder := _faction(system)
	if holder != null:
		takings[holder.id] = takings.get(holder.id, 0.0) + worth * 0.5


## Tells each power its share of all that was traded since last told: they live on it.
func _share_takings() -> void:
	if clock - _counted_since < COUNT_FOR:
		return
	var all := 0.0
	for worth: float in takings.values():
		all += worth
	if all > 0.0:
		for f in history.sim.factions:
			f.trade = takings.get(f.id, 0.0) / all
	takings.clear()
	_counted_since = clock


## When a ship just set off next needs seeing to: where pirates would catch it.
func _wake_on_run(ship: Ship) -> void:
	_wake(ship, clock + ship.duration * _rng.randf_range(STRIKE_FIRST, STRIKE_LAST))


func _risk(ship: Ship) -> float:
	if raided.has(ship.dest) or raided.has(ship.sys):
		return RAID_LOSS
	var owner := _faction(ship.dest)
	var sys: Sys = systems.get(ship.dest)
	return WAR_LOSS if (sys != null and sys.den) or (owner != null and not owner.wars.is_empty()) else LOSS


## Starts a run. `from` and `to` are places in the two systems.
func _set_off(ship: Ship, sys: int, from: String, dest: int, to: String, extra := 0.0) -> void:
	_unindex(ship)
	ship.sys = sys
	ship.source = from
	ship.dest = dest
	ship.port = to
	ship.from = from
	ship.to = to
	ship.progress = 0.0
	ship.load = 0
	ship.started = clock
	ship.duration = _rng.randf_range(LEG_MIN, LEG_MAX) + extra
	if sys != dest:
		ship.duration += _rng.randf_range(LEG_MIN, LEG_MAX) + HOP * _gates_between(sys, dest)
	ship.state = Trade.State.ROUTE
	_index(ship)
	_wake_on_run(ship)
	if ship.mine and ship.order != Order.ESCORT:
		# Its escorts leave with it, and arrive with it.
		for other: Ship in _escorts(ship):
			if other.sys == sys and other.state == Trade.State.PORT and other.load == 0:
				_unindex(other)
				other.sys = sys
				other.source = from
				other.dest = dest
				other.port = to
				other.from = from
				other.to = to
				other.started = ship.started
				other.duration = ship.duration
				other.state = Trade.State.ROUTE
				other.idle = false
				_index(other)
				_wake_on_run(other)


func _escorts(ship: Ship) -> Array:
	return own_ships().filter(func(s: Ship) -> bool: return s.order == Order.ESCORT and s.charge == ship.id)


## What the player tells a ship of theirs to do.
func give(ship: Ship, order: int, at := -1, at2 := -1, charge := -1) -> void:
	ship.order = order
	ship.at = at
	ship.at2 = at2
	ship.charge = charge
	ship.idle = false
	if order == Order.MINE:
		# It works out of there from now on.
		var sys: Sys = systems.get(at)
		if sys != null and not sys.places.is_empty():
			ship.home = at
			ship.base = sys.places[0].id
	# With a load aboard it gets that in first; otherwise it turns round now.
	if ship.load > 0:
		return
	if ship.state != Trade.State.PORT:
		if ship.held:
			return
		var here := whereabouts(ship)
		var from := ship.source if here == ship.sys else _port0(here)
		_unindex(ship)
		ship.sys = here
		ship.source = from
		ship.dest = here
		ship.port = from
		ship.state = Trade.State.PORT
		_index(ship)
	ship.bound = -1
	_wake(ship, clock)


## Your ships flying with you in a system.
func wing(system: int) -> Array:
	return own_ships().filter(func(s: Ship) -> bool:
		return s.order == Order.FOLLOW and s.state == Trade.State.PORT and s.sys == system)


## You have gone from one system to the next, and your wing with you.
func move_wing(from: int, to: int) -> void:
	player_at = to
	for ship: Ship in wing(from):
		_unindex(ship)
		ship.sys = to
		ship.dest = to
		ship.source = _port0(to)
		ship.port = ship.source
		_index(ship)


func _port0(system: int) -> String:
	var sys: Sys = systems.get(system)
	return "kestrel" if sys == null or sys.places.is_empty() else sys.places[0].id


func _go(ship: Ship, system: int) -> void:
	_set_off(ship, ship.sys, ship.source, system, _port0(system))


## Whether a system is one this ship may go to.
func _allowed(ship: Ship, system: int) -> bool:
	# No captain, however bold, hauls to a system the Tharn hold.
	if history != null and history.tharn.ruined(system):
		return false
	if ship.risk >= 2:
		return true
	var mine := _power_of(ship.faction)
	if mine != null and system != ship.home and mine.wars.has(atlas.holder(system)):
		return false
	if ship.risk == 0:
		var owner := _faction(system)
		var sys: Sys = systems.get(system)
		return not raided.has(system) and not (sys != null and sys.den) and (owner == null or owner.wars.is_empty())
	return true


## The systems this ship may work from where it is: [system, gates].
func _range(ship: Ship, centre: int) -> Array:
	return _within(centre).filter(func(row: Array) -> bool: return row[1] <= ship.reach and _allowed(ship, row[0]))


func _may_carry(ship: Ship, good: int) -> bool:
	return ship.goods == 0 or ship.goods & (1 << good) != 0


func _wait(ship: Ship, seconds := IDLE, idle := true) -> void:
	ship.idle = idle
	_wake(ship, clock + seconds)


## A ship of the player's, in port, does what it was told.
func _obey(ship: Ship) -> void:
	ship.idle = false
	match ship.order:
		Order.HOLD:
			_wait(ship, IDLE, false)
		Order.GOTO:
			if ship.sys != ship.at:
				_go(ship, ship.at)
			else:
				ship.order = Order.HOLD
				_wait(ship, IDLE, false)
		Order.FOLLOW:
			if player_at >= 0 and ship.sys != player_at:
				_go(ship, player_at)
			else:
				_wait(ship, 3.0, false)
		Order.ESCORT:
			var other: Ship = ships.get(ship.charge)
			if other == null or other.gone:
				ship.order = Order.FREE
				_wake(ship, clock)
			elif ship.sys != other.sys and other.state == Trade.State.PORT:
				_go(ship, other.sys)
			else:
				_wait(ship, 3.0, false)
		Order.MINE:
			if not _prospect(ship):
				_wait(ship)
		Order.ROUTE:
			if ship.sys != ship.at:
				_go(ship, ship.at)
			elif not _load(ship, ship.at, [[ship.at2, _gates_between(ship.at, ship.at2)]]):
				_wait(ship)
		_:
			if ship.job == Job.MINER:
				if not _prospect(ship):
					_wait(ship)
				return
			var centre := ship.at if ship.order == Order.AREA else ship.sys
			if ship.order == Order.AREA and _gates_between(centre, ship.sys) > ship.reach:
				_go(ship, centre)
				return
			var where := _range(ship, centre)
			if not _load(ship, ship.sys, where):
				# Nothing worth carrying here: go empty to where there is.
				for row: Array in where:
					if row[0] != ship.sys and _worthwhile(ship, row[0], where):
						_go(ship, row[0])
						return
				_wait(ship)


## The player's miner digs where it is based and takes it to whoever within reach is
## after it most. Says whether there was anybody.
func _prospect(ship: Ship) -> bool:
	if ship.sys != ship.home:
		_set_off(ship, ship.sys, ship.source, ship.home, ship.base)
		return true
	var best := 0.0
	var pick: Array = []
	for row: Array in _range(ship, ship.home):
		var far: Sys = systems.get(row[0])
		if far == null:
			continue
		for p: Place in far.places:
			for good: int in [Industry.ORE, Industry.GAS, Industry.CRYSTALS]:
				if not _may_carry(ship, good):
					continue
				var short: float = p.want[good] * 1.2 - p.stock[good] - _expected(row[0], p.id, good)
				if short < 6.0:
					continue
				var worth: float = minf(short, ship.hold) * value(good, p.stock[good]) / (1.0 + 0.35 * row[1])
				if worth > best:
					best = worth
					pick = [good, row[0], p.id]
	if pick.is_empty():
		return false
	ship.good = pick[0]
	ship.bound = pick[1]
	ship.bound_port = pick[2]
	_set_off(ship, ship.home, ship.base, ship.home, _field(ship.home, ship.good))
	return true


## A ship waiting in port looks for work.
func _plan(ship: Ship) -> void:
	ship.idle = false
	if ship.mine:
		_obey(ship)
		return
	if ship.job == Job.MINER:
		if ship.sys != ship.home:
			# New from the yard: out to where it is to dig.
			_set_off(ship, ship.sys, ship.source, ship.home, ship.base)
			return
		var mine := place(ship.home, ship.base)
		if mine != null:
			# Whatever it digs that the mine is shortest of.
			var best := -1
			var gap := HOLD / 2.0
			for good in Industry.COUNT:
				if _mined(good) and mine.make[good] > 0.0:
					var short: float = mine.want[good] - mine.stock[good] - _expected(ship.home, ship.base, good)
					if short > gap:
						gap = short
						best = good
			if best >= 0:
				ship.good = best
				_set_off(ship, ship.home, ship.base, ship.home, _field(ship.home, best))
				return
		_wake(ship, clock + IDLE)
		return
	if ship.sys != ship.home:
		# A load back for home if there is one, else fly home empty.
		if not _load(ship, ship.sys, [[ship.home, _gates_between(ship.sys, ship.home)]]):
			_set_off(ship, ship.sys, ship.source, ship.home, ship.base)
		return
	# There are too many of them for each to look the whole neighbourhood over.
	if _dry.get(ship.home, 0.0) <= clock:
		if _load(ship, ship.home, _within(ship.home)):
			return
		_dry[ship.home] = clock + DRY
	_wake(ship, clock + IDLE * _rng.randf_range(0.7, 1.3))


## Whether there is a load at a system the player's trader could make money on.
func _worthwhile(ship: Ship, system: int, where: Array) -> bool:
	var sys: Sys = systems.get(system)
	if sys == null:
		return false
	for p in sys.places:
		for good in Industry.COUNT:
			if not _may_carry(ship, good) or p.stock[good] - p.want[good] * (0.5 if p.make[good] > 0.0 else 1.0) < 6.0:
				continue
			for row: Array in where:
				var far: Sys = systems.get(row[0])
				if far == null:
					continue
				for q: Place in far.places:
					if q.make[good] <= 0.0 and q.want[good] - q.stock[good] >= 6.0 and value(good, q.stock[good]) > value(good, p.stock[good]):
						return true
	return false


## The best load from a system to any of `where`: a lot of something worth much, not too far.
func _load(ship: Ship, system: int, where: Array) -> bool:
	var sys: Sys = systems.get(system)
	if sys == null:
		return false
	var spare := {}             ## good -> [place, crates]
	for p in sys.places:
		for good in Industry.COUNT:
			if ship.mine and not _may_carry(ship, good):
				continue
			var over := p.stock[good] - p.want[good] * (0.5 if p.make[good] > 0.0 else 1.0)
			if over >= 6.0 and (not spare.has(good) or over > spare[good][1]):
				spare[good] = [p, over]
	if spare.is_empty():
		return false
	var best := 0.0
	var pick: Array = []
	var mine := _power_of(ship.faction)
	for row: Array in where:
		var far: Sys = systems.get(row[0])
		if far == null or (not ship.mine and mine != null and row[0] != ship.home and mine.wars.has(atlas.holder(row[0]))):
			continue
		var slow: float = 1.0 + 0.35 * row[1]
		for p: Place in far.places:
			var coming: Variant = far.coming.get(p.id)
			for good: int in spare:
				if p.make[good] > 0.0:
					continue
				var short: float = p.want[good] - p.stock[good] - (0.0 if coming == null else coming[good])
				if short < 6.0:
					continue
				var crates := minf(minf(short, spare[good][1]), ship.hold)
				var worth: float = crates * (short / p.want[good]) * sqrt(Economy.GOODS[good][1]) / slow
				if ship.mine:
					# The player's captains go by what it will fetch.
					worth = crates * (value(good, p.stock[good]) - value(good, spare[good][0].stock[good])) / slow
				if worth > best:
					best = worth
					pick = [spare[good][0], good, row[0], p, crates]
	if pick.is_empty():
		return false
	var source: Place = pick[0]
	var there: Place = pick[3]
	ship.good = pick[1]
	_set_off(ship, system, source.id, pick[2], there.id)
	ship.load = int(pick[4])
	ship.cost = ship.load * value(ship.good, source.stock[ship.good]) if ship.mine else 0.0
	source.stock[ship.good] -= ship.load
	_expect(pick[2], there.id, ship.good, ship.load)
	return true


## Where a miner goes for something: gas from the giant, ore from the belt where
## there is one, and otherwise a moon.
func _field(system: int, good: int) -> String:
	if good == Industry.GAS:
		return "giant"
	if good == Industry.ORE and atlas != null:
		if not _belts.has(system):
			_belts[system] = atlas.belt(system) > 0.0
		if _belts[system]:
			return "belt"
	return "moon"


## The system a ship is in this moment: where it set out, on the way, or where it is bound.
func whereabouts(ship: Ship) -> int:
	if ship.state == Trade.State.PORT or ship.sys == ship.dest or atlas == null:
		return ship.sys
	var gates := _gates_between(ship.sys, ship.dest)
	var leg := maxf((ship.duration - HOP * gates) / 2.0, 1.0)
	var gone := clock - ship.started
	if gone < leg:
		return ship.sys
	var way := path(ship.sys, ship.dest)
	var hop := int((gone - leg) / HOP)
	return ship.dest if gone > ship.duration - leg or hop >= way.size() else way[hop]


## What one of the player's ships is at, in words.
func doing(ship: Ship) -> String:
	var here: String = atlas.star(whereabouts(ship)).title().to_upper()
	match ship.order:
		Order.FOLLOW:
			return "IN YOUR WING" if ship.state == Trade.State.PORT and ship.sys == player_at else "COMING TO YOU, AT %s" % here
		Order.ESCORT:
			var other: Ship = ships.get(ship.charge)
			if other != null:
				return "ESCORTING %s" % other.name
	if ship.state == Trade.State.PORT:
		if ship.order == Order.HOLD:
			return "HOLDING AT %s" % here
		if not ship.idle:
			return "LOADING AT %s" % here
		return "%s %s %s" % ["NO BUYERS" if ship.job == Job.MINER else "NOTHING TO HAUL", "AT" if ship.order == Order.ROUTE else "NEAR", here]
	var load := ("%d %s" % [ship.load, Economy.GOODS[ship.good][0]]) if ship.load > 0 else "EMPTY"
	return "%s FOR %s" % [load, atlas.star(ship.dest).title().to_upper()]


## Forgets the ships of everywhere else. For tools that only look at one neighbourhood.
func keep_only(near: Dictionary) -> void:
	_order = near.keys()
	for ship: Ship in ships.values():
		if not near.has(ship.home):
			_unindex(ship)
			ships.erase(ship.id)
			_roster += 1


## Something true about a run in or out of a port, or nothing.
func gossip(system: int, port: String, number: int) -> Ship:
	var here: Dictionary = _by_system.get(system, {})
	var list := here.values().filter(func(s: Ship) -> bool:
		return s.state == Trade.State.ROUTE and s.load > 0 and (s.dest == system and s.port == port or s.sys == system and s.source == port))
	return null if list.is_empty() else list[number % list.size()]


func _power_of(culture: int) -> Faction:
	if history == null or culture < 0 or culture >= history.sim.factions.size():
		return null
	return history.sim.factions[culture]


func _expect(system: int, port: String, good: int, crates: float) -> void:
	var sys: Sys = systems.get(system)
	if sys == null:
		return
	if not sys.coming.has(port):
		var none := PackedFloat32Array()
		none.resize(Industry.COUNT)
		sys.coming[port] = none
	sys.coming[port][good] = maxf(sys.coming[port][good] + crates, 0.0)


func _expected(system: int, port: String, good: int) -> float:
	var sys: Sys = systems.get(system)
	return sys.coming[port][good] if sys != null and sys.coming.has(port) else 0.0


## [system, gates] for every system a freighter will go to from here, itself included.
func _within(system: int) -> Array:
	if not _reach.has(system):
		var out: Array = [[system, 0]]
		var seen := {system: true}
		var i := 0
		while i < out.size():
			var row: Array = out[i]
			i += 1
			if row[1] >= REACH or not systems.has(row[0]):
				continue
			for other: int in systems[row[0]].links:
				if not seen.has(other):
					seen[other] = true
					out.append([other, row[1] + 1])
		_reach[system] = out
	return _reach[system]


func _gates_between(a: int, b: int) -> int:
	for row: Array in _within(a):
		if row[0] == b:
			return row[1]
	return path(a, b).size() if atlas != null else REACH


## The ship is gone and its load with it. The owner has another flying after a while.
func lose(ship: Ship) -> void:
	if ship.gone:
		return
	ship.gone = true
	ship.state = Trade.State.PORT
	lost += 1
	if ship.load > 0:
		_expect(ship.dest, ship.port, ship.good, -ship.load)
	_unindex(ship)
	ships.erase(ship.id)
	_roster += 1
	if ship.mine:
		fallen.append(ship)
	elif not ship.pirate:
		_new_ships.append([clock + REPLACE, ship.home, ship.base, ship.job])


## The ships under way that can be met in a system just now, with `from`, `to` and
## `progress` as they look from there: to or from a gate, when the run goes further.
func visible(system: int) -> Array:
	var out: Array = []
	var here: Dictionary = _by_system.get(system, {})
	for ship: Ship in here.values():
		if ship.state == Trade.State.PORT:
			continue
		if ship.state == Trade.State.ATTACKED or ship.held:
			out.append(ship)     ## where it was stopped
			continue
		var gone := clock - ship.started
		if ship.sys == ship.dest:
			ship.from = ship.source
			ship.to = ship.port
			ship.progress = clampf(gone / maxf(ship.duration, 1.0), 0.0, 1.0)
		else:
			# Out to the gate, a long way out of sight, then in from the gate.
			var leg := maxf((ship.duration - HOP * _gates_between(ship.sys, ship.dest)) / 2.0, 1.0)
			if ship.sys == system and gone < leg:
				ship.from = ship.source
				ship.to = "gate:%d" % _next_gate(ship.sys, ship.dest)
				ship.progress = clampf(gone / leg, 0.0, 1.0)
			elif ship.dest == system and gone > ship.duration - leg:
				ship.from = "gate:%d" % _next_gate(ship.dest, ship.sys)
				ship.to = ship.port
				ship.progress = clampf((gone - ship.duration + leg) / leg, 0.0, 1.0)
			else:
				# Passing through: in at one gate, out at the next.
				var way := path(ship.sys, ship.dest)
				var k := way.find(system)
				var through := gone - leg - HOP * k
				if k < 0 or k >= way.size() - 1 or through < 0.0 or through >= HOP:
					continue
				ship.from = "gate:%d" % (ship.sys if k == 0 else way[k - 1])
				ship.to = "gate:%d" % way[k + 1]
				ship.progress = through / HOP
		out.append(ship)
	return out


func _next_gate(from: int, to: int) -> int:
	return path(from, to)[0]


## The ships at a port just now: [{"id", "name", "faction", "job", "phase"}], the phase
## "in" on its way down, "docked", or "out" having just left.
func at_port(system: int, port: String) -> Array:
	var out: Array = []
	var here: Dictionary = _by_system.get(system, {})
	for ship: Ship in here.values():
		var phase := ""
		var gone := clock - ship.started
		if ship.state == Trade.State.PORT:
			# Your wing is out with you, not at the station.
			if ship.sys == system and ship.source == port and not (ship.mine and ship.order == Order.FOLLOW):
				phase = "docked"
		elif ship.state == Trade.State.ROUTE and not ship.held:
			if ship.sys == system and ship.source == port and gone < 15.0:
				phase = "out"
			elif ship.dest == system and ship.port == port and ship.duration - gone < 30.0:
				phase = "in"
		if phase != "":
			var row := {"id": ship.id, "name": ship.name, "faction": ship.faction, "job": ship.job, "phase": phase}
			# One you bought looks like itself: a courier, a miner, or else a freighter.
			if not ship.hull.is_empty():
				row.faction = look(ship)
				if ship.job != Job.MINER:
					row.kind = 0 if Shipyard.HULLS[ship.hull.hull].role == "COURIER" else 3
			out.append(row)
	return out


## Pirates have it: it stands still until that is settled.
func stop(ship: Ship) -> void:
	ship.state = Trade.State.ATTACKED


## And on it goes, from where it was.
func release(ship: Ship) -> void:
	ship.held = false
	if ship.gone:
		return
	if ship.state == Trade.State.ATTACKED:
		ship.state = Trade.State.ROUTE
	# A run inside one system takes up exactly where it stopped.
	if ship.sys == ship.dest:
		ship.started = clock - ship.duration * clampf(ship.progress, 0.0, 1.0)
	_wake(ship, maxf(ship.started + ship.duration, clock + 1.0))


## The shelves and the ships are kept: everything else follows from the galaxy.
func pack() -> Dictionary:
	var shelves := {}
	for id: int in systems:
		var row := PackedFloat32Array()
		for p: Place in systems[id].places:
			row.append_array(PackedFloat32Array(p.stock))
		shelves[id] = row
	var list := []
	for ship: Ship in ships.values():
		list.append([ship.name, ship.faction, ship.job, ship.home, ship.base, ship.sys, ship.source, ship.dest,
			ship.port, ship.good, ship.load, ship.state, clock - ship.started, ship.duration, ship.due - clock,
			ship.grudge, ship.mine, ship.captain, ship.runs, ship.earned, ship.cost, ship.bound, ship.bound_port,
			[ship.order, ship.at, ship.at2, ship.charge, ship.reach, ship.goods, ship.risk, ship.id, ship.pirate, ship.hull]])
	var waiting := _new_ships.map(func(r: Array) -> Array: return [r[0] - clock, r[1], r[2], r[3]])
	var built := []
	var wrecked := []
	for id: int in systems:
		for p: Place in systems[id].places:
			if not p.added.is_empty():
				built.append([id, p.id, p.added.duplicate()])
			if p.damage > 0.0:
				wrecked.append([id, p.id, p.damage])
	var sites := []
	for id: int in systems:
		for p: Place in systems[id].places:
			if not p.sites.is_empty() or not p.modules.is_empty() or p.raid_at >= 0.0:
				sites.append([id, p.id, p.sites.duplicate(true), p.modules.duplicate(),
					-1.0 if p.raid_at < 0.0 else p.raid_at - clock, p.raid_told])
	var slips := builds.map(func(b: Build) -> Array:
		return [b.yard, b.port, b.home, b.base, b.job, b.mine, b.captain, b.culture, clock - b.asked,
			-1.0 if b.done < 0.0 else b.done - clock])
	var locals := {}
	for key: String in lost_locals:
		locals[key] = [lost_locals[key][0], lost_locals[key][1] - clock]
	return {"locals": locals, "shelves": shelves, "ships": list, "waiting": waiting, "built": built, "wrecked": wrecked, "builds": slips,
		"crowd": CROWD, "sites": sites, "founded": founded.duplicate(true), "pirates": pirates.pack(clock)}


func unpack(data: Dictionary) -> void:
	# 0.38 kept the shelves alone.
	var shelves: Dictionary = data.get("shelves", data)
	# Stations the powers have put up, before anything is put back on them.
	founded = data.get("founded", {}).duplicate(true)
	if atlas != null:
		atlas.founded = founded
	for id: int in founded:
		if systems.has(id):
			for port: Dictionary in founded[id]:
				var at := found(id, port.id, false)
				for good: int in Industry.OUTPOST_USE:
					at.use[good] = Industry.OUTPOST_USE[good]
	# And yours, where nobody else lives: no lanes led there until you built.
	if atlas != null:
		for id: int in atlas.extra:
			for port: Dictionary in atlas.extra[id]:
				if place(id, port.id) == null:
					add_outpost(id, port.id)
	_send_settlers()
	for id: Variant in shelves:
		var sys: Sys = systems.get(id)
		if sys == null:
			continue
		var row: PackedFloat32Array = shelves[id]
		var kept := sys.places
		# A save from before the stations with one job has no shelves for them.
		if row.size() != kept.size() * Industry.COUNT:
			kept = sys.places.filter(func(p: Place) -> bool: return not Industry.special(p.id))
		if row.size() != kept.size() * Industry.COUNT:
			continue
		var i := 0
		for p: Place in kept:
			for good in Industry.COUNT:
				p.stock[good] = row[i]
				i += 1
	for row: Array in data.get("built", []):
		for number: int in row[2]:
			if place(row[0], row[1]) != null:
				put_up(row[0], row[1], number)
	for row: Array in data.get("wrecked", []):
		if place(row[0], row[1]) != null:
			place(row[0], row[1]).damage = row[2]
	if not data.has("ships"):
		return
	ships.clear()
	_roster += 1
	_by_system.clear()
	_queue.clear()
	_waiting.clear()
	_dry.clear()
	lost_locals = data.get("locals", {}).duplicate(true)
	_new_ships.clear()
	builds.clear()
	clock = 0.0
	_bucket = 0
	pirates.unpack(data.get("pirates", []), clock)
	for sys: Sys in systems.values():
		sys.coming.clear()
	for row: Array in data.ships:
		if not systems.has(row[3]):
			continue
		var ship := Ship.new()
		_numbers += 1
		ship.id = _numbers
		if row.size() > 23:
			# Kept, so that orders about another ship still mean that one.
			ship.id = row[23][7]
			_numbers = maxi(_numbers, ship.id)
		ship.name = row[0]
		ship.faction = row[1]
		ship.job = row[2]
		ship.home = row[3]
		ship.base = row[4]
		ship.sys = row[5]
		ship.source = row[6]
		ship.dest = row[7]
		ship.port = row[8]
		ship.from = row[6]
		ship.to = row[8]
		ship.good = row[9]
		ship.load = row[10]
		# An attack is not picked up again where it was left.
		ship.state = Trade.State.ROUTE if row[11] == Trade.State.ATTACKED else row[11]
		ship.started = -row[12]
		ship.duration = row[13]
		ship.grudge = row[15]
		if row.size() > 20:
			ship.mine = row[16]
			ship.captain = row[17]
			ship.runs = row[18]
			ship.earned = row[19]
			ship.cost = row[20]
		if row.size() > 22:
			ship.bound = row[21]
			ship.bound_port = row[22]
		if row.size() > 23:
			var told: Array = row[23]
			ship.order = told[0]
			ship.at = told[1]
			ship.at2 = told[2]
			ship.charge = told[3]
			if told.size() > 9 and not told[9].is_empty():
				ship.hull = told[9]
				ship.hold = Shipyard.hold_of(ship.hull)
				# Before there were mining ships, cargo ships could be told to dig.
				if ship.hull.hull != Shipyard.MINER and ship.job == Job.MINER:
					ship.job = Job.FREIGHTER
					ship.order = Order.HOLD
					ship.goods = 0
			ship.reach = told[4]
			ship.goods = told[5]
			ship.risk = told[6]
			ship.pirate = told.size() > 8 and told[8]
		ships[ship.id] = ship
		_roster += 1
		_index(ship)
		_wake(ship, maxf(row[14], 1.0))
		if ship.load > 0:
			_expect(ship.dest, ship.port, ship.good, ship.load)
	# A save from before there were cities and camps has no ships working from them.
	var crewed := {}
	for ship: Ship in ships.values():
		crewed["%d %s" % [ship.home, ship.base]] = true
	var old: bool = not data.ships.any(func(r: Array) -> bool: return str(r[4]).begins_with("picket_"))
	if old:
		for id: int in _order:
			if not systems.has(id):
				continue
			for p: Place in systems[id].places:
				if p.id.begins_with("picket_") and not crewed.has("%d %s" % [id, p.id]):
					_crew(id, p)
	for row: Array in data.waiting:
		_new_ships.append([row[0], row[1], row[2], row[3]])
	# A save from before space was this busy: everybody else's ships get company.
	var more := CROWD / int(data.get("crowd", 1)) - 1
	if more > 0:
		for ship: Ship in ships.values():
			if not ship.mine and not ship.pirate:
				for i in more:
					_christen(ship.home, ship.base, ship.job, _rng.randf_range(0.0, 400.0))
	for row: Array in data.get("sites", []):
		var at := place(row[0], row[1])
		if at == null:
			continue
		at.modules = row[3].duplicate()
		for i in at.modules.values().count(Industry.Module.HABITAT):
			_settle_in(at)
		at.raid_at = row[4]
		at.raid_told = row[5]
		at.sites = row[2].duplicate(true)
		if not at.sites.is_empty():
			at.sites[0].asked = {}
			_ask_for(systems[row[0]], at)
	for row: Array in data.get("builds", []):
		if not systems.has(row[0]) or not systems.has(row[2]):
			continue
		var b := Build.new()
		b.yard = row[0]
		b.port = row[1]
		b.home = row[2]
		b.base = row[3]
		b.job = row[4]
		b.mine = row[5]
		b.captain = row[6]
		b.culture = row[7]
		b.asked = -row[8]
		b.done = -1.0 if row[9] < 0.0 else maxf(row[9], 0.0)
		builds.append(b)
