## The galaxy running itself, as numbers: no ships on screen and no player.
## One step() is one game month. Everything follows from the seed.
##
## The player is left out on purpose: the design says the galaxy changes whether
## they act or not.
class_name GalaxySim
extends RefCounted

const C := Faction.Culture

const BUBBLE := 300            ## settled systems at the start
const ROOM := BUBBLE / 60.0   ## the rules were tuned on sixty systems: powers govern this many times more
const WIDTH := 2.24            ## and the bubble is this many times wider (the root of ROOM)
const STRETCH := 3.5           ## and hold together over this many times more
const FRONTS := 3              ## fleets a war can send in a month
const MAX_POWERS := 12         ## breakaways stop founding new states past this
const TRUCE_MONTHS := 72
const THARN_WARNING := 22.0    ## clues can be found this close to the nest
const THARN_WAKES := 5.0       ## and this close they wake
const TAX := 0.03              ## a month's income from a head of population, where trade pays the rest
const CLOSED_BUY := 0.02
const COLONY_PRICE := 120.0    ## what a power pays to send settlers out
const COLONY_CHANCE := 0.035   ## a turn, for a power that explores as much as the Combine does
const COLONIES_MOST := 5       ## under way at once, in the whole galaxy
const COLONY_TURNS := 8        ## how long one takes where no market hauls the goods
## With nowhere new to settle, the middle of the bubble needs harder walls and the
## Combine cannot be allowed to buy everything.
const CLOSED_GUARD := [1.7, 0.72, 1.0, 1.0, 1.0]

## Ships on their way somewhere. The game can turn one of these into real ships
## when the player is there to see it; until then it is this.
class Fleet:
	var faction: int
	var target: int          ## star id
	var from: int            ## star id it left from
	var left: int            ## month
	var arrives: int         ## month
	var ships: float         ## what `hulls` count for
	var hulls: Array[Warship] = []
	var id := 0
	var aid_att := 0.0       ## what the player has added to the attack, as a share
	var aid_def := 0.0       ## and to the defence
	## In the game you play fleets travel, and these keep track (see Campaign).
	var kind := 0            ## ATTACK, RELIEF or RETURN
	var out := 0.0           ## game seconds when it set out, 0 until that is decided
	var land := 0.0          ## and when it gets there
	var called := false      ## the defenders have been told, and have sent what they can
	var landed := false      ## it is at its target
	var hunts := false       ## the pilot has fired on it, and it remembers
	var helps := 0           ## RELIEF: the attack it is on its way to meet

const ATTACK := 0
const RELIEF := 1
const RETURN := 2
const HUNT := 3              ## ships a fleet has sent after the pilot
const DUG_IN := 2.2          ## what ships defending from their own stations are worth
const POST_CAPITAL := 8.0    ## how much of a navy a capital draws, against a quiet system
const POST_BORDER := 3.0     ## and a system next to somebody else's

class War:
	var a: int                 ## who started it
	var b: int
	var since: int
	var taken_by_a := 0
	var taken_by_b := 0
	var cause: String
	var prize: String          ## first system fought over

	func other(id: int) -> int:
		return b if id == a else a


var seed_value: int
var rng := RandomNumberGenerator.new()
var map := GalaxyMap.new()
var given_names := {}    ## star -> what its settlers call it
var factions: Array[Faction] = []
var fleets: Array[Fleet] = []
var fleet_no := 0
var ship_no := 0
## In the game you play, the shipyards are ports that have to be fed with goods, and
## they build the warships (see Market). Otherwise the sim builds them by itself.
var yards_outside := false
## Also only in the game: war parties out after an enemy's freighters, stations hit
## by the fighting and not yet seen to, how much each system's works are worth to
## whoever wants it, and the market's turn to plan what gets built.
var raids: Array[Fleet] = []
## Only in the game: fleets take real time to get anywhere, and a fight is not over
## until one of them has got there (see Campaign, which moves them). Ships sent to
## help and ships on their way home are columns.
var marches := false
var columns: Array[Fleet] = []
var damaged: Array[int] = []
var value := {}                ## star id -> worth of what stands there
var plan := Callable()
var month := 0
## Off in the game you play: nobody settles or leaves a system, so every station stays
## where it is and only the borders move.
var expands := true
## And in the game you play: the powers send settlers out past the last settled
## systems. A colony is theirs only once its station stands.
var settles := false
var colonies: Array[Dictionary] = []   ## under way: {star, faction, turn}
var months_per_turn := 1.0      ## how much calendar a step is, for what the news says
var closed_buy := CLOSED_BUY     ## the Combine's chance of a purchase in a month, when closed
var closed_guard: Array = CLOSED_GUARD.duplicate()   ## how hard each culture holds, when closed
## Each entry: {month, weight, kind, text, at}. Weight says how much it matters,
## at is the star it happened at.
var events: Array[Dictionary] = []

var nest := Vector2.ZERO
var tharn_awake := false
var allied: Array = []           ## powers sworn together, who open no wars on each other
var tharn_ships := 0.0

const NAVY_AT_START := 44 * Warship.SCALE   ## warships each of the five starts with
var tharn_woken := 0           ## times they have risen
var tharn_won := false
var tharn_queen_at := -1       ## month a surviving queen comes back, or -1
var _tharn_alarm := {}         ## faction id -> month the news reaches it
var _warned := {}              ## faction id -> it knows to stay away
var changed_hands := 0


## `new_seed` is the history: who settles where and what happens. `stars` is the map
## itself; left out, both come from the one seed.
func _init(new_seed: int, stars := 0) -> void:
	seed_value = new_seed
	if stars == 0:
		stars = new_seed
	rng.seed = hash("nobodys-galaxy %d" % stars)
	map.generate(rng)
	_settle_bubble(hash("nobodys-galaxy history %d" % new_seed) if stars != new_seed else 0)
	nest = Vector2.from_angle(rng.randf() * TAU) * GalaxyMap.RADIUS * 0.99


func year() -> int:
	return month / 12


