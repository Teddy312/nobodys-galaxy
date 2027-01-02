## Money, cargo, market prices, jobs and upgrades.
## No scene or input code here, so it can be tested and balanced alone.
class_name Economy
extends RefCounted

const SAVE_PATH := "user://save.cfg"
const SHAPE := 3                 ## raised when the galaxy is laid out anew
## The places you can dock at in the system you are in, and their names.
static var PORTS: Array = ["kestrel", "picket"]
static var HUB := ""             ## the port that is a great hub, if this system has one
static var PORT_NAMES := {"kestrel": "KESTREL STATION", "picket": "PICKET ROCK"}
static var PORT_SHORT := {"kestrel": "KESTREL", "picket": "PICKET"}

## name, base price, in the order of Industry's numbers. MEDICINE spoils, CRYSTALS break,
## STIMS are illegal at Kestrel.
const GOODS := [["FOOD", 18], ["ORE", 14], ["MACHINES", 55], ["MEDICINE", 50], ["CRYSTALS", 60], ["STIMS", 70],
	["GAS", 12], ["METAL", 32], ["FUEL CELLS", 30], ["ELECTRONICS", 90], ["HULL PARTS", 75], ["WEAPONS", 120]]
## The order the market lists them in: raw first, then what is made from it.
const SHOWN := [0, 1, 6, 4, 7, 8, 9, 10, 2, 11, 3, 5]
const USUAL := 72.0             ## a shelf this full asks the normal price
const SELL_SHARE := 0.92
const LOT := 4                  ## units moved by one tap

const SPOIL_EVERY := 45.0
const SCAN_CHANCE := 0.3
const FINE_PER_UNIT := 40

## War makes things dear: how much each good rises where the fleets are.
const WAR_DEAR := [0.4, 0.35, 0.3, 0.6, 0.0, 0.25, 0.3, 0.35, 0.4, 0.3, 0.4, 0.5]
const WAR_PAY := 0.4             ## and how much more work pays there
const FLEET_PAY := 550           ## for winning a skirmish under contract
## War work: a siege to support, ships to destroy, convoy fights and station fights to win.
const WAR_KINDS := ["WAR", "SHIPS", "CONVOY", "STATION"]
## Mining and charting work pays this, and more for the ranked sort.
const MINE_PAY := 80             ## on top of twice what the goods are worth
const CHART_PAY := 220
const CHART_STEP := 260          ## more for each rank a chart job asks
const CHART_REACH := 34.0        ## light years away a chart job may send you
const RANK_PAY := 0.5            ## extra for each rank a haul or a hunt asks
const SHIPS_WANTED := 8
const FIGHTS_WANTED := 2
const WAR_WORK_PAY := {"SHIPS": 320, "CONVOY": 300, "STATION": 450}
## What each enemy of a ship's owner pays for destroying it: a fighter, a frigate, a
## capital ship, a trader and a patrol.
const BOUNTY := [25, 150, 600, 40, 30]

const START_CREDITS := 250
const HAUL_REACH := 2            ## gates away a shortage or a pirate band makes it on to a board
const SHORT_LEAST := 3           ## crates short before anyone posts a job about it
const RUSH_SHORT := 0.2          ## and this share of the shelf empty before it is urgent
const FAR_PAY := 0.35            ## extra for each gate
## What each line of a job board is for, so there is always some of every sort.
const SLOTS := ["HAUL", "HAUL", "HAUL", "RUSH", "HUNT", "HUNT", "HUNT", "SCAN", "SCAN", "SCAN", "FETCH", "FETCH", "FETCH",
	"HAUL", "HUNT", "MINE", "MINE", "CHART", "CHART"]
const RANKED := [13, 14, 16, 18]  ## the lines of a board that ask for a rank
const BOARD_SIZE := 19
## The sorts of work, in the order the board lists them.
const TYPES := [["COURIER", ["HAUL", "RUSH"]], ["HUNTING", ["HUNT"]], ["SCANNING", ["SCAN"]], ["RETRIEVAL", ["FETCH"]], ["MINING", ["MINE"]], ["EXPLORING", ["CHART"]], ["FLEET", ["WAR", "SHIPS", "CONVOY", "STATION"]]]
const REPUTATION := {"WAR": 8, "SHIPS": 6, "CONVOY": 6, "STATION": 8, "HAUL": 3, "RUSH": 5, "HUNT": 6, "SCAN": 4, "FETCH": 5, "MINE": 5, "CHART": 5}
const LOOT_CHANCE := {"WAR": 0.3, "SHIPS": 0.15, "CONVOY": 0.2, "STATION": 0.25, "HAUL": 0.06, "RUSH": 0.1, "HUNT": 0.15, "SCAN": 0.1, "FETCH": 0.2, "MINE": 0.1, "CHART": 0.15}
const GOODS_CHANCE := 0.15      ## or else some trade goods on top of the pay
const STIMS := 5                ## illegal, so never handed out
## Rare things a job sometimes turns up, and what a collector gives for them.
const LOOT := [["STAR GEM", 450], ["PROTOTYPE CHIP", 600], ["OLD DRIVE CORE", 850]]
const KILL_PAY := 15            ## salvage from each pirate

const UPGRADES := ["HOLD", "GUNS", "SHIELDS", "ENGINE"]
const COSTS := {"HOLD": [600, 1600], "GUNS": [500, 1400], "SHIELDS": [500, 1400], "ENGINE": [450, 1300]}
const HOLD_SIZE := [12, 20, 30]
const GUN_POWER := [1.0, 1.25, 1.5]
const SHIELD_POWER := [1.0, 1.3, 1.6]
const ENGINE_POWER := [1.0, 1.1, 1.2]

const REPAIR_PER_POINT := 1.0
const MISSILE_PRICE := 8


class Job:
	var kind := "HAUL"          ## HAUL, RUSH, HUNT, SCAN or FETCH; "" for a gap on the board
	var from := "kestrel"
	var to := "picket"
	var size := 0               ## crates, or pirates still to destroy
	var good := -1              ## HAUL and RUSH: what the crates hold
	var band := -1              ## HUNT: whose ships
	var posted := -1            ## the system whose board it is on
	var gates := 0              ## how far off the work is
	var pay := 0
	var system := -1             ## where it is to be done; -1 before there was a galaxy
	var place := ""              ## the name of where it goes
	var left := 0.0             ## RUSH only: seconds until too late
	var shelf := 0.0            ## seconds until someone else takes it off the board
	var done := false            ## the goal is met; it still has to be turned in
	var rep := 0                 ## standing earned with whoever holds the station
	var target := ""             ## SCAN and FETCH: the world it is about
	var target_name := ""
	var serial := 0              ## tells one cargo pod from another
	var progress := 0.0          ## SCAN: how much of it is taken, 0 to 1
	var bonus := ""              ## a rare find or a trade good paid on top, "" for neither
	var bonus_count := 0
	var tier := 0               ## the rank it asks for, in the career it belongs to
	var along := false          ## WAR: you flew with the fleet on its way, and are paid for it
	var gather := ""            ## WAR: where its ships are gathering, while they are

	## The extra pay in words, such as "STAR GEM" or "3 ORE".
	func extra() -> String:
		if bonus == "":
			return ""
		return bonus if Economy.loot_price(bonus) > 0 else "%d %s" % [bonus_count, bonus]

	## Hold space the goods paid out will need.
	func bonus_space() -> int:
		return 0 if bonus == "" or Economy.loot_price(bonus) > 0 else bonus_count

	func space() -> int:
		if kind == "HAUL" or kind == "RUSH":
			return size
		return 1 if kind == "FETCH" else 0

	func courier() -> bool:
		return kind == "HAUL" or kind == "RUSH" or kind == "ENVOY"

	## The station that pays: where the goods go, or whoever asked.
	func turn_in() -> String:
		return to if courier() else from

	## ENVOY: `band` is the power appealed to, `size` the one who asks.

	## The cargo pod of a retrieval job.
	func pod() -> String:
		return "site:%d" % serial

	func title() -> String:
		match kind:
			"ENVOY":
				return "APPEAL TO %s AT %s" % [target_name, place]
			"MINE":
				return "MINE %d %s" % [size, Economy.GOODS[good][0]]
			"CHART":
				return "CHART %s" % place
			"HUNT":
				var at := " AT %s" % place if gates > 0 else ""
				return ("HUNT %d PIRATES" % size if size > 0 else "HUNT PIRATES") + at
			"RUSH":
				return "RUSH %d %s TO %s" % [size, "MEDS" if good < 0 or good == 3 else Economy.GOODS[good][0], place]
			"SCAN":
				return "SCAN %s" % target_name
			"SHIPS":
				return "DESTROY %d %s SHIPS" % [SHIPS_WANTED, target_name]
			"CONVOY":
				return "WIN %d CONVOY FIGHTS VS %s" % [FIGHTS_WANTED, target_name]
			"STATION":
				return "WIN %d STATION FIGHTS VS %s" % [FIGHTS_WANTED, target_name]
			"WAR":
				return "FIGHT FOR %s AT %s%s" % [target_name, place, "" if gather == "" else ". GATHERS AT %s" % gather]
			"FETCH":
				return "RECOVER POD AT %s" % target_name
		return "HAUL %d %s TO %s" % [size, "CRATES" if good < 0 else Economy.GOODS[good][0], place]

	## The system where it is handed in.
	func pay_system() -> int:
		return posted if (kind == "HUNT" or kind == "MINE" or kind == "CHART") and posted >= 0 else system

	## The system it wants the ship in next.
	func where() -> int:
		return pay_system() if done or courier() else system