## With a history of its own, the Combine still starts on its usual side, so that a new
## pilot's home is the same system every game; the other three change places.
func _settle_bubble(history := 0) -> void:
	var turn := rng.randf() * TAU
	# Which faction gets which side of Sol changes from game to game.
	var sides := [1, 2, 3, 4]
	for i in range(sides.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var keep: int = sides[i]
		sides[i] = sides[j]
		sides[j] = keep
	if history != 0:
		rng.seed = history
		var others := [0, 1, 2, 3]
		others.erase(C.COMBINE - 1)
		for i in range(others.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var keep: int = sides[others[i]]
			sides[others[i]] = sides[others[j]]
			sides[others[j]] = keep
	var reach := map.stars[BUBBLE - 1].pos.length()
	var homes: Array[Vector2] = [Vector2.ZERO]
	for i in 4:
		homes.append(Vector2.from_angle(turn + TAU * i / 4.0) * reach * 0.7)
	for c in 5:
		var f := Faction.new()
		f.id = c
		f.culture = c as Faction.Culture
		f.name = Faction.NAMES[c]
		var home: Vector2 = homes[0] if c == C.MANDATE else homes[sides[c - 1]]
		var best := -1
		for s in BUBBLE:
			if best < 0 or map.stars[s].pos.distance_to(home) < map.stars[best].pos.distance_to(home):
				best = s
		f.capital = best
		factions.append(f)
		# Enough to have a patrol in most of what it holds.
		for i in NAVY_AT_START:
			_commission(f, f.capital)
	# Factions take turns claiming the nearest free system, so each starts with
	# the same number in one piece.
	for f in factions:
		_claim(map.stars[f.capital], f.id, 6.0)
		map.stars[f.capital].food = 2.5
		map.stars[f.capital].ore = 2.0
	for round in BUBBLE / 5 - 1:
		for f in factions:
			var home_pos := map.stars[f.capital].pos
			var best: GalaxyMap.Star = null
			for s in map.stars:
				if s.id < BUBBLE and s.owner == -1 and (best == null \
						or s.pos.distance_to(home_pos) < best.pos.distance_to(home_pos)):
					best = s
			_claim(best, f.id, 3.0)
	for f in factions:
		f.peak = map.owned_by(f.id).size()


func _claim(s: GalaxyMap.Star, id: int, pop: float) -> void:
	s.owner = id
	s.pop = pop
	s.loyalty = 1.0
	s.explored = true


func _log(weight: int, kind: String, text: String, at: int) -> void:
	events.append({month = month, weight = weight, kind = kind, text = text, at = at})


## -- one month --------------------------------------------------------------

func step() -> void:
	month += 1
	var held := _holdings()
	for f in factions:
		if f.alive:
			_economy(f, held[f.id])
	held = _holdings()
	for f in factions:
		if f.alive and not held[f.id].is_empty():
			_act(f, held[f.id])
	_launch_attacks()
	if yards_outside:
		_raiding()
	if settles:
		_settle()
	_arrivals()
	_unrest()
	_tharn_turn()
	_bury()
	if yards_outside and plan.is_valid():
		plan.call()


func run(years: int) -> void:
	for i in years * 12:
		step()


func _holdings() -> Array:
	var out: Array = []
	for f in factions:
		out.append([] as Array[GalaxyMap.Star])
	for s in map.stars:
		if s.owner >= 0 and s.owner < factions.size():
			out[s.owner].append(s)
	return out


func _economy(f: Faction, own: Array) -> void:
	if own.is_empty():
		return
	var grown := 0.0
	var mined := 0.0
	var people := 0.0
	for s: GalaxyMap.Star in own:
		var work := minf(1.0, 0.3 + s.pop / 6.0)
		grown += (0.4 + s.food) * work * 3.0
		mined += s.ore * work
		people += s.pop
	var eaten := people * 0.9
	f.hunger = clampf(1.0 - grown / maxf(eaten, 1.0), 0.0, 1.0)
	# A power lives off what it trades, and only a little off its people. Where nothing
	# counts the trade (no market running), it is all reckoned from people.
	var income := people * 0.12
	if f.trade >= 0.0:
		var everyone := 0.0
		for star in map.stars:
			if star.owner >= 0:
				everyone += star.pop
		income = people * TAX + (0.12 - TAX) * everyone * f.trade
	f.money += income * (1.05 if f.culture == C.COMBINE else 1.0)

	# Room to grow shrinks as a system fills, and hunger kills.
	var growth := f.trait_of("growth") * 0.006
	for s: GalaxyMap.Star in own:
		var room := 2.0 + s.food * 3.0 + (2.0 if s.id == f.capital else 0.0)
		if f.hunger > 0.15:
			s.pop = maxf(0.5, s.pop * (1.0 - f.hunger * 0.01))
		elif s.pop < room:
			s.pop += growth * (1.0 + s.pop) * (1.0 - s.pop / room)

	# Fleets cost money to keep and ore to build. The limit comes from both, so
	# size alone does not turn into an unbeatable navy: each extra ship is dearer.
	var limit := 8.0 + 9.0 * pow(mined, 0.7) + 1.5 * pow(people, 0.6)
	var upkeep := (f.ships + f.away) * 0.10 + f.hired * 0.45
	f.money -= upkeep
	var fleet := f.ships + f.away
	f.build_rate = 0.0
	if fleet < limit and f.money > 20.0:
		f.build_rate = minf(limit - fleet, 0.25 + mined * 0.035)
		if not yards_outside:
			build(f, f.build_rate * f.supply, _yard(f, own))
	elif fleet > limit:
		_scrap(f, (fleet - limit) * 0.03)
	if f.hired > 0.0 and f.money < 0.0:
		_log(2, "desert", "%s runs out of money and its hired fleets go home." % _the(f), f.capital)
		f.hired = 0.0
	if f.money < 0.0:
		_scrap(f, f.ships * 0.015)
		f.money = 0.0
	f.money = minf(f.money, 1500.0)
	f.peak = maxi(f.peak, own.size())


## -- warships -----------------------------------------------------------------

## Work done at a yard, in strength. A ship is commissioned when enough has gone
## into it, and it costs its owner money as well.
func build(f: Faction, points: float, at: int) -> void:
	f.points += points
	f.money = maxf(f.money - points * 1.5, 0.0)
	while f.points >= Warship.STRENGTH[_next_ship(f)]:
		f.points -= Warship.STRENGTH[_next_ship(f)]
		_commission(f, at)


## What a power's yards lay down next.
static func _next_ship(f: Faction) -> int:
	var pattern: Array = Warship.PATTERNS[f.culture]
	return pattern[f.built % pattern.size()]


func _commission(f: Faction, at: int) -> void:
	var s := Warship.new()
	ship_no += 1
	s.id = ship_no
	s.kind = _next_ship(f)
	s.yard = at
	s.month = month
	f.built += 1
	f.navy.append(s)
	f.ships += Warship.STRENGTH[s.kind]


## Where a ship is built when the sim does the building.
func _yard(f: Faction, own: Array) -> int:
	return f.capital if own.is_empty() else (own[f.built % own.size()] as GalaxyMap.Star).id


## Removes ships counting for about `amount` from a list, picked by chance, and
## returns what they counted for. A part of a ship is a chance of losing it whole.
func _sink(f: Faction, list: Array[Warship], amount: float) -> float:
	var gone := 0.0
	while amount - gone > 0.001 and not list.is_empty():
		var i := rng.randi() % list.size()
		var worth: float = Warship.STRENGTH[list[i].kind]
		if worth > amount - gone and rng.randf() >= (amount - gone) / worth:
			break
		list.remove_at(i)
		gone += worth
		f.lost += 1
	return gone


## Sinks up to `number` ships of one kind from a list and returns what they counted for.
func strike(f: Faction, list: Array[Warship], number: int, kind := Warship.Kind.CORVETTE) -> float:
	var gone := 0.0
	for i in range(list.size() - 1, -1, -1):
		if number <= 0:
			break
		if list[i].kind == kind:
			list.remove_at(i)
			gone += Warship.STRENGTH[kind]
			number -= 1
			f.lost += 1
	return gone


## Ships counting for `amount`, taken out of a faction's home navy.
func _detach(f: Faction, amount: float) -> Array[Warship]:
	var out: Array[Warship] = []
	var got := 0.0
	var order := range(f.navy.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var keep: int = order[i]
		order[i] = order[j]
		order[j] = keep
	var take := {}
	for i: int in order:
		var worth: float = Warship.STRENGTH[f.navy[i].kind]
		if worth * 0.5 <= amount - got:
			take[i] = true
			got += worth
	var kept: Array[Warship] = []
	for i in f.navy.size():
		if take.has(i):
			out.append(f.navy[i])
		else:
			kept.append(f.navy[i])
	f.navy = kept
	f.ships = maxf(f.ships - got, 0.0)
	return out


## Losses at home, and ships laid up for want of money.
func _scrap(f: Faction, amount: float) -> void:
	f.ships = maxf(f.ships - _sink(f, f.navy, amount), 0.0)


## The faction's name at the start of a sentence, and in the middle of one.
func _the(f: Faction) -> String:
	if f.name.begins_with("Free ") or f.name.begins_with("New "):
		return f.name
	if f.name.begins_with("the "):
		return "The " + f.name.substr(4)
	return "The " + f.name


func _mid(f: Faction) -> String:
	var bare := f.name.begins_with("the ") or f.name.begins_with("Free ") or f.name.begins_with("New ")
	return f.name if bare else "the " + f.name


## -- what a faction decides ---------------------------------------------------

func _act(f: Faction, own: Array) -> void:
	_listen(f)
	var frontier: Array[GalaxyMap.Star] = []   ## free systems next door
	var rivals: Array[GalaxyMap.Star] = []     ## other people's systems next door
	var seen := {}
	for s: GalaxyMap.Star in own:
		for l in s.links:
			var t := map.stars[l]
			if seen.has(l) or t.owner == f.id:
				continue
			seen[l] = true
			if t.owner == -1 and not t.consumed:
				frontier.append(t)
			elif t.owner >= 0:
				rivals.append(t)

	if expands:
		if rng.randf() < f.trait_of("explore"):
			_expedition(f, own)
		_colonise(f, own, frontier)
	match f.culture:
		C.COMBINE:
			_buy(f, rivals)
			_hire(f)
		C.CLANS:
			if expands:
				_move_on(f, own, frontier)
		C.CHOIR:
			_absorb(f, rivals)
		C.ACCORD:
			_bloom(f, own, frontier)
	_maybe_war(f, own, rivals)
	_maybe_peace(f)


## News is late and rough, so a faction can be wrong about who is weak.
func _listen(f: Faction) -> void:
	for o in factions:
		if o.id != f.id and o.alive and (not f.believed.has(o.id) or rng.randf() < 0.08):
			f.believed[o.id] = o.strength() * rng.randf_range(0.7, 1.3)


func _worth(f: Faction, s: GalaxyMap.Star) -> float:
	var v: float = 0.5 + s.food * (1.0 + 4.0 * f.hunger) + s.ore + value.get(s.id, 0.0) * 0.35
	return v - map.stars[f.capital].pos.distance_to(s.pos) * 0.03 / WIDTH


func _best(f: Faction, list: Array[GalaxyMap.Star]) -> GalaxyMap.Star:
	var best: GalaxyMap.Star = null
	var score := -1e9
	for s in list:
		var v := _worth(f, s) + rng.randf()
		if v > score:
			score = v
			best = s
	return best


func _colonise(f: Faction, own: Array, frontier: Array[GalaxyMap.Star]) -> void:
	if frontier.is_empty() or f.money < 60.0:
		return
	var eager := (0.035 + f.hunger * 0.12) * 2.0
	if rng.randf() >= eager:
		return
	var s := _best(f, frontier)
	if _warned.has(f.id) and s.pos.distance_to(nest) < THARN_WARNING:
		return
	f.money -= 50.0
	_claim(s, f.id, 1.0)
	changed_hands += 1
	_near_nest(f, s)


## -- settlers ------------------------------------------------------------------

## Now and then a power picks a free system on its border and sends people to build
## there. In the game you play the station is built from goods hauled out to it (see
## Market); otherwise it simply takes a while.
func _settle() -> void:
	for colony: Dictionary in colonies.duplicate():
		if not factions[colony.faction].alive:
			colonies.erase(colony)
		elif not yards_outside and month - int(colony.turn) >= COLONY_TURNS:
			colony_done(colony.star)
	var held := _holdings()
	for f in factions:
		if colonies.size() >= COLONIES_MOST:
			return
		if not f.alive or f.money < COLONY_PRICE or colonies.any(func(c: Dictionary) -> bool: return c.faction == f.id):
			continue
		if rng.randf() >= COLONY_CHANCE * f.trait_of("explore") / 0.03:
			continue
		var frontier: Array[GalaxyMap.Star] = []
		for s: GalaxyMap.Star in held[f.id]:
			for l in s.links:
				var t := map.stars[l]
				if t.owner == -1 and not t.consumed and not frontier.has(t) and colony_at(l).is_empty():
					frontier.append(t)
		if frontier.is_empty():
			continue
		var s := _best(f, frontier)
		f.money -= COLONY_PRICE
		colonies.append({"star": s.id, "faction": f.id, "turn": month})
		_log(1, "settlers", "%s send%s settlers to %s." % [_the(f), _s(f), s.name], s.id)


## The colony being built at a system, or an empty dictionary.
func colony_at(star: int) -> Dictionary:
	for colony: Dictionary in colonies:
		if colony.star == star:
			return colony
	return {}


## The station stands: the system is settled and the border has moved.
func colony_done(star: int) -> void:
	var colony := colony_at(star)
	if colony.is_empty():
		return
	colonies.erase(colony)
	var f := factions[colony.faction]
	var s := map.stars[star]
	if not f.alive or s.owner != -1:
		return
	_claim(s, f.id, 1.0)
	changed_hands += 1
	_log(2, "settled", "%s settle%s %s and name%s it %s." % [_the(f), _s(f), s.name, _s(f),
		name_colony(star, f.culture)], s.id)


## What the settlers of a system call it, chosen the first time this is asked. It is
## for whoever opens the system to put it on the map.
func name_colony(star: int, culture: int) -> String:
	if not given_names.has(star):
		var taken := given_names.values()
		taken.append_array(map.stars.map(func(s: GalaxyMap.Star) -> String: return s.name))
		given_names[star] = SettlerNames.pick(seed_value, star, culture, taken)
	return given_names[star]


## The Combine's way: pay the owner. A poor or unhappy system sells.
func _buy(f: Faction, rivals: Array[GalaxyMap.Star]) -> void:
	if f.money < 100.0 or rivals.is_empty() or rng.randf() > (0.2 if expands else closed_buy):
		return
	var offers: Array[GalaxyMap.Star] = []
	for s in rivals:
		var seller := factions[s.owner]
		var price := _price(s)
		var keen := seller.money < price * 1.5 or s.loyalty < 0.75
		if keen and f.money >= price and not f.wars.has(seller.id) and s.id != seller.capital:
			offers.append(s)
	if offers.is_empty():
		return
	var s := _best(f, offers)
	var seller := factions[s.owner]
	var price := _price(s)
	f.money -= price
	seller.money += price
	s.owner = f.id
	s.loyalty = 0.7
	changed_hands += 1
	_log(1, "buy", "%s buys %s from %s." % [_the(f), s.title(), _mid(seller)], s.id)


func _price(s: GalaxyMap.Star) -> float:
	return (30.0 + s.pop * 15.0) * (0.4 + s.loyalty)


func _hire(f: Faction) -> void:
	if yards_outside:
		# Every ship is a built ship: money buys faster work at the yards instead.
		f.hired = 0.0
		if not f.wars.is_empty() and f.money > 250.0:
			f.build_rate *= 1.5
	elif not f.wars.is_empty() and f.money > 250.0 and f.hired < f.ships:
		f.money -= 120.0
		f.hired += 8.0
	elif f.wars.is_empty() and f.hired > 0.0:
		f.hired = maxf(0.0, f.hired - 2.0)


## The Clans would rather leave a poor system than settle it.
func _move_on(f: Faction, own: Array, frontier: Array[GalaxyMap.Star]) -> void:
	if frontier.is_empty() or own.size() < 3 or rng.randf() > 0.015 + f.hunger * 0.06:
		return
	var to := _best(f, frontier)
	var from: GalaxyMap.Star = null
	for s: GalaxyMap.Star in own:
		if s.id != f.capital and (from == null or s.food + s.ore < from.food + from.ore):
			from = s
	if from == null or to.food + to.ore < from.food + from.ore + 1.0:
		return
	if _warned.has(f.id) and to.pos.distance_to(nest) < THARN_WARNING:
		return
	var people := from.pop
	from.owner = -1
	from.pop = 0.0
	_claim(to, f.id, people)
	_near_nest(f, to)


## The Choir takes unhappy neighbours quietly. Sometimes it is caught.
func _absorb(f: Faction, rivals: Array[GalaxyMap.Star]) -> void:
	if rivals.is_empty() or rng.randf() > 0.014 + f.hunger * 0.05:
		return
	var s := _best(f, rivals)
	var victim := factions[s.owner]
	if s.id == victim.capital or s.loyalty > 0.8 or f.wars.has(victim.id):
		return
	s.owner = f.id
	s.loyalty = 0.75
	changed_hands += 1
	_log(1, "absorb", "%s goes quiet. It now answers to %s." % [s.title(), _mid(f)], s.id)
	if rng.randf() < 0.3 and not victim.truce.has(f.id):
		_declare(victim, f, s, "after finding the Choir inside %s" % s.title())


## The Accord makes dead worlds bloom, which everyone then wants.
func _bloom(f: Faction, own: Array, frontier: Array[GalaxyMap.Star]) -> void:
	if rng.randf() > 0.03 or f.money < 40.0:
		return
	var poorest: GalaxyMap.Star = null
	for s: GalaxyMap.Star in own + frontier:
		if s.food < 1.5 and (poorest == null or s.food < poorest.food):
			poorest = s
	if poorest == null:
		return
	f.money -= 30.0
	if poorest.food < 0.4:
		_log(1, "bloom", "A dead world at %s blooms under %s." % [poorest.title(), _mid(f)], poorest.id)
	poorest.food = minf(3.0, poorest.food + 1.2)


func _maybe_war(f: Faction, own: Array, rivals: Array[GalaxyMap.Star]) -> void:
	if rivals.is_empty() or f.wars.size() >= (2 if f.culture == C.MANDATE else 1) or tharn_awake:
		return
	var keen := f.trait_of("war") * (1.0 + 3.0 * f.hunger)
	# Hunger is met each culture's own way: the Combine buys, the Clans move,
	# the Accord grows more. Only the desperate among them fight for food.
	if rng.randf() > keen:
		return
	var s := _best(f, rivals)
	var target := factions[s.owner]
	if f.wars.has(target.id) or f.truce.get(target.id, 0) > month or not target.alive:
		return
	# Nobody attacks someone they think is stronger, and a strong neighbour
	# already at war elsewhere looks tempting.
	var theirs: float = f.believed.get(target.id, target.strength())
	if not target.wars.is_empty():
		theirs *= 0.7
	if f.strength() < theirs * 1.05:
		return
	var cause := "for the farms of %s" % s.title() if f.hunger > 0.15 else "over %s" % s.title()
	_declare(f, target, s, cause)


func _declare(a: Faction, b: Faction, over: GalaxyMap.Star, cause: String) -> void:
	if a.wars.has(b.id) or not a.alive or not b.alive:
		return
	if allied.has(a.id) and allied.has(b.id):
		return
	# Nobody opens a new war once the news of the Tharn has reached them.
	if tharn_awake and month >= _tharn_alarm.get(a.id, month + 1):
		return
	var w := War.new()
	w.a = a.id
	w.b = b.id
	w.since = month
	w.cause = cause
	w.prize = over.title()
	a.wars[b.id] = w
	b.wars[a.id] = w
	_log(2, "war", "%s go%s to war with %s %s." % [_the(a), "" if _s(a) == "" else "es", _mid(b), cause], over.id)


func _maybe_peace(f: Faction) -> void:
	for other_id: int in f.wars.keys():
		var w: War = f.wars[other_id]
		var age := month - w.since
		var tired := f.ships < 8.0 or age > 60
		if age > 6 and (tired and rng.randf() < 0.15 or rng.randf() < 0.01):
			_end_war(w)


func _end_war(w: War, quiet := false) -> void:
	var a := factions[w.a]
	var b := factions[w.b]
	a.wars.erase(b.id)
	b.wars.erase(a.id)
	a.truce[b.id] = month + TRUCE_MONTHS
	b.truce[a.id] = month + TRUCE_MONTHS
	if quiet:
		return
	var lasted := (month - w.since) * months_per_turn
	var net := w.taken_by_a - w.taken_by_b
	var total := w.taken_by_a + w.taken_by_b
	var result := "Neither side gains anything."
	if net > 0:
		result = "%s come%s out %d system%s ahead." % [_the(a), _s(a), net, "" if net == 1 else "s"]
	elif net < 0:
		result = "%s come%s out %d system%s ahead." % [_the(b), _s(b), -net, "" if net == -1 else "s"]
	var weight := 1 + mini(3, absi(net) / 2 + total / 8)
	_log(weight, "peace", "Peace between %s and %s after %s. %s" % [
		_mid(a), _mid(b), _span(lasted), result], a.capital)


static func _span(months: float) -> String:
	var n := roundi(months / 12.0)
	var unit := "year"
	if months < 1.0:
		n = roundi(months * 30.0)
		unit = "day"
	elif months < 12.0:
		n = roundi(months)
		unit = "month"
	n = maxi(n, 1)
	return "%d %s%s" % [n, unit, "" if n == 1 else "s"]


func _s(f: Faction) -> String:
	return "" if f.name.ends_with("Clans") else "s"


## -- fighting -----------------------------------------------------------------

func _launch_attacks() -> void:
	var seen := {}
	for f in factions:
		for w: War in f.wars.values():
			if not seen.has(w):
				seen[w] = true
				_launch(w)


func _launch(w: War) -> void:
	# A long front sees more than one fleet set out.
	for i in FRONTS:
		_send(w)


func _send(w: War) -> void:
	if not factions[w.a].wars.has(w.b) or rng.randf() > 0.45:
		return
	# Whoever is stronger presses harder.
	var a := factions[w.a]
	var b := factions[w.b]
	var a_attacks := rng.randf() < a.strength() / maxf(1.0, a.strength() + b.strength())
	var att := a if a_attacks else b
	var def := b if a_attacks else a
	if att.ships < 3.0:
		return
	var targets: Array[GalaxyMap.Star] = []
	var bases := {}          ## target id -> the attacker's star next to it
	for s in map.stars:
		if s.owner != def.id:
			continue
		for l in s.links:
			if map.stars[l].owner == att.id:
				targets.append(s)
				bases[s.id] = l
				break
	if targets.is_empty():
		# The two no longer touch.
		if month - w.since > 12:
			_end_war(w)
		return
	var fleet := Fleet.new()
	var target: GalaxyMap.Star = _best(att, targets)
	fleet.faction = att.id
	fleet.target = target.id
	fleet.from = bases[target.id]
	fleet.left = month
	fleet.arrives = month + 1 + int(map.stars[fleet.from].pos.distance_to(target.pos) / 8.0)
	_man(fleet, att, att.ships * 0.7 / att.wars.size())
	if fleet.hulls.is_empty():
		return
	_add_fleet(fleet)


func _man(fleet: Fleet, f: Faction, amount: float) -> void:
	fleet.hulls = _detach(f, amount)
	fleet.ships = Warship.total(fleet.hulls)
	f.away += fleet.ships


## A fleet's survivors come home.
func _come_home(fleet: Fleet) -> void:
	var f := factions[fleet.faction]
	f.away = maxf(0.0, f.away - fleet.ships)
	f.navy.append_array(fleet.hulls)
	f.ships += Warship.total(fleet.hulls)
	fleet.hulls = []


func _add_fleet(fleet: Fleet) -> void:
	fleet_no += 1
	fleet.id = fleet_no
	fleets.append(fleet)


## A war made to order over one system, with a fleet on its way there. For testing.
## Returns the fleet, or null where there is nobody to fight over it.
func stage_war(at: int, turns := 8) -> Fleet:
	var s := map.stars[at]
	if s.owner < 0 or tharn_awake:
		return null
	var def := factions[s.owner]
	var att: Faction = null
	var best := INF
	for f in factions:
		if not f.alive or f.id == def.id or (allied.has(f.id) and allied.has(def.id)):
			continue
		var far := map.stars[f.capital].pos.distance_to(s.pos)
		# An enemy already at war with them is the one that turns up.
		if f.wars.has(def.id):
			far -= 1.0e6
		if far < best:
			best = far
			att = f
	if att == null:
		return null
	att.truce.erase(def.id)
	def.truce.erase(att.id)
	_declare(att, def, s, "over %s" % s.title())
	var fleet := Fleet.new()
	fleet.faction = att.id
	fleet.target = at
	fleet.from = att.capital
	fleet.left = month
	fleet.arrives = month + turns
	# Made to order: a navy too small to send one is topped up.
	while att.ships < 20.0:
		_commission(att, att.capital)
	_man(fleet, att, att.ships * 0.5)
	_add_fleet(fleet)
	return fleet


func _arrivals() -> void:
	# Fleets that march are fought when they get there, not when the month says.
	if marches:
		return
	var waiting: Array[Fleet] = []
	for fleet in fleets:
		if fleet.arrives > month:
			waiting.append(fleet)
		else:
			_battle(fleet)
	fleets = waiting


func _battle(fleet: Fleet) -> void:
	var att := factions[fleet.faction]
	var s := map.stars[fleet.target]
	# The war may be over, or the system may have changed hands on the way.
	if not att.alive or s.owner < 0 or not att.wars.has(s.owner):
		_disband(fleet, s.id, s.owner == att.id)
		return
	var def := factions[s.owner]
	var w: War = att.wars[def.id]

	# A fleet fighting far from home arrives weaker.
	var far := 1.0 / (1.0 + map.stars[att.capital].pos.distance_to(s.pos) / (90.0 * WIDTH))
	var near := 1.0 / (1.0 + map.stars[def.capital].pos.distance_to(s.pos) / (180.0 * WIDTH))
	var agree_a := 1.0
	var agree_d := 1.0
	# The clans rarely agree: often only some of them turn up.
	if att.culture == C.CLANS:
		agree_a = rng.randf_range(0.55, 1.0)
	if def.culture == C.CLANS:
		agree_d = rng.randf_range(0.55, 1.0)
	var hired := att.hired * 0.7 / att.wars.size()
	var push := (fleet.ships + hired) * att.trait_of("attack") * far * agree_a * (1.0 + fleet.aid_att)
	var guard := (def.ships + def.hired) * 0.7 / maxi(1, def.wars.size())
	# Where fleets march, only what is really there can defend.
	var there: Array[Warship] = []
	if marches:
		there = posted(def, s.id)
		guard = Warship.total(there) * DUG_IN + def.hired * 0.7 / maxi(1, def.wars.size())
	var hold := guard * def.trait_of("defence") * near * agree_d \
			+ s.pop * 2.0 + (25.0 if s.id == def.capital else 0.0)
	if not expands:
		hold *= closed_guard[def.culture]
	hold *= 1.0 + fleet.aid_def
	var odds := pow(push, 2) / maxf(1.0, pow(push, 2) + pow(hold, 2))
	var won := rng.randf() < odds
	var size := minf(push, hold)
	# The attacker's losses fall on the fleet that fought.
	var toll := size * (0.08 if won else 0.18)
	var from_hired := minf(att.hired, toll * 0.6)
	att.hired -= from_hired
	var sunk := _sink(att, fleet.hulls, toll - from_hired)
	fleet.ships = maxf(fleet.ships - sunk, 0.0)
	att.away = maxf(att.away - sunk, 0.0)
	if marches:
		var toll_there := size * (0.14 if won else 0.08)
		var hired_down := minf(def.hired, toll_there * 0.6)
		def.hired -= hired_down
		_sink_there(def, there, toll_there - hired_down)
	else:
		_lose(def, size * (0.14 if won else 0.08))
	_disband(fleet, s.id, won)
	if not won:
		if fleet.aid_att > 0.0 or fleet.aid_def > 0.0:
			_log(2, "held", "%s hold%s %s against %s." % [_the(def), _s(def), s.title(), _mid(att)], s.id)
		return
	_seize(att, def, s)


## The attacker has won the day: the system changes hands.
func _seize(att: Faction, def: Faction, s: GalaxyMap.Star) -> void:
	var w: War = att.wars[def.id]
	if yards_outside and rng.randf() < 0.35:
		damaged.append(s.id)
		_log(1, "wreck", "A station at %s is wrecked in the fighting." % s.title(), s.id)
	# What is left of the defenders gets out, back to their capital.
	var beaten: Array[Warship] = []
	if marches:
		beaten = posted(def, s.id)
	s.owner = att.id
	s.pop = maxf(0.5, s.pop * 0.75)
	s.loyalty = 0.35
	changed_hands += 1
	if att.id == w.a:
		w.taken_by_a += 1
	else:
		w.taken_by_b += 1
	if s.id == def.capital:
		if def.id < 5:
			_log(4, "capital", "%s take%s %s, the capital of %s." % [_the(att), _s(att), s.title(), _mid(def)], s.id)
		_new_capital(def)
	else:
		_log(1, "taken", "%s take%s %s from %s." % [_the(att), _s(att), s.title(), _mid(def)], s.id)
	if not beaten.is_empty():
		_retreat(def, beaten, s.id)


## A battle fought out ship by ship (see Battle): no dice, the winner is known and the
## losses are already counted. Every fleet bound for that system goes home.
func settle(fleet: Fleet, attacker_won: bool) -> void:
	var att := factions[fleet.faction]
	var s := map.stars[fleet.target]
	var waiting: Array[Fleet] = []
	var over: Array[Fleet] = []
	for other in fleets:
		# Where fleets march, one still on its way comes on.
		if other.target == s.id and (not marches or other == fleet or other.landed):
			over.append(other)
		else:
			waiting.append(other)
	fleets = waiting
	for other in over:
		_disband(other, s.id, attacker_won == (other.faction == att.id))
	if not att.alive or s.owner < 0 or not att.wars.has(s.owner):
		return
	var def := factions[s.owner]
	if attacker_won:
		_seize(att, def, s)
	else:
		_log(2, "held", "%s hold%s %s against %s." % [_the(def), _s(def), s.title(), _mid(att)], s.id)


## A fleet's business at `at` is over. Where fleets march, the winners stay where
## they are and the beaten have to fly all the way back.
func _disband(fleet: Fleet, at: int, stays: bool) -> void:
	if not marches:
		_come_home(fleet)
	elif stays and map.stars[at].owner >= 0:
		for s: Warship in fleet.hulls:
			s.post = at
		_come_home(fleet)
	else:
		march_home(factions[fleet.faction], fleet.hulls, at, fleet.from)
		fleet.hulls = []
		fleet.ships = 0.0


## Ships already out on their way back from `from` to `to`.
func march_home(f: Faction, hulls: Array[Warship], from: int, to: int) -> void:
	if hulls.is_empty():
		return
	if map.stars[to].owner != f.id:
		to = f.capital
	var column := Fleet.new()
	column.kind = RETURN
	column.faction = f.id
	column.from = from
	column.target = to
	column.left = month
	column.arrives = month + 1
	column.hulls = hulls
	column.ships = Warship.total(hulls)
	fleet_no += 1
	column.id = fleet_no
	columns.append(column)


## Ships of the home navy pulling out of a system they have lost.
func _retreat(f: Faction, hulls: Array[Warship], from: int) -> void:
	muster(f, hulls)
	march_home(f, hulls, from, f.capital)


## Takes these ships out of the home navy, to go somewhere.
func muster(f: Faction, hulls: Array[Warship]) -> void:
	var going := {}
	for s: Warship in hulls:
		going[s] = true
	var kept: Array[Warship] = []
	for s: Warship in f.navy:
		if not going.has(s):
			kept.append(s)
	f.navy = kept
	var worth := Warship.total(hulls)
	f.ships = maxf(f.ships - worth, 0.0)
	f.away += worth


## -- where the home navy keeps watch --------------------------------------------

## Every ship at home is somewhere. Any that is nowhere, or in a system its power no
## longer holds, is given the post that has fewest for what it is worth: the capital
## first, then the borders, then the rest.
func post_ships(f: Faction) -> void:
	var lost_posts: Array[Warship] = []
	for s: Warship in f.navy:
		if s.post < 0 or map.stars[s.post].owner != f.id:
			lost_posts.append(s)
	if lost_posts.is_empty():
		return
	var weight := {}
	var count := {}
	for star in map.stars:
		if star.owner == f.id:
			weight[star.id] = POST_CAPITAL if star.id == f.capital else 1.0
			if star.id != f.capital and star.links.any(func(l: int) -> bool: return map.stars[l].owner >= 0 and map.stars[l].owner != f.id):
				weight[star.id] = POST_BORDER
			count[star.id] = 0
	if weight.is_empty():
		return
	for s: Warship in f.navy:
		if count.has(s.post):
			count[s.post] += 1
	# Big ships first, so that they are shared out evenly.
	lost_posts.sort_custom(func(a: Warship, b: Warship) -> bool:
		return a.id < b.id if a.kind == b.kind else a.kind > b.kind)
	for s: Warship in lost_posts:
		var best := -1
		var least := INF
		for id: int in weight:
			var crowd: float = (count[id] + 1) / weight[id]
			if crowd < least:
				least = crowd
				best = id
		s.post = best
		count[best] += 1


## The ships of a power's home navy that are in this system.
func posted(f: Faction, at: int) -> Array[Warship]:
	post_ships(f)
	var out: Array[Warship] = []
	for s: Warship in f.navy:
		if s.post == at:
			out.append(s)
	return out


## Losses among the ships in one place, which come out of the home navy.
func _sink_there(f: Faction, there: Array[Warship], amount: float) -> void:
	var left := there.duplicate() as Array[Warship]
	var gone := _sink(f, left, amount)
	if gone <= 0.0:
		return
	var still := {}
	for s: Warship in left:
		still[s] = true
	for s: Warship in there:
		if not still.has(s):
			f.navy.erase(s)
	f.ships = maxf(f.ships - gone, 0.0)


func _lose(f: Faction, amount: float) -> void:
	var from_hired := minf(f.hired, amount * 0.6)
	f.hired -= from_hired
	_scrap(f, amount - from_hired)


func _new_capital(f: Faction) -> void:
	var best := -1
	var pop := -1.0
	for s in map.stars:
		if s.owner == f.id and s.pop > pop:
			pop = s.pop
			best = s.id
	if best >= 0:
		f.capital = best


## -- war on the supply lines ----------------------------------------------------

const RAID_TURNS := 6
const RAID_SHIPS := 6 * Warship.SCALE

## Small war parties go after what an enemy lives on. They are corvettes out of the
## navy, and patrols pick some of them off before the rest come home.
func _raiding() -> void:
	var still: Array[Fleet] = []
	for raid in raids:
		var att := factions[raid.faction]
		var s := map.stars[raid.target]
		if not att.alive or raid.arrives <= month or s.owner < 0 or not att.wars.has(s.owner):
			_come_home(raid)
			continue
		if rng.randf() < 0.35 and factions[s.owner].ships > 1.0:
			var sunk := strike(att, raid.hulls, rng.randi_range(1, 2) * Warship.SCALE)
			raid.ships = maxf(raid.ships - sunk, 0.0)
			att.away = maxf(att.away - sunk, 0.0)
		if raid.hulls.is_empty():
			continue
		if rng.randf() < 0.04:
			damaged.append(s.id)
			_log(2, "wreck", "Raiders of %s wreck a station at %s." % [_mid(att), s.title()], s.id)
		still.append(raid)
	raids = still
	for f in factions:
		if not f.alive or f.ships < 12.0 or raids.any(func(r: Fleet) -> bool: return r.faction == f.id) or rng.randf() > 0.25:
			continue
		for other: int in f.wars:
			var targets: Array[GalaxyMap.Star] = []
			for s in map.stars:
				if s.owner == other and value.get(s.id, 0.0) > 0.0 \
						and s.links.any(func(l: int) -> bool: return map.stars[l].owner == f.id):
					targets.append(s)
			if targets.is_empty():
				continue
			var raid := Fleet.new()
			var target := _best(f, targets)
			raid.faction = f.id
			raid.target = target.id
			raid.from = f.capital
			raid.left = month
			raid.arrives = month + RAID_TURNS
			raid.hulls = _corvettes(f, RAID_SHIPS)
			raid.ships = Warship.total(raid.hulls)
			if raid.hulls.is_empty():
				break
			f.away += raid.ships
			fleet_no += 1
			raid.id = fleet_no
			raids.append(raid)
			_log(1, "raid", "Raiders of %s prey on shipping at %s." % [_mid(f), target.title()], target.id)
			break


func _corvettes(f: Faction, number: int) -> Array[Warship]:
	var out: Array[Warship] = []
	for i in range(f.navy.size() - 1, -1, -1):
		if out.size() >= number:
			break
		if f.navy[i].kind == Warship.Kind.CORVETTE:
			out.append(f.navy[i])
			f.navy.remove_at(i)
	f.ships = maxf(f.ships - out.size() * Warship.STRENGTH[Warship.Kind.CORVETTE], 0.0)
	return out


## -- empires come apart -------------------------------------------------------

func _unrest() -> void:
	var held := _holdings()
	# Breakaways born this month are not in the table yet.
	for f: Faction in factions.slice(0, held.size()):
		if not f.alive or held[f.id].is_empty():
			continue
		var over := maxf(0.0, held[f.id].size() / (f.trait_of("reach") * STRETCH) - 1.0)
		var home := map.stars[f.capital].pos
		var angry: Array[GalaxyMap.Star] = []
		for s: GalaxyMap.Star in held[f.id]:
			var far := maxf(0.0, s.pos.distance_to(home) / WIDTH - 25.0) / 100.0
			var target := 1.0 - over * (0.5 + far * 2.0) - far * 0.6 - f.hunger * 0.7 \
					- 0.06 * f.wars.size()
			s.loyalty += (clampf(target, 0.0, 1.0) - s.loyalty) * 0.02
			if s.loyalty < 0.4 and s.id != f.capital:
				angry.append(s)
		if angry.size() >= 3 and rng.randf() < 0.012 * angry.size() / 3.0:
			_revolt(f, angry)


func _revolt(f: Faction, angry: Array[GalaxyMap.Star]) -> void:
	var lead := angry[rng.randi() % angry.size()]
	var group: Array[GalaxyMap.Star] = [lead]
	var i := 0
	while i < group.size():
		for l in group[i].links:
			var t := map.stars[l]
			if t.owner == f.id and t.loyalty < 0.55 and t.id != f.capital and not group.has(t):
				group.append(t)
		i += 1
	if group.size() < 3:
		return
	var alive := 0
	for o in factions:
		if o.alive:
			alive += 1
	if alive >= MAX_POWERS:
		return
	var n := Faction.new()
	n.id = factions.size()
	n.culture = f.culture
	n.parent = f.id
	n.founded = month
	n.capital = lead.id
	n.name = _state_name(lead)
	# Ships change sides with the rebels. None are conjured.
	var going := minf(f.ships * 0.8 * group.size() / maxi(1, map.owned_by(f.id).size()) + group.size() * 2.0, f.ships * 0.7)
	n.navy = _detach(f, going)
	n.ships = Warship.total(n.navy)
	n.money = 80.0
	factions.append(n)
	if tharn_awake and _tharn_alarm.has(f.id):
		_tharn_alarm[n.id] = _tharn_alarm[f.id]
	for s in group:
		s.owner = n.id
		s.loyalty = 1.0
	n.peak = group.size()
	changed_hands += group.size()
	_log(4 if group.size() >= 8 else 3, "split", "%s breaks away from %s, taking %d systems. They call themselves %s." % [
		lead.title(), _mid(f), group.size(), _mid(n)], lead.id)
	_declare(f, n, lead, "to bring %s back" % lead.title())


func _state_name(s: GalaxyMap.Star) -> String:
	var forms := ["%s League", "Free %s", "%s Republic", "%s Compact", "Kingdom of %s", "%s Union"]
	var n: String = forms[rng.randi() % forms.size()] % s.title()
	for o in factions:
		if o.name == n:
			return "New " + n
	return n


func _bury() -> void:
	var count := PackedInt32Array()
	count.resize(factions.size())
	for s in map.stars:
		if s.owner >= 0 and s.owner < factions.size():
			count[s.owner] += 1
	for f in factions:
		if f.alive and count[f.id] == 0:
			f.alive = false
			f.navy.clear()
			f.ships = 0.0
			for w: War in f.wars.values():
				_end_war(w, true)
			_log(5 if f.id < 5 else 2, "fall", "%s %s no more. At their height they held %d systems." % [
				_the(f), "are" if f.name.ends_with("Clans") else "is", f.peak], f.capital)
		elif f.alive and f.capital >= 0 and map.stars[f.capital].owner != f.id:
			_new_capital(f)


## -- the dark beyond the bubble, and the Tharn --------------------------------

## A ship sent far past the last settled system. It may find nothing, or a
## warning, or the thing the warnings are about.
func _expedition(f: Faction, own: Array) -> void:
	if f.money < 80.0:
		return
	f.money -= 40.0
	var from: GalaxyMap.Star = own[rng.randi() % own.size()]
	var reach := 15.0 + month / 12.0 * 0.5     # ships range further as years pass
	var to := from.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, reach)
	if to.length() > GalaxyMap.RADIUS:
		return
	var found: GalaxyMap.Star = null
	for s in map.stars:
		if found == null or s.pos.distance_squared_to(to) < found.pos.distance_squared_to(to):
			found = s
	if _warned.has(f.id) and found.pos.distance_to(nest) < THARN_WARNING:
		return
	found.explored = true
	_near_nest(f, found)


func _near_nest(f: Faction, s: GalaxyMap.Star) -> void:
	if tharn_awake or tharn_queen_at >= 0 or tharn_won:
		return
	var d := s.pos.distance_to(nest)
	if d < THARN_WAKES:
		_wake(f, s)
	elif d < THARN_WARNING and not _warned.has(f.id):
		if rng.randf() < f.trait_of("heed"):
			_warned[f.id] = true
			_log(3, "warning", "A crew from %s finds old warnings near %s. They turn back and mark the region closed." % [_mid(f), s.title()], s.id)
		else:
			_log(2, "ignored", "A crew from %s finds strange carvings near %s and thinks nothing of them." % [_mid(f), s.title()], s.id)


func _wake(f: Faction, s: GalaxyMap.Star) -> void:
	tharn_awake = true
	tharn_woken += 1
	tharn_ships = 60.0
	_log(5, "tharn", "A crew from %s disturbs something at %s. THE THARN ARE AWAKE." % [_mid(f), s.title()], s.id)
	_tharn_take(s)
	_tharn_alarm.clear()
	# News travels: those far away hear later.
	for o in factions:
		_tharn_alarm[o.id] = month + 3 + int(map.stars[o.capital].pos.distance_to(s.pos) / 6.0)


const THARN := -2


func _tharn_take(s: GalaxyMap.Star) -> void:
	s.owner = THARN
	s.pop = 0.0
	s.consumed = true


func _tharn_turn() -> void:
	if tharn_won:
		return
	if not tharn_awake:
		if tharn_queen_at >= 0 and month >= tharn_queen_at:
			_queen_returns()
		return
	var lair: Array[GalaxyMap.Star] = []
	var edge: Array[GalaxyMap.Star] = []
	for s in map.stars:
		if s.owner == THARN:
			lair.append(s)
	var seen := {}
	for s in lair:
		for l in s.links:
			var t := map.stars[l]
			if t.owner != THARN and not t.consumed and not seen.has(l):
				seen[l] = true
				edge.append(t)
	tharn_ships += 2.7 + lair.size() * 0.23

	# They eat outward, mostly toward where the people are.
	for bite in 1 + lair.size() / 25:
		if edge.is_empty() or rng.randf() > 0.46:
			continue
		edge.sort_custom(func(x: GalaxyMap.Star, y: GalaxyMap.Star) -> bool:
			return x.pos.length_squared() < y.pos.length_squared())
		var s: GalaxyMap.Star = edge.pop_at(rng.randi() % mini(6, edge.size()))
		if s.owner == -1:
			_tharn_take(s)
		else:
			var def := factions[s.owner]
			var hold := def.strength() * def.trait_of("defence") * 0.5 + s.pop * 3.0
			var push := tharn_ships * 0.6
			if rng.randf() < pow(push, 2) / maxf(1.0, pow(push, 2) + pow(hold, 2)):
				_lose(def, hold * 0.12)
				_log(2 if Atlas.REAL_SUNS.has(s.name) else 1, "consumed", "The Tharn consume %s. %d million people are gone." % [s.title(), maxi(1, roundi(s.pop * 40))], s.id)
				_tharn_take(s)
			else:
				tharn_ships = maxf(5.0, tharn_ships - hold * 0.12)

	# Everyone who has heard stops their own wars and sends what they dare.
	for f in factions:
		if not f.alive or month < _tharn_alarm.get(f.id, month + 6):
			if not _tharn_alarm.has(f.id):
				_tharn_alarm[f.id] = month + 6
			continue
		for w: War in f.wars.values():
			_end_war(w, true)
		if rng.randf() > 0.16:
			continue
		var front: Array[GalaxyMap.Star] = []
		for s in map.stars:
			if s.owner != THARN:
				continue
			for l in s.links:
				var o := map.stars[l].owner
				if o != THARN:
					front.append(s)
					break
		if front.is_empty():
			break
		var t := front[rng.randi() % front.size()]
		var far := 1.0 / (1.0 + map.stars[f.capital].pos.distance_to(t.pos) / (120.0 * WIDTH))
		var push := f.strength() * f.trait_of("attack") * far * 0.8
		var hold := tharn_ships * 0.5
		var won := rng.randf() < pow(push, 2) / maxf(1.0, pow(push, 2) + pow(hold, 2))
		_lose(f, minf(push, hold) * (0.08 if won else 0.16))
		tharn_ships = maxf(0.0, tharn_ships - minf(push, hold) * (0.20 if won else 0.06))
		if won:
			t.owner = -1     # retaken, but dead

	_tharn_outcome()


func _tharn_outcome() -> void:
	var lair := 0
	var living := 0
	for s in map.stars:
		if s.owner == THARN:
			lair += 1
		elif s.owner >= 0:
			living += 1
	if living == 0:
		tharn_won = true
		tharn_awake = false
		_log(5, "tharn_won", "The last world falls. The Tharn hold the galaxy, and what is left of humanity hides.", -1)
	elif lair == 0:
		tharn_awake = false
		# One queen is enough. The bigger the war, the likelier one slipped away.
		if rng.randf() < 0.5 / tharn_woken:
			tharn_queen_at = month + rng.randi_range(96, 240)
			_log(4, "tharn_beaten", "The last Tharn hive burns. The alliance declares victory.", -1)
		else:
			_log(5, "tharn_ended", "The last Tharn queen is found and killed. It is over.", -1)


func _queen_returns() -> void:
	var dead: Array[GalaxyMap.Star] = []
	for s in map.stars:
		if s.consumed and s.owner == -1:
			dead.append(s)
	tharn_queen_at = -1
	if dead.is_empty():
		return
	var s := dead[rng.randi() % dead.size()]
	tharn_awake = true
	tharn_woken += 1
	tharn_ships = 50.0 + 20.0 * tharn_woken
	_log(5, "tharn", "A queen survived. THE THARN RISE AGAIN at %s." % s.title(), s.id)
	_tharn_take(s)
	_tharn_alarm.clear()
	for o in factions:
		_tharn_alarm[o.id] = month + 3 + int(map.stars[o.capital].pos.distance_to(s.pos) / 6.0)


## -- reading the galaxy -------------------------------------------------------

## Systems held by each living faction, biggest first: [[faction, count], ...].
func standings() -> Array:
	var held := _holdings()
	var out: Array = []
	for f in factions:
		if f.alive:
			out.append([f, held[f.id].size()])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


## Share of all settled systems held by the biggest power.
func top_share() -> float:
	var table := standings()
	var total := 0
	for row in table:
		total += row[1]
	return 0.0 if total == 0 else float(table[0][1]) / total


## -- putting it away ----------------------------------------------------------

const FACTION_KEYS := ["id", "name", "culture", "capital", "money", "ships", "hired", "away",
	"hunger", "alive", "parent", "founded", "peak", "supply", "points", "built", "lost", "trade"]
const WAR_KEYS := ["a", "b", "since", "taken_by_a", "taken_by_b", "cause", "prize"]
const FLEET_KEYS := ["faction", "target", "from", "left", "arrives", "ships", "id", "aid_att", "aid_def",
	"kind", "out", "land", "called", "landed", "hunts", "helps"]


static func _take(thing: Object, keys: Array) -> Array:
	return keys.map(func(k: String) -> Variant: return thing.get(k))


static func _give(thing: Object, keys: Array, values: Array) -> void:
	# Older saves kept fewer things about a fleet.
	for i in mini(keys.size(), values.size()):
		thing.set(keys[i], values[i])


## Everything that changes as months pass, as plain values. The Tharn are left out:
## the game you play cannot wake them yet.
func to_state() -> Dictionary:
	var powers := []
	var wars := []
	var seen := {}
	for f in factions:
		powers.append([_take(f, FACTION_KEYS), f.truce.duplicate(), f.believed.duplicate(), f.wars.keys()])
		for w: War in f.wars.values():
			if not seen.has(w):
				seen[w] = true
				wars.append(_take(w, WAR_KEYS))
	return {"colonies": colonies.duplicate(true), "month": month, "fleet_no": fleet_no, "ship_no": ship_no,
		"scale": Warship.SCALE, "stride": 5,
		"columns": columns.map(func(x: Fleet) -> Array: return _take(x, FLEET_KEYS)),
		"column_hulls": columns.map(func(x: Fleet) -> PackedInt32Array: return Warship.pack(x.hulls)),
		"navies": factions.map(func(f: Faction) -> PackedInt32Array: return Warship.pack(f.navy)),
		"hulls": fleets.map(func(x: Fleet) -> PackedInt32Array: return Warship.pack(x.hulls)), "rng": rng.state, "changed": changed_hands, "powers": powers, "wars": wars,
		"fleets": fleets.map(func(x: Fleet) -> Array: return _take(x, FLEET_KEYS)),
		"raids": raids.map(func(x: Fleet) -> Array: return _take(x, FLEET_KEYS)),
		"raiders": raids.map(func(x: Fleet) -> PackedInt32Array: return Warship.pack(x.hulls)),
		"owner": PackedInt32Array(map.stars.map(func(x: GalaxyMap.Star) -> int: return x.owner)),
		"pop": PackedFloat64Array(map.stars.map(func(x: GalaxyMap.Star) -> float: return x.pop)),
		"loyalty": PackedFloat64Array(map.stars.map(func(x: GalaxyMap.Star) -> float: return x.loyalty)),
		"food": PackedFloat64Array(map.stars.map(func(x: GalaxyMap.Star) -> float: return x.food))}


## The ships of a saved galaxy. Saves from before 0.42 kept only a number for each
## navy: it is turned into that many ships.
func _man_from(state: Dictionary) -> void:
	ship_no = state.get("ship_no", 0)
	if state.has("navies"):
		for i in factions.size():
			factions[i].navy = Warship.unpack(state.navies[i], state.get("stride", 4))
			factions[i].ships = Warship.total(factions[i].navy)
		for i in fleets.size():
			fleets[i].hulls = Warship.unpack(state.hulls[i], state.get("stride", 4))
		return
	for f in factions:
		var had := f.ships + f.hired
		f.hired = 0.0
		f.ships = 0.0
		f.navy = []
		while f.ships < had:
			_commission(f, f.capital)
	for fleet in fleets:
		var f := factions[fleet.faction]
		while Warship.total(fleet.hulls) < fleet.ships:
			_commission(f, f.capital)
			var s: Warship = f.navy.pop_back()
			f.ships -= Warship.STRENGTH[s.kind]
			fleet.hulls.append(s)
		fleet.ships = Warship.total(fleet.hulls)
	for f in factions:
		f.away = 0.0
		for fleet in fleets:
			if fleet.faction == f.id:
				f.away += fleet.ships


## A save from before navies were this many: each ship it kept is that many now,
## which together count for as much as it did.
func _upgrade_navies(state: Dictionary) -> void:
	var times: int = Warship.SCALE / int(state.get("scale", 1))
	if times <= 1 or not state.has("navies"):
		return
	for f in factions:
		_multiply(f.navy, times)
		f.ships = Warship.total(f.navy)
	for fleet in fleets + raids:
		_multiply(fleet.hulls, times)
		fleet.ships = Warship.total(fleet.hulls)


func _multiply(list: Array[Warship], times: int) -> void:
	for s: Warship in list.duplicate():
		for i in times - 1:
			var more := Warship.new()
			ship_no += 1
			more.id = ship_no
			more.kind = s.kind
			more.yard = s.yard
			more.month = s.month
			list.append(more)


## Takes up a galaxy made from the same seed where it was put away.
func from_state(state: Dictionary) -> void:
	month = state.month
	colonies.assign(state.get("colonies", []).duplicate(true))
	rng.state = state.rng
	changed_hands = state.changed
	factions.clear()
	for row: Array in state.powers:
		var f := Faction.new()
		_give(f, FACTION_KEYS, row[0])
		f.truce = (row[1] as Dictionary).duplicate()
		f.believed = (row[2] as Dictionary).duplicate()
		factions.append(f)
	var fought := {}
	for row: Array in state.wars:
		var w := War.new()
		_give(w, WAR_KEYS, row)
		fought[Vector2i(mini(w.a, w.b), maxi(w.a, w.b))] = w
	# In the order each faction had them, which is the order they are fought in.
	for i in factions.size():
		for other: int in state.powers[i][3]:
			factions[i].wars[other] = fought[Vector2i(mini(i, other), maxi(i, other))]
	fleets.clear()
	fleet_no = state.get("fleet_no", 0)
	for row: Array in state.fleets:
		var fleet := Fleet.new()
		_give(fleet, FLEET_KEYS, row)
		if fleet.id == 0:
			_add_fleet(fleet)
		else:
			fleets.append(fleet)
	_man_from(state)
	raids.clear()
	for i in state.get("raids", []).size():
		var raid := Fleet.new()
		_give(raid, FLEET_KEYS, state.raids[i])
		raid.hulls = Warship.unpack(state.raiders[i], state.get("stride", 4))
		raids.append(raid)
	columns.clear()
	for i in state.get("columns", []).size():
		var column := Fleet.new()
		_give(column, FLEET_KEYS, state.columns[i])
		column.hulls = Warship.unpack(state.column_hulls[i], state.get("stride", 4))
		columns.append(column)
	_upgrade_navies(state)
	for i in map.stars.size():
		var star := map.stars[i]
		star.owner = state.owner[i]
		star.pop = state.pop[i]
		star.loyalty = state.loyalty[i]
		star.food = state.food[i]