var credits := START_CREDITS
var cargo: Array[int] = _none()
var loot: Array[String] = []     ## rare finds, waiting to be sold
var finished: Array[Job] = []    ## jobs whose goal has just been met
## port -> [[world, name, seconds there], ...], nearest first: what jobs can point at
var targets := {}
var levels := {"HOLD": 0, "GUNS": 0, "SHIELDS": 0, "ENGINE": 0}
var stock := {}                 ## port -> Array[float]
var boards := {}                ## port -> Array[Job]
var jobs: Array[Job] = []       ## taken
var port := "kestrel"           ## where the ship was last docked
var hull := 100.0               ## the ship's state, kept so closing the app repairs nothing
var ammo := 6
var seen := {}                  ## port -> {"prices": Array, "at": seconds}
var clock := 0.0
var market: Market               ## every shelf in the galaxy; `stock` is the ones here
var galaxy_seed := 0             ## zero until the game gives it one
var star_seed := 0               ## which map of stars; likewise
var system := -1                 ## the star system you are in
var course := -1                 ## the system you have set a course for
var elsewhere := {}              ## system -> its market as you left it
var dens := {}                   ## system -> true once someone has told you of its den
var surveyed := {}               ## "system:world" -> true once you have read it for sites
var history := {}                ## the galaxy's doings, as History packs them
var war_zones := {}              ## system -> the fighting going on there (see WarZone)
const TANK := 50.0               ## light years of fuel the jump drive holds
const FUEL_PRICE := 2            ## credits for a light year of it
const RESCUE_PRICE := 200
var fuel := TANK
var last_settled := -1           ## where a pod or a rescue takes you
var wild := false                ## in a system with no stations
var scoopable := false           ## this sun gives fuel
var by_gate := false             ## the course goes on through a gate here
var next_gate := ""              ## which one
var picked := ""                 ## a place in this system chosen from the list
var bookmarks: Array = []       ## [system, landmark name or ""] kept on the star map
var scanned := {}               ## black hole id -> true once its readings are taken
var stripped := {}              ## "id:n" -> true once a black hole's wreck is picked clean
var visited := {}               ## star id -> true once you have been there
var goal_system := -1            ## the system of the place last chosen for the GPS
var goal_place := ""             ## and the place
var follow := -1                 ## the ship of yours the GPS is keeping up with
var wing_order := 1              ## what your wing does: 0 attack, 1 defend, 2 hold
var notes: Array[String] = []   ## things to tell the player
var charts := {}                  ## system -> {"best": [worlds], "done": [worlds]} once you have scanned it
var data: Array = []              ## survey data aboard: {"system", "what", "pay", "first"}
var firsts := {}                  ## system -> the name it is charted under, once you sold it first
var pilot := ""                   ## the name that goes on the charts
var career := {"FIGHT": 0, "TRADE": 0, "MINE": 0, "EXPLORE": 0}  ## what counts towards rank
var gear := {}                    ## career -> true once its gear is bought
var mined: Array[int] = _none()   ## of what is aboard, what you dug yourself
var bought: Array[int] = _none()  ## and what you paid for, and how much
var spent: Array[float] = []
var promotions: Array[String] = [] ## new titles, not yet told
var law := Law.new()
var yard := Shipyard.new()     ## the ships you own
var war := 0.0                  ## 1 where war fleets are, 0.5 where the owner is at war
var contracts: Array[Job] = []   ## what the war fleets are offering here
var trade: Trade
var outposts := {}                ## system -> [port]: the stations you have built
var hunted := {}                  ## culture -> how much of its shipping you have sunk lately
const HUNTED := 3.0               ## this much and they come after you
const FORGET := 1200.0            ## seconds until one ship is forgotten
var _saved_market := {}
var _spoil := SPOIL_EVERY
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	market = Market.new()
	spent.resize(Industry.COUNT)
	spent.fill(0.0)
	_stock_up()
	trade = Trade.new(seed_value)
	look()


static func _none() -> Array[int]:
	var out: Array[int] = []
	out.resize(Industry.COUNT)
	out.fill(0)
	return out


## Takes the shelves of a whole galaxy, as they were saved if this game has any.
func join(its_market: Market) -> void:
	market = its_market
	market.unpack(_saved_market)
	_shelves()
	# What you are carrying is still expected where you are taking it.
	for job in jobs:
		if job.courier() and job.good >= 0:
			market._expect(job.system, job.to, job.good, job.size)
	trade.look(self)


## What to call a place a ship is bound for.
static func place_name(place: String) -> String:
	if PORT_SHORT.has(place):
		return PORT_SHORT[place]
	return String(StarSystem.NAMES.get(place, place)).trim_suffix(" GATE").to_upper()


func _shelves() -> void:
	stock = {}
	for p in PORTS:
		stock[p] = market.shelf(system, p)


## The shelves and fresh job boards for the system you are in.
func _stock_up() -> void:
	_shelves()
	for p in PORTS:
		var board: Array[Job] = []
		boards[p] = board
		for i in BOARD_SIZE:
			board.append(_offer(p, i))


## The usual run from a place: the main outpost from the main station, else home to it.
static func other(p: String) -> String:
	return "picket" if p == "kestrel" else "kestrel"


## "kestrel" for a station with a hangar, "picket" for an outpost.
static func kind(p: String) -> String:
	return "picket" if StarSystem.outpost(p) else "kestrel"


## Stocks and boards for any place in this system that has none yet.
func open_ports() -> void:
	var done: Array = stock.keys()
	for p: String in done:
		if not PORTS.has(p):
			stock.erase(p)
			boards.erase(p)
	var missing := PORTS.filter(func(p: String) -> bool: return not boards.has(p))
	if not missing.is_empty():
		var kept := boards.duplicate()
		_stock_up()
		for p: String in kept:
			boards[p] = kept[p]
	else:
		_shelves()


# --- your company ---

## Your captains and works hand over what they have made.
func collect() -> int:
	var whole := int(market.earned)
	market.earned -= whole
	credits += whole
	return whole


## How many ships you may have: more with hangars on your stations.
func ships_most() -> int:
	var hangars := 0
	for id: int in outposts:
		var at := market.place(id, outposts[id][0].id)
		if at != null:
			hangars += at.modules.values().count(Industry.Module.HANGAR)
	return Industry.SHIPS_MOST + hangars * Industry.HANGAR_SHIPS


func buy_ship(job: int) -> String:
	var price := Industry.MINER_PRICE if job == Market.Job.MINER else Industry.TRADER_PRICE
	if market.own_ships().size() + market.own_builds().size() >= ships_most():
		return "%d SHIPS IS THE MOST." % ships_most()
	if credits < price:
		return "YOU CAN'T AFFORD THAT YET."
	credits -= price
	market.order_ship(system, port, job, true, Law.LAWGIVER)
	return ""


func has_outpost(at := -1) -> bool:
	return outposts.has(system if at < 0 else at)


## Why you can't put a station in a system, or "".
func cannot_build(at: int) -> String:
	if has_outpost(at):
		return "YOU HAVE ONE THERE."
	if outposts.size() >= Industry.STATIONS_MOST:
		return "%d STATIONS IS THE MOST." % Industry.STATIONS_MOST
	if credits < Industry.OUTPOST_PRICE:
		return "YOU CAN'T AFFORD THAT YET."
	return ""


## Founds a station at a spot of your choosing: [what it circles, how far out, where
## round it]. It is a building site until the goods are hauled in and the work done.
func found_station(where: int, spot: Array = []) -> String:
	var no := cannot_build(where)
	if no != "":
		return no
	credits -= Industry.OUTPOST_PRICE
	var port := {"id": "picket9", "name": "%s'S HOLD" % Industry.CAPTAINS[(where + outposts.size()) % Industry.CAPTAINS.size()],
		"hub": false, "den": false, "own": true}
	if not spot.is_empty():
		port["at"] = spot
	outposts[where] = [port]
	market.add_outpost(where, "picket9")
	market.add_site(where, "picket9", Market.site("station", Industry.STATION_NEEDS, Industry.STATION_TIME))
	return ""


## Why a module can't go on a cell of your station, or "".
func cannot_add(where: int, cell: Vector2i, type: int, works := -1) -> String:
	var at := market.place(where, "picket9")
	if at == null or not at.owned:
		return "NOT YOUR STATION."
	var taken := at.modules.keys()
	for what: Dictionary in at.sites:
		if what.has("cell"):
			taken.append(what.cell)
	if absi(cell.x) > Industry.GRID.x / 2 or absi(cell.y) > Industry.GRID.y / 2 or cell == Vector2i.ZERO or taken.has(cell):
		return "NO ROOM THERE."
	# Every piece snaps on to the core or to another piece.
	if not [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d: Vector2i) -> bool:
			return cell + d == Vector2i.ZERO or taken.has(cell + d)):
		return "IT HAS TO JOIN ON."
	if type == Industry.Module.FACTORY:
		if at.works.has(works) or at.sites.any(func(w: Dictionary) -> bool: return w.get("works", -1) == works):
			return "YOU HAVE ONE HERE."
	if credits < Industry.MODULES[type].price:
		return "YOU CAN'T AFFORD THAT YET."
	return ""


func add_module(where: int, cell: Vector2i, type: int, works := -1) -> String:
	var no := cannot_add(where, cell, type, works)
	if no != "":
		return no
	credits -= Industry.MODULES[type].price
	market.add_site(where, "picket9", Market.site("module", Industry.MODULE_NEEDS, Industry.MODULES[type].time,
		{"cell": cell, "type": type, "works": works}))
	return ""


## You sank one of their ships. True once they are coming for you.
func offend(culture: int) -> bool:
	hunted[culture] = hunted.get(culture, 0.0) + 1.0
	return hunted[culture] >= HUNTED - 0.5


func hunted_by(culture: int) -> bool:
	return hunted.get(culture, 0.0) >= HUNTED - 0.5


func ship_stats() -> Dictionary:
	var out := Shipyard.stats(yard.own, levels)
	if gear.has("FIGHT"):
		out.power *= Ranks.CANNON
	if gear.has("TRADE"):
		out.hold += Ranks.HOLD_EXTRA
	return out


# --- ranks ---

func rank(track: String) -> int:
	return Ranks.level(track, career[track])


## Counts towards a career's rank, and notes a new title when one is reached.
func earn(track: String, points: int) -> void:
	if points <= 0:
		return
	var was := rank(track)
	career[track] += points
	if rank(track) > was:
		promotions.append(Ranks.TITLES[track][rank(track)])


## Returns "" or why not.
func buy_gear(track: String) -> String:
	var item: Dictionary = Ranks.GEAR[track]
	if gear.has(track):
		return "ALREADY FITTED."
	if rank(track) < Ranks.GEAR_RANK:
		return "ONLY SOLD TO A %s." % Ranks.TITLES[track][Ranks.GEAR_RANK]
	if credits < item.price:
		return "YOU CAN'T AFFORD THAT YET."
	credits -= item.price
	gear[track] = true
	return ""


## A crate of your own digging has come aboard.
func dug(good: int, count := 1) -> void:
	mined[good] = mini(mined[good], cargo[good] - count) + count
	earn("MINE", GOODS[good][1] * count)
	check_mined()


## Mining jobs are ready while enough of what they ask for is aboard, dug by you.
func check_mined() -> void:
	for job in jobs:
		if job.kind != "MINE":
			continue
		var enough := mini(mined[job.good], cargo[job.good]) >= job.size
		if enough and not job.done:
			goal_met(job)
		elif not enough:
			job.done = false


## A system has been scanned, or a world in it looked at: charting jobs may be met.
func check_chart(at: int) -> void:
	var chart: Dictionary = charts.get(at, {})
	for job in jobs:
		if job.kind == "CHART" and not job.done and job.system == at and not chart.is_empty() \
				and (job.tier == 0 or chart.best.all(func(n: String) -> bool: return chart.done.has(n))):
			goal_met(job)


# --- prices and trading ---

func price(p: String, good: int) -> int:
	var scarcity := pow(USUAL / maxf(stock[p][good], 10.0), 0.8)
	return maxi(1, roundi(GOODS[good][1] * clampf(scarcity, 0.45, 2.2) * (1.0 + war * WAR_DEAR[good])))


func sell_price(p: String, good: int) -> int:
	var share := SELL_SHARE - (0.1 if law.distrusted(p) else 0.0)
	return maxi(1, floori(price(p, good) * share))


func hold() -> int:
	return ship_stats().hold


func used() -> int:
	var total := 0
	for n in cargo:
		total += n
	for job in jobs:
		total += job.space()
	return total


func cargo_value() -> int:
	var total := 0
	for i in cargo.size():
		total += cargo[i] * GOODS[i][1]
	for job in jobs:
		total += job.space() * 30
	for thing in loot:
		total += loot_price(thing)
	return total


## Buys up to a lot, one unit at a time so the price climbs. Returns how many.
func buy(good: int, amount := LOT) -> int:
	var got := 0
	_trim(good)
	while got < amount and used() < hold() and stock[port][good] >= 1.0:
		var cost := price(port, good)
		if credits < cost:
			break
		credits -= cost
		cargo[good] += 1
		bought[good] += 1
		spent[good] += cost
		stock[port][good] -= 1.0
		got += 1
	look()
	return got


func sell(good: int, amount := LOT) -> int:
	var sold := 0
	var profit := 0.0
	_trim(good)
	while sold < amount and cargo[good] > 0:
		stock[port][good] += 1.0
		var paid := sell_price(port, good)
		credits += paid
		# Only what you bought and sold dearer counts as trading.
		if bought[good] > 0:
			var cost := spent[good] / bought[good]
			profit += maxf(paid - cost, 0.0)
			bought[good] -= 1
			spent[good] -= cost
		cargo[good] -= 1
		sold += 1
	_trim(good)
	earn("TRADE", roundi(profit))
	check_mined()
	look()
	return sold


## Cargo can go without being sold: what was dug or bought cannot be more than is there.
func _trim(good: int) -> void:
	mined[good] = mini(mined[good], cargo[good])
	if bought[good] > cargo[good]:
		spent[good] *= float(cargo[good]) / bought[good]
		bought[good] = cargo[good]


## Remember what things cost here.
func look(p := "") -> void:
	var at: String = port if p == "" else p
	var list := []
	for i in GOODS.size():
		list.append(price(at, i))
	seen[at] = {"prices": list, "at": clock}


## Minutes since the other place's prices were seen, or -1 if never.
func age(p: String) -> int:
	return int((clock - seen[p]["at"]) / 60.0) if seen.has(p) else -1


## A rumour at the bar: where the biggest shortage is right now.
func rumour() -> Array:
	var away := other(port)
	var best := 0
	var gain := -INF
	for i in GOODS.size():
		var g: float = float(sell_price(away, i) - price(port, i)) / float(GOODS[i][1])
		if g > gain:
			gain = g
			best = i
	if not seen.has(away):
		seen[away] = {"prices": _none(), "at": clock}
	seen[away]["prices"][best] = price(away, best)
	seen[away]["at"] = clock
	return [best, price(away, best)]


# --- time ---

func tick(delta: float) -> void:
	collect()
	for culture: int in hunted.keys():
		hunted[culture] -= delta / FORGET
		if hunted[culture] <= 0.0:
			hunted.erase(culture)
	clock += delta
	yard.tick(self, delta)
	market.player_at = system
	market.listening = not wild and not trade.engaged and trade.mayday() == null
	market.tick(delta, system)
	if not wild:
		trade.tick(delta, self)
	market.pirates.wanted = {}
	for job in jobs:
		if job.kind == "HUNT" and not job.done:
			market.pirates.wanted[job.band] = true
	# Once a second, take down what is no longer so.
	var look_over := int(clock) != int(clock - delta)
	for p in PORTS:
		_fill(p)
		for n in BOARD_SIZE:
			var job: Job = boards[p][n]
			job.shelf -= delta
			if job.shelf <= 0.0 or (look_over and not _stands(job)):
				boards[p][n] = _offer(p, n)
	_spoil -= delta
	if _spoil <= 0.0:
		_spoil += SPOIL_EVERY
		if cargo[3] > 0:
			cargo[3] -= 1
			notes.append("A CRATE OF MEDICINE SPOILED")
	for job in jobs.duplicate():
		if job.kind == "RUSH" and not job.done:
			job.left -= delta
			if job.left <= 0.0:
				_abandon(job)
				notes.append("TOO LATE. RUSH JOB LOST")


## A hard knock or a hit on the hull breaks crystals.
func jolt() -> void:
	if cargo[4] > 0:
		cargo[4] -= 1
		notes.append("A CRYSTAL CRACKED")


# --- jobs ---

func _offer(p: String, slot: int) -> Job:
	var job := Job.new()
	job.from = p
	job.to = p
	job.system = system
	job.posted = system
	job.shelf = _rng.randf_range(70.0, 240.0)
	job.serial = _rng.randi() % 1000000
	job.kind = SLOTS[slot]
	job.rep = REPUTATION[job.kind]
	var found := true
	if RANKED.has(slot):
		var track: String = Ranks.JOBS[job.kind]
		# What you can take now, or the next thing to work towards.
		job.tier = clampi(rank(track) + _rng.randi_range(0, 1), 1, Ranks.TITLES[track].size() - 1)
	match job.kind:
		"HAUL", "RUSH":
			found = _find_shortage(job)
		"HUNT":
			found = _find_band(job)
		"MINE":
			found = _find_rocks(job)
		"CHART":
			found = _find_uncharted(job)
		"SCAN", "FETCH":
			# One of the few nearest worlds: further off pays more.
			var near: Array = targets.get(p, [["planet", "THE PLANET", 60.0], ["moon", "THE MOON", 90.0]])
			var pick: Array = near[_rng.randi() % mini(near.size(), 5)]
			job.target = pick[0]
			job.target_name = pick[1]
			var trip := minf(pick[2], 300.0)
			var base := _rng.randi_range(60, 100) if job.kind == "SCAN" else _rng.randi_range(90, 140)
			job.pay = base + roundi(trip * (0.4 if job.kind == "SCAN" else 0.55))
	if not found:
		# Nothing of the sort is going on: look again shortly.
		# With no map yet there is nothing to look at: fill it as soon as there is.
		var blind := market.atlas == null or system < 0
		return _gap(0.0 if blind else _rng.randf_range(20.0, 45.0))
	_add_bonus(job)
	if job.courier() or job.kind == "HUNT":
		job.pay = roundi(job.pay * (1.0 + job.tier * RANK_PAY))
	job.pay = roundi(job.pay * (1.0 + war * WAR_PAY) * (1.0 + job.gates * FAR_PAY))
	# A hub is where the money is.
	if p == HUB:
		job.pay = roundi(job.pay * 1.2)
	return job


func _gap(shelf: float) -> Job:
	var gap := Job.new()
	gap.kind = ""
	gap.system = system
	gap.posted = system
	gap.shelf = shelf
	return gap


## [system, gates] for the systems work here can lead to.
func _around() -> Array:
	if market.atlas == null or system < 0 or not market.systems.has(system):
		return [[system, 0]]
	# Not out to where settlers are still building: there is nowhere to dock there yet.
	return market._within(system).filter(func(row: Array) -> bool: return row[1] <= HAUL_REACH and market.systems.has(row[0]) and (row[1] == 0 or market.atlas.settled(row[0])))


func _port_name(at: int, id: String) -> String:
	if at == system:
		return PORT_SHORT.get(id, id.to_upper())
	for p: Dictionary in market.atlas.ports(at):
		if p.id == id:
			return p.name
	return id.to_upper()


## How many crates a port is short of something, with what is already on the way.
func _short(at: int, place: Market.Place, good: int) -> int:
	return int(place.want[good] - place.stock[good] - market._expected(at, place.id, good))


## What a station can send without going short itself.
func _spare(p: String, good: int) -> int:
	var at := market.place(system, p)
	return 0 if at == null else int(at.stock[good] - at.want[good] * 0.5)


## A haul for a port that really is short, with goods this station really has.
func _find_shortage(job: Job) -> bool:
	var taken := {}
	var lines: Array = boards.get(job.from, []) + jobs
	for other_job: Job in lines:
		if other_job.courier() and other_job.kind != "":
			taken["%d %s %d" % [other_job.system, other_job.to, other_job.good]] = true
	var rush := job.kind == "RUSH"
	var here: Array = []
	var far: Array = []
	for row: Array in _around():
		var sys: Market.Sys = market.systems.get(row[0])
		# Nobody answers under a hive, so nothing is sent there.
		if sys == null or (market.history != null and market.history.tharn.ruined(row[0])):
			continue
		for place: Market.Place in sys.places:
			if row[0] == system and place.id == job.from:
				continue
			for good in Industry.COUNT:
				if good == STIMS or place.make[good] > 0.0 or _spare(job.from, good) < SHORT_LEAST:
					continue
				var short := _short(row[0], place, good)
				if short < SHORT_LEAST or (rush and short < place.want[good] * RUSH_SHORT) \
						or taken.has("%d %s %d" % [row[0], place.id, good]):
					continue
				(here if row[0] == system else far).append([row[0], place.id, good, short, row[1]])
	# Most work stays in the system, and half of it on the usual run.
	var from: Array = here if not here.is_empty() and (far.is_empty() or _rng.randf() < 0.75) else far
	var usual := from.filter(func(row: Array) -> bool: return row[0] == system and row[1] == other(job.from))
	if not usual.is_empty() and _rng.randf() < 0.65:
		from = usual
	if from.is_empty():
		return false
	var pick: Array = from[_rng.randi() % from.size()]
	job.system = pick[0]
	job.to = pick[1]
	job.good = pick[2]
	job.gates = pick[4]
	var load := _rng.randi_range(2, 4) if rush else _rng.randi_range(3, 8)
	job.size = mini(mini(int(pick[3]), _spare(job.from, job.good)), load)
	job.place = _port_name(job.system, job.to)
	if rush:
		job.left = 420.0 + 240.0 * job.gates
		job.pay = 140 + job.size * _rng.randi_range(44, 64)
	else:
		job.pay = 65 + job.size * _rng.randi_range(22, 32)
	return true


## A price on a band that is out there now.
func _find_band(job: Job) -> bool:
	var listed := {}
	for other_job: Job in (boards.get(job.from, []) as Array) + jobs:
		if other_job.kind == "HUNT":
			listed[other_job.band] = true
	var found: Array = []
	for row: Array in _around():
		for band: Pirates.Band in market.pirates.here(row[0]):
			if not listed.has(band.id):
				found.append([band, row[1]])
	if found.is_empty():
		return false
	var pick: Array = found[0] if found[0][1] == 0 else found[_rng.randi() % found.size()]
	var band: Pirates.Band = pick[0]
	job.band = band.id
	job.gates = pick[1]
	job.system = band.at
	job.place = PORT_SHORT.get(job.from, "") if job.gates == 0 else market.atlas.star(band.at).title().to_upper()
	job.size = band.ships.size()
	job.pay = job.size * _rng.randi_range(75, 112)
	return true


## A miner's order, filled from the nearest belt or ring.
func _find_rocks(job: Job) -> bool:
	var atlas := market.atlas
	if atlas == null or system < 0:
		return false
	var seen := {system: 0}
	var queue := [system]
	while not queue.is_empty():
		var at: int = queue.pop_front()
		var field := "belt" if atlas.belt(at) > 0.0 else ""
		for p: Dictionary in atlas.layout(at) if field == "" else []:
			if p.has("ring"):
				field = "ring:%s" % p.name
				break
		if field != "":
			job.system = at
			job.target = field
			job.good = good_index("CRYSTALS" if _rng.randf() < 0.3 else "ORE")
			job.size = mini(4 + 2 * job.tier, 12)
			if GOODS[job.good][0] == "CRYSTALS":
				job.size = mini(3 + job.tier, 12)
			job.place = atlas.star(at).title().to_upper()
			job.pay = MINE_PAY + job.size * int(GOODS[job.good][1]) * 2
			job.pay = roundi(job.pay * (1.0 + 0.25 * job.tier))
			return true
		if seen[at] < 2:
			for next: int in atlas.gates(at):
				if not seen.has(next):
					seen[next] = seen[at] + 1
					queue.append(next)
	return false


## Somewhere nearby that nobody has settled and you have not scanned.
func _find_uncharted(job: Job) -> bool:
	var atlas := market.atlas
	if atlas == null or system < 0:
		return false
	var here := atlas.at(system)
	var open: Array = atlas.near(here, CHART_REACH).filter(func(id: int) -> bool:
		return (id != system and not atlas.settled(id) and not BlackHoles.is_hole(id) and not charts.has(id)
			and not jobs.any(func(j: Job) -> bool: return j.kind == "CHART" and j.system == id)))
	if open.is_empty():
		return false
	open.sort_custom(func(a: int, b: int) -> bool: return atlas.at(a).distance_squared_to(here) < atlas.at(b).distance_squared_to(here))
	var pick: int = open[_rng.randi() % mini(open.size(), 8)]
	job.system = pick
	job.target = "sun"
	job.place = atlas.star(pick).title().to_upper()
	job.pay = CHART_PAY + CHART_STEP * job.tier + roundi(atlas.distance(system, pick) * 4.0)
	return true


## Whether an offer on a board is still about something real.
func _stands(job: Job) -> bool:
	if job.courier():
		var at := market.place(job.system, job.to)
		return job.good >= 0 and at != null and _short(job.system, at, job.good) >= job.size and _spare(job.from, job.good) >= job.size
	if job.kind == "CHART":
		return not charts.has(job.system) and not market.atlas.settled(job.system)
	if job.kind == "HUNT":
		var band: Pirates.Band = market.pirates.bands.get(job.band)
		return band != null and band.at == job.system and band.ships.size() >= job.size
	return true


## Decides, as the job is posted, what it pays besides money.
func _add_bonus(job: Job) -> void:
	var roll := _rng.randf()
	var rare: float = LOOT_CHANCE[job.kind]
	if roll < rare:
		job.bonus = LOOT[_rng.randi() % LOOT.size()][0]
		job.bonus_count = 1
	elif roll < rare + GOODS_CHANCE:
		var good: int = SHOWN[_rng.randi() % (SHOWN.size() - 1)]
		job.bonus = GOODS[good][0]
		job.bonus_count = _rng.randi_range(2, 3)


static func good_index(name: String) -> int:
	for i in GOODS.size():
		if GOODS[i][0] == name:
			return i
	return -1


## Whether the hold can take the goods, once the job's own load is out of it.
func room_for(job: Job) -> bool:
	return job.bonus_space() == 0 or used() - job.space() + job.bonus_space() <= hold()


## Puts up fresh work wherever a board is not yet about this system: after loading,
## or on arriving somewhere. `about` is what jobs can point at.
func post_boards(about: Dictionary) -> void:
	targets = about
	for p in PORTS:
		var board: Array = boards[p]
		_fill(p)
		for n in BOARD_SIZE:
			var job: Job = board[n]
			var world := job.kind == "SCAN" or job.kind == "FETCH"
			var waiting := job.kind == "" and job.shelf <= 0.0
			if waiting or job.posted != system or (world and not _about(p, job)) or not _stands(job):
				board[n] = _offer(p, n)


## A board saved with fewer lines than there are now gets the rest.
func _fill(p: String) -> void:
	var board: Array = boards[p]
	while board.size() < BOARD_SIZE:
		board.append(_offer(p, board.size()))


func _about(p: String, job: Job) -> bool:
	return targets.get(p, []).any(func(t: Array) -> bool: return t[0] == job.target and t[1] == job.target_name)


## Returns "" or why not.
func take(slot: int) -> String:
	var job: Job = boards[port][slot]
	if law.distrusted(port):
		return "NOBODY HERE WILL HIRE YOU."
	if job.kind == "":
		return "NOTHING POSTED THERE YET."
	if locked(job):
		return "THEY WANT A %s." % Ranks.TITLES[Ranks.JOBS[job.kind]][job.tier]
	if used() + job.space() > hold():
		return "NOT ENOUGH ROOM IN THE HOLD."
	if not _stands(job):
		boards[port][slot] = _gap(_rng.randf_range(20.0, 45.0))
		return "SOMEONE ELSE TOOK IT."
	jobs.append(job)
	if job.courier():
		# The crates come off the shelf here, and nobody else is sent with more.
		market.place(system, job.from).stock[job.good] -= job.size
		market._expect(job.system, job.to, job.good, job.size)
	# The space on the board stays empty until someone posts something new.
	boards[port][slot] = _gap(_rng.randf_range(45.0, 110.0))
	check_mined()
	return ""


## Whether a job asks for a rank you do not have.
func locked(job: Job) -> bool:
	return job.tier > 0 and rank(Ranks.JOBS[job.kind]) < job.tier


## The job is off and whatever it carried never arrives.
func _abandon(job: Job) -> void:
	jobs.erase(job)
	if job.courier() and job.good >= 0:
		market._expect(job.system, job.to, job.good, -job.size)


## A war contract: the fleet at `star` wants a pilot on `power`'s side.
func contract(fleet_id: int, power: int, side: String, star: int, star_name: String, far: int) -> Job:
	var job := Job.new()
	job.kind = "WAR"
	job.from = port
	job.to = port
	job.serial = fleet_id
	job.size = power
	job.system = star
	job.place = star_name
	job.target = "front"
	job.target_name = side
	job.pay = FLEET_PAY + mini(far, 8) * 30
	job.rep = REPUTATION["WAR"]
	_add_bonus(job)
	return job


## An appeal to a power that stands aside, to be carried to its capital.
func appeal(asker: int, power: int, name: String, star: int, star_name: String, dock: String, pay: int) -> Job:
	var job := Job.new()
	job.kind = "ENVOY"
	job.from = port
	job.to = dock
	job.size = asker
	job.band = power
	job.serial = 900000 + power
	job.system = star
	job.posted = system
	job.place = star_name
	job.target_name = name
	job.pay = pay
	job.rep = REPUTATION["WAR"]
	return job


## A contract against one enemy: `employer` wants `foe`'s ships destroyed, or fights
## against them won. It is best done at `star`.
func war_work(kind: String, employer: int, foe: int, foe_name: String, star: int, star_name: String, place_in: String, far: int) -> Job:
	var job := Job.new()
	job.kind = kind
	job.from = port
	job.to = port
	job.band = employer
	job.good = foe
	job.serial = foe * 10 + WAR_KINDS.find(kind)
	job.size = SHIPS_WANTED if kind == "SHIPS" else FIGHTS_WANTED
	job.system = star
	job.place = star_name
	job.target = place_in
	job.target_name = foe_name
	job.pay = WAR_WORK_PAY[kind] + mini(far, 8) * 30
	job.rep = REPUTATION[kind]
	_add_bonus(job)
	return job


static func war_job(job: Job) -> bool:
	return WAR_KINDS.has(job.kind)


## The power that hires for a war contract.
static func employer(job: Job) -> int:
	return job.size if job.kind == "WAR" else job.band


## Signs up for a war contract. Returns "" or why not.
func enlist(job: Job) -> String:
	if law.distrusted(port):
		return "NOBODY HERE WILL HIRE YOU."
	if jobs.any(func(j: Job) -> bool: return j.kind == job.kind and j.serial == job.serial):
		return "YOU HAVE SIGNED UP FOR THAT FIGHT."
	contracts.erase(job)
	jobs.append(job)
	return ""


## A siege is won for `culture`. Only those under contract are paid.
func war_won(fleet_id: int, culture: int, foe: int) -> Array[String]:
	var news: Array[String] = []
	law.like(culture, REPUTATION["WAR"])
	law.like(foe, -6.0)
	for job in jobs.duplicate():
		if job.kind == "WAR" and job.serial == fleet_id:
			news.append_array(fleet_pays(job))
	return news


## A war contract is met: the fleet pays on the spot.
func fleet_pays(job: Job) -> Array[String]:
	jobs.erase(job)
	credits += job.pay
	var news: Array[String] = ["FLEET PAY: +%d CR" % job.pay]
	if loot_price(job.bonus) > 0:
		loot.append(job.bonus)
		news.append("RARE FIND: %s" % job.bonus)
	elif job.bonus != "" and used() + job.bonus_count <= hold():
		cargo[good_index(job.bonus)] += job.bonus_count
		news.append("SALVAGE: %d %s" % [job.bonus_count, job.bonus])
	return news


## One step on war contracts of a kind against `foe`. `winner` is the side the pilot
## fought for, or -1 where it does not matter. Returns what was paid out, by contract.
func war_progress(kind: String, foe: int, winner := -1) -> Array:
	var paid: Array = []
	for job in jobs.duplicate():
		if job.kind != kind or job.good != foe or (winner >= 0 and job.band != winner):
			continue
		job.size -= 1
		if job.size <= 0:
			paid.append([job, fleet_pays(job)])
	return paid


## Stripping a wreck: hull plate and guns, as much as there is room for.
func salvage(size: int) -> String:
	var good := good_index("HULL PARTS" if size == 1 else "WEAPONS")
	var count := mini(3 if size == 1 else 4, hold() - used())
	if count <= 0:
		return ""
	cargo[good] += count
	return "SALVAGED %d %s" % [count, GOODS[good][0]]


## Takes what a site in the wild holds, and says what that was. "" leaves it there for
## another visit, with no room in the hold for any of it.
func search(kind: String, number: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var room := hold() - used()
	match kind:
		"RUIN":
			var find: String = LOOT[rng.randi() % LOOT.size()][0]
			loot.append(find)
			return "%s IN THE RUINS" % find
		"ORE":
			var good := good_index("CRYSTALS" if rng.randf() < 0.3 else "ORE")
			var count := mini(rng.randi_range(5, 8), room)
			if count <= 0:
				return ""
			cargo[good] += count
			dug(good, count)
			return "MINED %d %s" % [count, GOODS[good][0]]
		"HIDEOUT":
			var money := rng.randi_range(8, 30) * 10
			var good := good_index(["WEAPONS", "ELECTRONICS", "STIMS"][rng.randi() % 3])
			var count := mini(rng.randi_range(2, 4), maxi(room, 0))
			credits += money
			cargo[good] += count
			return "TOOK %d CR%s" % [money, "" if count == 0 else " AND %d %s" % [count, GOODS[good][0]]]
	var found := salvage(1 + rng.randi() % 2)
	if rng.randf() < 0.5:
		var find: String = LOOT[rng.randi() % LOOT.size()][0]
		loot.append(find)
		found = "%s%s" % [find, "" if found == "" else ". " + found]
	return found


## Contracts whose fleets have gone, or been fought over, are off.
func drop_contracts(live: Array, at_war := Callable()) -> void:
	for job in jobs.duplicate():
		if job.kind == "WAR" and not live.has(job.serial):
			jobs.erase(job)
			notes.append("THE BATTLE AT %s IS OVER. CONTRACT ENDED" % job.place)
		elif job.kind != "WAR" and war_job(job) and at_war.is_valid() and not at_war.call(job.band, job.good):
			jobs.erase(job)
			notes.append("PEACE WITH %s. CONTRACT ENDED" % job.target_name)


## One pirate destroyed. Returns the money earned: salvage only, the job pays when
## it is turned in.
func killed(band := -1, number := 0) -> int:
	credits += KILL_PAY
	market.pirates.kill(band, number, market.clock)
	for job in jobs:
		if job.kind == "HUNT" and not job.done and (job.band < 0 or (job.band == band and job.system == system)):
			job.size -= 1
			if job.size <= 0:
				goal_met(job)
			break
	return KILL_PAY


func goal_met(job: Job) -> void:
	job.done = true
	finished.append(job)


## Where this job wants the ship next: a station, a world or a cargo pod.
func heading(job: Job) -> String:
	if job.done or job.courier():
		return job.turn_in()
	match job.kind:
		"MINE", "CHART", "SCAN", "WAR", "SHIPS", "CONVOY", "STATION":
			return job.target
		"FETCH":
			return job.pod()
	return other(job.from)


func can_complete(job: Job) -> bool:
	return job.pay_system() == system and port == job.turn_in() and (job.done or job.courier())


## Hands the job in at the station you are parked at. Returns what you got.
func complete(job: Job) -> Array[String]:
	var news: Array[String] = []
	if not jobs.has(job) or not can_complete(job) or not room_for(job):
		return news
	jobs.erase(job)
	credits += job.pay
	if job.courier() and job.kind != "ENVOY":
		earn("TRADE", job.pay)
	if job.kind == "MINE":
		cargo[job.good] -= job.size
		mined[job.good] -= job.size
		stock[port][job.good] += job.size
		_trim(job.good)
	if job.courier() and job.good >= 0:
		var at := market.place(job.system, job.to)
		if at != null:
			at.stock[job.good] += job.size
		market._expect(job.system, job.to, job.good, -job.size)
	var owner: int = Law.OWNERS.get(port, Law.LAWGIVER)
	law.like(owner, job.rep)
	news.append("JOB DONE: +%d CR" % job.pay)
	news.append("%s REPUTATION +%d" % [Faction.NAMES[owner].to_upper(), job.rep])
	if loot_price(job.bonus) > 0:
		loot.append(job.bonus)
		news.append("RARE FIND: %s" % job.bonus)
	elif job.bonus != "":
		# The goods come off the shelf here, as far as it has them.
		var good := good_index(job.bonus)
		cargo[good] += job.bonus_count
		stock[port][good] = maxf(stock[port][good] - job.bonus_count, 0.0)
		news.append("IN YOUR HOLD: %s" % job.extra())
	return news


static func loot_price(thing: String) -> int:
	if thing == Tharn.RELIC:
		return Tharn.RELIC_PRICE
	if thing == Tharn.SURVIVOR:
		return Tharn.SURVIVOR_PAY
	if thing.ends_with(" DATA"):
		return BlackHoles.worth(thing.trim_suffix(" DATA"))
	if thing.ends_with(" SURVEY"):
		for kind: String in Wild.LANDMARKS:
			if thing.ends_with(" %s SURVEY" % kind):
				return Wild.LANDMARKS[kind]
	for row: Array in LOOT:
		if row[0] == thing:
			return row[1]
	return 0


func sell_loot(i: int) -> int:
	if i < 0 or i >= loot.size():
		return 0
	var paid := loot_price(loot[i])
	credits += paid
	if loot[i].ends_with(" DATA") or loot[i].ends_with(" SURVEY"):
		earn("EXPLORE", paid)
	loot.remove_at(i)
	return paid


func data_value() -> int:
	var total := 0
	for row: Dictionary in data:
		total += int(row.pay)
	return total


## Hands the survey data over. Returns what it paid.
func sell_data() -> int:
	var paid := data_value()
	credits += paid
	earn("EXPLORE", paid)
	for row: Dictionary in data:
		if row.first:
			firsts[row.system] = pilot
	data.clear()
	return paid


## Arriving somewhere. Nothing is paid until you turn a job in.
func arrive(at: String) -> Array[String]:
	port = at
	var news: Array[String] = []
	for job in jobs:
		if job.courier() and job.to == at and job.system == system:
			job.done = true          ## a rush job that is here in time stays in time
	if jobs.any(can_complete):
		news.append("JOB READY TO HAND IN.")
		news.append("OPEN THE JOB BOARD.")
	if StarSystem.hangar(at) and cargo[5] > 0 and not gear.has("TRADE") and _rng.randf() < SCAN_CHANCE:
		var fine := mini(credits, cargo[5] * FINE_PER_UNIT)
		news.push_front("SCANNED! STIMS SEIZED, FINE %d" % fine)
		credits -= fine
		cargo[5] = 0
	look()
	return news


# --- the ship ---

## What the next step of an upgrade costs, or 0 at the top.
func cost(part: String) -> int:
	var level: int = levels[part]
	var price: int = COSTS[part][level] if level < COSTS[part].size() else 0
	# An equipment dock fits things cheaper than anyone.
	return roundi(price * Industry.DOCK_PRICE) if port == "kestrel_dock" else price


func upgrade(part: String) -> bool:
	var c := cost(part)
	if c == 0 or credits < c:
		return false
	credits -= c
	levels[part] += 1
	return true


func repair_cost(hull: float, missiles_short: int) -> int:
	var cost := (100.0 - hull) * REPAIR_PER_POINT + missiles_short * MISSILE_PRICE
	return ceili(cost * (1.5 if law.distrusted(port) else 1.0))


func fuel_cost() -> int:
	return ceili((TANK - fuel) * FUEL_PRICE)


## Where the nose should go if nothing else is asked for.
func usual_course() -> String:
	if picked != "":
		return picked
	if wild:
		if BlackHoles.is_hole(system):
			return "sun"
		return "sun" if scoopable and fuel < TANK - 1.0 else "planet"
	if by_gate:
		return next_gate
	for job in jobs:
		if job.where() != system or (job.kind == "HUNT" and not job.done):
			continue
		var to := heading(job)
		if to != port:
			return to
	return other(port)


## The system the GPS leads to, or -1 if it has been sent nowhere in particular.
func gps_system() -> int:
	return goal_system if goal_system >= 0 else course


## What the GPS leads to among the places here; "" while it wants a jump by drive.
func gps_here() -> String:
	if course >= 0 and not by_gate and picked == "":
		return ""
	return usual_course()


## Whether the GPS was sent where this job wants the ship.
func gps_on(job: Job) -> bool:
	return goal_system == job.where() and goal_place == heading(job)


## Pays what it can. The mechanic never leaves a pilot stuck.
func pay(amount: int) -> int:
	var paid := mini(amount, credits)
	credits -= paid
	return paid


## The ship is gone: the cargo, the rare finds and the jobs that were aboard go with
## it, and insurance takes its cut.
func lose_ship() -> void:
	cargo.fill(0)
	loot.clear()
	# What was never handed in can be gathered again.
	for row: Dictionary in data:
		charts.erase(row.system)
	data.clear()
	_drop_loaded()
	credits -= credits / 10


## A pod still out there can be picked up again; anything in the hold is gone.
func _drop_loaded() -> void:
	for job in jobs.duplicate():
		if job.courier() or (job.kind == "FETCH" and job.done):
			_abandon(job)


## Pays the bounty. A pilot who is short gives up all they have, cargo too.
func settle_fine() -> int:
	var short := law.fine > credits
	var paid := pay(law.fine)
	law.fine = 0
	if short:
		cargo.fill(0)
		loot.clear()
		_drop_loaded()
	return paid


# --- other systems ---

## Gives the game its place in the galaxy: a new pilot, or a save from before there was one.
func settle_in(id: int) -> void:
	system = id
	yard.settle_in(id)
	visited[id] = true
	var all: Array = jobs.duplicate()
	for p in PORTS:
		all.append_array(boards[p])
	for job: Job in all:
		if job.posted < 0 and not war_job(job):
			job.posted = id
		if job.system < 0:
			job.system = id
			job.place = PORT_SHORT.get(job.to, "")


## This system's market as plain values, for putting away.
func _pack() -> Dictionary:
	var lines := {}
	# The names in PORTS may already be the next system's: go by what is on the shelves.
	for p in boards:
		lines[p] = boards[p].map(func(j: Job) -> Array: return _row(j) + [j.shelf])
	var cfg := ConfigFile.new()
	trade.save_to(cfg)
	var haulers := {}
	for key in cfg.get_section_keys("trade"):
		haulers[key] = cfg.get_value("trade", key)
	return {"seen": seen.duplicate(true), "boards": lines, "trade": haulers}


static func _row(j: Job) -> Array:
	return [j.kind, j.from, j.to, j.size, j.pay, j.left, j.system, j.place,
		j.done, j.rep, j.target, j.target_name, j.serial, j.progress,
		j.bonus, j.bonus_count, j.good, j.band, j.posted, j.gates, j.tier, j.along, j.gather]


## Rows from older saves stop after the pay and time, or the system and place.
static func _job(row: Array) -> Job:
	var job := Job.new()
	job.kind = row[0]
	job.from = row[1]
	job.to = row[2]
	job.size = row[3]
	job.pay = row[4]
	job.left = row[5]
	if row.size() > 7:
		job.system = row[6]
		job.place = row[7]
	job.rep = REPUTATION.get(job.kind, 0)
	if row.size() > 22:
		job.along = row[21]
		job.gather = row[22]
	if row.size() > 13:
		job.done = row[8]
		job.rep = row[9]
		job.target = row[10]
		job.target_name = row[11]
		job.serial = row[12]
		job.progress = row[13]
	# A board row carries its shelf time after these.
	if row.size() > 15:
		job.bonus = row[14]
		job.bonus_count = row[15]
	if row.size() > 19:
		job.good = row[16]
		job.band = row[17]
		job.posted = row[18]
		job.gates = row[19]
	else:
		job.posted = job.system
	if row.size() > 20 and row[20] is int:
		job.tier = row[20]
	return job


## Goes to another system: this one's market is kept, that one's found as it was left.
## Names and owners must already be those of the new system.
func travel(to: int) -> void:
	market.move_wing(system, to)
	if market.forget(system):
		elsewhere.erase(system)
	else:
		elsewhere[system] = _pack()
	system = to
	visited[to] = true
	seen = {}
	boards = {}
	if not PORTS.has(port):
		port = "kestrel"
	_stock_up()
	trade = Trade.new(hash("%d run %d" % [galaxy_seed, to]))
	if elsewhere.has(to):
		var kept: Dictionary = elsewhere[to]
		for p in PORTS:
			# A board kept by an older version had three lines: post a new one.
			if not kept.boards.has(p) or kept.boards[p].size() != BOARD_SIZE:
				continue
			for n in BOARD_SIZE:
				var row: Array = kept.boards[p][n]
				var job := _job(row)
				job.shelf = row[-1]
				boards[p][n] = job
		seen = _full(kept.seen)
		var cfg := ConfigFile.new()
		for key in kept.trade:
			cfg.set_value("trade", key, kept.trade[key])
		trade.load_from(cfg)


# --- saving ---

func save(path := SAVE_PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ship", "credits", credits)
	cfg.set_value("ship", "cargo", cargo)
	cfg.set_value("ship", "levels", levels)
	cfg.set_value("ship", "port", port)
	cfg.set_value("ship", "hull", hull)
	cfg.set_value("ship", "ammo", ammo)
	cfg.set_value("ship", "fuel", fuel)
	cfg.set_value("ship", "last_settled", last_settled)
	cfg.set_value("world", "clock", clock)
	cfg.set_value("world", "market", market.pack())
	cfg.set_value("world", "outposts", outposts)
	cfg.set_value("world", "hunted", hunted)
	cfg.set_value("world", "seen", seen)
	cfg.set_value("ship", "jobs", jobs.map(_row))
	cfg.set_value("ship", "loot", loot)
	law.save_to(cfg)
	yard.save_to(cfg)
	cfg.set_value("galaxy", "seed", galaxy_seed)
	cfg.set_value("galaxy", "stars", star_seed)
	cfg.set_value("galaxy", "shape", SHAPE)
	cfg.set_value("galaxy", "dens", dens)
	cfg.set_value("galaxy", "history", history)
	cfg.set_value("galaxy", "war_zones", war_zones)
	cfg.set_value("galaxy", "system", system)
	cfg.set_value("galaxy", "course", course)
	cfg.set_value("galaxy", "goal_system", goal_system)
	cfg.set_value("galaxy", "bookmarks", bookmarks)
	cfg.set_value("galaxy", "scanned", scanned)
	cfg.set_value("galaxy", "stripped", stripped)
	cfg.set_value("galaxy", "surveyed", surveyed)
	cfg.set_value("galaxy", "visited", visited)
	cfg.set_value("galaxy", "charts", charts)
	cfg.set_value("galaxy", "firsts", firsts)
	cfg.set_value("ship", "data", data)
	cfg.set_value("ship", "pilot", pilot)
	cfg.set_value("ship", "career", career)
	cfg.set_value("ship", "gear", gear)
	cfg.set_value("ship", "mined", mined)
	cfg.set_value("ship", "bought", bought)
	cfg.set_value("ship", "spent", spent)
	cfg.set_value("galaxy", "goal_place", goal_place)
	cfg.set_value("galaxy", "follow", follow)
	cfg.set_value("ship", "wing_order", wing_order)
	cfg.set_value("galaxy", "elsewhere", elsewhere)
	trade.save_to(cfg)
	cfg.save(path)


func load_save(path := SAVE_PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	credits = cfg.get_value("ship", "credits", START_CREDITS)
	# Older saves knew fewer goods.
	cargo = _none()
	var carried: Array = cfg.get_value("ship", "cargo", [])
	for i in mini(carried.size(), cargo.size()):
		cargo[i] = carried[i]
	levels.merge(cfg.get_value("ship", "levels", {}), true)
	port = cfg.get_value("ship", "port", "kestrel")
	hull = cfg.get_value("ship", "hull", 100.0)
	ammo = cfg.get_value("ship", "ammo", 6)
	fuel = cfg.get_value("ship", "fuel", TANK)
	last_settled = cfg.get_value("ship", "last_settled", -1)
	clock = cfg.get_value("world", "clock", 0.0)
	seen = _full(cfg.get_value("world", "seen", seen))
	law.load_from(cfg)
	yard.load_from(cfg)
	galaxy_seed = cfg.get_value("galaxy", "seed", galaxy_seed)
	# Before 0.58 each game had stars of its own; such a save keeps them.
	star_seed = cfg.get_value("galaxy", "stars", galaxy_seed)
	system = cfg.get_value("galaxy", "system", system)
	course = cfg.get_value("galaxy", "course", -1)
	goal_system = cfg.get_value("galaxy", "goal_system", -1)
	bookmarks = cfg.get_value("galaxy", "bookmarks", [])
	scanned = cfg.get_value("galaxy", "scanned", {})
	stripped = cfg.get_value("galaxy", "stripped", {})
	surveyed = cfg.get_value("galaxy", "surveyed", {})
	visited = cfg.get_value("galaxy", "visited", {})
	charts = cfg.get_value("galaxy", "charts", {})
	firsts = cfg.get_value("galaxy", "firsts", {})
	data = cfg.get_value("ship", "data", [])
	pilot = cfg.get_value("ship", "pilot", "")
	career.merge(cfg.get_value("ship", "career", {}), true)
	gear = cfg.get_value("ship", "gear", {})
	var dug_saved: Array = cfg.get_value("ship", "mined", [])
	var bought_saved: Array = cfg.get_value("ship", "bought", [])
	var spent_saved: Array = cfg.get_value("ship", "spent", [])
	for i in mini(dug_saved.size(), mined.size()):
		mined[i] = dug_saved[i]
	for i in mini(bought_saved.size(), bought.size()):
		bought[i] = bought_saved[i]
	for i in mini(spent_saved.size(), spent.size()):
		spent[i] = spent_saved[i]
	# A save from before this was kept: you have at least been where you are.
	if system >= 0:
		visited[system] = true
	goal_place = cfg.get_value("galaxy", "goal_place", "")
	follow = cfg.get_value("galaxy", "follow", -1)
	wing_order = cfg.get_value("ship", "wing_order", 1)
	elsewhere = cfg.get_value("galaxy", "elsewhere", {})
	trade.load_from(cfg)
	_saved_market = cfg.get_value("world", "market", {})
	outposts = cfg.get_value("world", "outposts", {})
	hunted = cfg.get_value("world", "hunted", {})
	market.unpack(_saved_market)
	_shelves()
	jobs.clear()
	for row: Array in cfg.get_value("ship", "jobs", []):
		var job := _job(row)
		if row.size() <= 7:
			job.system = system
			job.place = PORT_SHORT[job.to]
		jobs.append(job)
	loot.assign(cfg.get_value("ship", "loot", []))
	dens = cfg.get_value("galaxy", "dens", {})
	history = cfg.get_value("galaxy", "history", {})
	war_zones = cfg.get_value("galaxy", "war_zones", {})
	if galaxy_seed != 0 and cfg.get_value("galaxy", "shape", 1) != SHAPE:
		_move_house()
	return true


## The galaxy has been laid out anew: keep the pilot and the ship, start again at home.
func _move_house() -> void:
	yard.move_house()
	bookmarks = []
	scanned = {}
	stripped = {}
	surveyed = {}
	visited = {}
	system = -1
	star_seed = 0
	course = -1
	last_settled = -1
	elsewhere = {}
	dens = {}
	history = {}
	war_zones = {}
	seen = {}
	port = "kestrel"
	_saved_market = {}
	outposts = {}
	hunted = {}
	market = Market.new()
	stock = {}
	boards = {}
	jobs.clear()
	_stock_up()
	trade = Trade.new(galaxy_seed)


## Prices remembered from before there were so many goods are filled out with unknowns.
static func _full(prices: Dictionary) -> Dictionary:
	for p in prices:
		var list: Array = prices[p].prices
		while list.size() < Industry.COUNT:
			list.append(0)
	return prices
