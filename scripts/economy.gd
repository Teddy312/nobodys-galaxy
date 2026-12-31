## Money, cargo, market prices, jobs and upgrades.
## No scene or input code here, so it can be tested and balanced alone.
class_name Economy
extends RefCounted

const SAVE_PATH := "user://save.cfg"
const SHAPE := 2                 ## raised when the galaxy is laid out anew
## The places you can dock at in the system you are in, and their names.
static var PORTS: Array = ["kestrel", "picket"]
static var HUB := ""             ## the port that is a great hub, if this system has one
static var PORT_NAMES := {"kestrel": "KESTREL STATION", "picket": "PICKET ROCK"}
static var PORT_SHORT := {"kestrel": "KESTREL", "picket": "PICKET"}

## name, base price. MEDICINE spoils, CRYSTALS break, STIMS are illegal at Kestrel.
const GOODS := [["FOOD", 18], ["ORE", 14], ["MACHINES", 55], ["MEDICINE", 50], ["CRYSTALS", 60], ["STIMS", 70]]
## How much each place usually holds. Much stock means cheap, little means dear.
const HOME_NATURAL := {
	"kestrel": [110, 46, 104, 94, 50, 45],
	"picket": [50, 122, 50, 54, 99, 94],
}
const USUAL := 72.0
const RECOVER := 140.0          ## seconds for stock to drift most of the way back
const SHOCK_EVERY := 40.0       ## other traders empty or fill a shelf this often
const SELL_SHARE := 0.92
const SHORT_LASTS := 420.0       ## seconds a lost load is felt
const LOT := 4                  ## units moved by one tap

const SPOIL_EVERY := 45.0
const SCAN_CHANCE := 0.3
const FINE_PER_UNIT := 40

## War makes things dear: how much each good rises where the fleets are.
const WAR_DEAR := [0.4, 0.35, 0.3, 0.6, 0.0, 0.25]
const WAR_PAY := 0.4             ## and how much more work pays there
const FLEET_PAY := 550           ## for winning a skirmish under contract
const VOLUNTEER_PAY := 220       ## and without one

const START_CREDITS := 250
const MAX_JOBS := 3
## What each line of a job board is for, so there is always some of every sort.
const SLOTS := ["HAUL", "HAUL", "HAUL", "RUSH", "HUNT", "HUNT", "HUNT", "SCAN", "SCAN", "SCAN", "FETCH", "FETCH", "FETCH"]
const BOARD_SIZE := 13
## The sorts of work, in the order the board lists them.
const TYPES := [["COURIER", ["HAUL", "RUSH"]], ["HUNTING", ["HUNT"]], ["SCANNING", ["SCAN"]], ["RETRIEVAL", ["FETCH"]], ["FLEET", ["WAR"]]]
const REPUTATION := {"WAR": 8, "HAUL": 3, "RUSH": 5, "HUNT": 6, "SCAN": 4, "FETCH": 5}
const LOOT_CHANCE := {"WAR": 0.3, "HAUL": 0.06, "RUSH": 0.1, "HUNT": 0.15, "SCAN": 0.1, "FETCH": 0.2}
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
		return kind == "HAUL" or kind == "RUSH"

	## The station that pays: where the goods go, or whoever asked.
	func turn_in() -> String:
		return to if courier() else from

	## The cargo pod of a retrieval job.
	func pod() -> String:
		return "site:%d" % serial

	func title() -> String:
		match kind:
			"HUNT":
				return "HUNT %d PIRATES" % size if size > 0 else "HUNT PIRATES"
			"RUSH":
				return "RUSH %d MEDS TO %s" % [size, place]
			"SCAN":
				return "SCAN %s" % target_name
			"WAR":
				return "FIGHT FOR %s AT %s" % [target_name, place]
			"FETCH":
				return "RECOVER POD AT %s" % target_name
		return "HAUL %d CRATES TO %s" % [size, place]


var credits := START_CREDITS
var cargo: Array[int] = [0, 0, 0, 0, 0, 0]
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
var natural := HOME_NATURAL.duplicate(true)  ## what the places here normally hold
var galaxy_seed := 0             ## zero until the game gives it one
var system := -1                 ## the star system you are in
var course := -1                 ## the system you have set a course for
var elsewhere := {}              ## system -> its market as you left it
var dens := {}                   ## system -> true once someone has told you of its den
var history := {}                ## the galaxy's doings, as History packs them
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
var goal_system := -1            ## the system of the place last chosen for the GPS
var goal_place := ""             ## and the place
var notes: Array[String] = []   ## things to tell the player
var law := Law.new()
var war := 0.0                  ## 1 where war fleets are, 0.5 where the owner is at war
var contracts: Array[Job] = []   ## what the war fleets are offering here
var trade: Trade
var short := {}                 ## port -> Array[float], shelves left bare by lost cargo

var _shock := SHOCK_EVERY
var _spoil := SPOIL_EVERY
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	_stock_up()
	trade = Trade.new(seed_value)
	look()


## Fresh shelves, job boards and haulers for the system you are in.
func _stock_up() -> void:
	for p in PORTS:
		if not natural.has(p):
			natural[p] = HOME_NATURAL[kind(p)].duplicate()
		var shelf: Array[float] = []
		for n in natural[p]:
			shelf.append(float(n))
		stock[p] = shelf
		var board: Array[Job] = []
		for i in BOARD_SIZE:
			board.append(_offer(p, i))
		boards[p] = board
		var none: Array[float] = []
		none.resize(GOODS.size())
		none.fill(0.0)
		short[p] = none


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
			short.erase(p)
	var missing := PORTS.filter(func(p: String) -> bool: return not boards.has(p))
	if not missing.is_empty():
		var kept := {"stock": stock.duplicate(true), "short": short.duplicate(true), "boards": boards.duplicate()}
		_stock_up()
		for p: String in kept.boards:
			stock[p] = kept.stock[p]
			short[p] = kept.short[p]
			boards[p] = kept.boards[p]


# --- prices and trading ---

func price(p: String, good: int) -> int:
	var scarcity := pow(USUAL / maxf(stock[p][good], 10.0), 0.8)
	return maxi(1, roundi(GOODS[good][1] * clampf(scarcity, 0.45, 2.2) * (1.0 + war * WAR_DEAR[good])))


func sell_price(p: String, good: int) -> int:
	var share := SELL_SHARE - (0.1 if law.distrusted(p) else 0.0)
	return maxi(1, floori(price(p, good) * share))


func hold() -> int:
	return HOLD_SIZE[levels["HOLD"]]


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
	while got < amount and used() < hold() and stock[port][good] >= 1.0:
		var cost := price(port, good)
		if credits < cost:
			break
		credits -= cost
		cargo[good] += 1
		stock[port][good] -= 1.0
		got += 1
	look()
	return got


func sell(good: int, amount := LOT) -> int:
	var sold := 0
	while sold < amount and cargo[good] > 0:
		stock[port][good] += 1.0
		credits += sell_price(port, good)
		cargo[good] -= 1
		sold += 1
	look()
	return sold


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
		seen[away] = {"prices": [0, 0, 0, 0, 0, 0], "at": clock}
	seen[away]["prices"][best] = price(away, best)
	seen[away]["at"] = clock
	return [best, price(away, best)]


# --- time ---

func tick(delta: float) -> void:
	clock += delta
	for p in PORTS:
		for i in GOODS.size():
			var usual := maxf(natural[p][i] - short[p][i], 10.0)
			stock[p][i] += (usual - stock[p][i]) * minf(delta / RECOVER, 1.0)
			short[p][i] *= exp(-delta / SHORT_LASTS)
	if not wild:
		trade.tick(delta, self)
	_shock -= delta
	if _shock <= 0.0:
		_shock += SHOCK_EVERY
		var p: String = PORTS[_rng.randi() % PORTS.size()]
		var i := _rng.randi() % GOODS.size()
		stock[p][i] = clampf(stock[p][i] + _rng.randf_range(-40.0, 40.0), 8.0, 190.0)
	for p in PORTS:
		for n in BOARD_SIZE:
			var job: Job = boards[p][n]
			job.shelf -= delta
			if job.shelf <= 0.0:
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
				jobs.erase(job)
				notes.append("TOO LATE. RUSH JOB LOST")


## A hard knock or a hit on the hull breaks crystals.
func jolt() -> void:
	if cargo[4] > 0:
		cargo[4] -= 1
		notes.append("A CRYSTAL CRACKED")


## A load that was counted on never came.
func go_short(p: String, good: int, amount: int) -> void:
	stock[p][good] = maxf(stock[p][good] - amount, 8.0)
	short[p][good] += Trade.SHORTAGE


# --- jobs ---

func _offer(p: String, slot: int) -> Job:
	var job := Job.new()
	job.from = p
	var away := PORTS.filter(func(q: String) -> bool: return q != p)
	job.to = away[_rng.randi() % away.size()]
	# Most work still runs between the main station and its outpost.
	if _rng.randf() < 0.4 and p != other(p):
		job.to = other(p)
	job.system = system
	job.place = PORT_SHORT[job.to]
	job.shelf = _rng.randf_range(70.0, 240.0)
	job.serial = _rng.randi() % 1000000
	job.kind = SLOTS[slot]
	job.rep = REPUTATION[job.kind]
	match job.kind:
		"HAUL":
			job.size = _rng.randi_range(3, 8)
			job.pay = 40 + job.size * _rng.randi_range(14, 21)
		"RUSH":
			job.size = _rng.randi_range(2, 4)
			job.left = 420.0
			job.pay = 105 + job.size * _rng.randi_range(32, 46)
		"HUNT":
			job.size = _rng.randi_range(2, 4)
			job.pay = job.size * _rng.randi_range(75, 112)
		"SCAN", "FETCH":
			# One of the few nearest worlds: further off pays more.
			var near: Array = targets.get(p, [["planet", "THE PLANET", 60.0], ["moon", "THE MOON", 90.0]])
			var pick: Array = near[_rng.randi() % mini(near.size(), 5)]
			job.target = pick[0]
			job.target_name = pick[1]
			var trip := minf(pick[2], 300.0)
			var base := _rng.randi_range(60, 100) if job.kind == "SCAN" else _rng.randi_range(90, 140)
			job.pay = base + roundi(trip * (0.4 if job.kind == "SCAN" else 0.55))
	_add_bonus(job)
	job.pay = roundi(job.pay * (1.0 + war * WAR_PAY))
	# A hub is where the money is.
	if p == HUB:
		job.pay = roundi(job.pay * 1.2)
	return job


## Decides, as the job is posted, what it pays besides money.
func _add_bonus(job: Job) -> void:
	var roll := _rng.randf()
	var rare: float = LOOT_CHANCE[job.kind]
	if roll < rare:
		job.bonus = LOOT[_rng.randi() % LOOT.size()][0]
		job.bonus_count = 1
	elif roll < rare + GOODS_CHANCE:
		var good := _rng.randi() % STIMS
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
		for n in BOARD_SIZE:
			var job: Job = board[n]
			var world := job.kind == "SCAN" or job.kind == "FETCH"
			if job.system != system or (world and not _about(p, job)):
				board[n] = _offer(p, n)


func _about(p: String, job: Job) -> bool:
	return targets.get(p, []).any(func(t: Array) -> bool: return t[0] == job.target and t[1] == job.target_name)


## Returns "" or why not.
func take(slot: int) -> String:
	var job: Job = boards[port][slot]
	if law.distrusted(port):
		return "NOBODY HERE WILL HIRE YOU."
	if job.kind == "":
		return "NOTHING POSTED THERE YET."
	if jobs.size() >= MAX_JOBS:
		return "THREE JOBS IS YOUR LIMIT."
	if used() + job.space() > hold():
		return "NOT ENOUGH ROOM IN THE HOLD."
	job.place = PORT_SHORT[job.to]
	jobs.append(job)
	# The space on the board stays empty until someone posts something new.
	var gap := Job.new()
	gap.kind = ""
	gap.system = system
	gap.shelf = _rng.randf_range(45.0, 110.0)
	boards[port][slot] = gap
	return ""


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


## Signs up for a war contract. Returns "" or why not.
func enlist(job: Job) -> String:
	if law.distrusted(port):
		return "NOBODY HERE WILL HIRE YOU."
	if jobs.size() >= MAX_JOBS:
		return "THREE JOBS IS YOUR LIMIT."
	if jobs.any(func(j: Job) -> bool: return j.kind == "WAR" and j.serial == job.serial):
		return "YOU HAVE SIGNED UP FOR THAT FIGHT."
	contracts.erase(job)
	jobs.append(job)
	return ""


## The skirmish is won for `culture`: the fleet pays on the spot.
func war_won(fleet_id: int, culture: int, foe: int) -> Array[String]:
	var pay := VOLUNTEER_PAY
	var bonus := ""
	var count := 0
	for job in jobs.duplicate():
		if job.kind == "WAR" and job.serial == fleet_id:
			pay = job.pay
			bonus = job.bonus
			count = job.bonus_count
			jobs.erase(job)
	credits += pay
	law.like(culture, REPUTATION["WAR"])
	law.like(foe, -6.0)
	var news: Array[String] = ["FLEET PAY: +%d CR" % pay]
	if loot_price(bonus) > 0:
		loot.append(bonus)
		news.append("RARE FIND: %s" % bonus)
	elif bonus != "" and used() + count <= hold():
		cargo[good_index(bonus)] += count
		news.append("SALVAGE: %d %s" % [count, bonus])
	return news


## Contracts whose fleets have gone, or been fought over, are off.
func drop_contracts(live: Array) -> void:
	for job in jobs.duplicate():
		if job.kind == "WAR" and not live.has(job.serial):
			jobs.erase(job)
			notes.append("THE BATTLE AT %s IS OVER. CONTRACT ENDED" % job.place)


## One pirate destroyed. Returns the money earned: salvage only, the job pays when
## it is turned in.
func killed() -> int:
	credits += KILL_PAY
	for job in jobs:
		if job.kind == "HUNT" and not job.done:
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
		"SCAN", "WAR":
			return job.target
		"FETCH":
			return job.pod()
	return other(job.from)


func can_complete(job: Job) -> bool:
	return job.system == system and port == job.turn_in() and (job.done or job.courier())


## Hands the job in at the station you are parked at. Returns what you got.
func complete(job: Job) -> Array[String]:
	var news: Array[String] = []
	if not jobs.has(job) or not can_complete(job) or not room_for(job):
		return news
	jobs.erase(job)
	credits += job.pay
	var owner: int = Law.OWNERS.get(port, Law.LAWGIVER)
	law.like(owner, job.rep)
	news.append("JOB DONE: +%d CR" % job.pay)
	news.append("%s REPUTATION +%d" % [Law.SHORT[owner], job.rep])
	if loot_price(job.bonus) > 0:
		loot.append(job.bonus)
		news.append("RARE FIND: %s" % job.bonus)
	elif job.bonus != "":
		cargo[good_index(job.bonus)] += job.bonus_count
		news.append("IN YOUR HOLD: %s" % job.extra())
	return news


static func loot_price(thing: String) -> int:
	for row: Array in LOOT:
		if row[0] == thing:
			return row[1]
	return 0


func sell_loot(i: int) -> int:
	if i < 0 or i >= loot.size():
		return 0
	var paid := loot_price(loot[i])
	credits += paid
	loot.remove_at(i)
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
	if StarSystem.hangar(at) and cargo[5] > 0 and _rng.randf() < SCAN_CHANCE:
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
	return COSTS[part][level] if level < COSTS[part].size() else 0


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
		return "sun" if scoopable and fuel < TANK - 1.0 else "planet"
	if by_gate:
		return next_gate
	for job in jobs:
		if job.system != system or (job.kind == "HUNT" and not job.done):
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
	return goal_system == job.system and goal_place == heading(job)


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
	_drop_loaded()
	credits -= credits / 10


## A pod still out there can be picked up again; anything in the hold is gone.
func _drop_loaded() -> void:
	for job in jobs.duplicate():
		if job.courier() or (job.kind == "FETCH" and job.done):
			jobs.erase(job)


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
	var all: Array = jobs.duplicate()
	for p in PORTS:
		all.append_array(boards[p])
	for job: Job in all:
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
	return {"stock": stock.duplicate(true), "short": short.duplicate(true), "seen": seen.duplicate(true),
		"boards": lines, "trade": haulers}


static func _row(j: Job) -> Array:
	return [j.kind, j.from, j.to, j.size, j.pay, j.left, j.system, j.place,
		j.done, j.rep, j.target, j.target_name, j.serial, j.progress,
		j.bonus, j.bonus_count]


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
	return job


## Goes to another system: this one's market is kept, that one's found as it was left.
## Names and owners must already be those of the new system.
func travel(to: int, its_natural: Dictionary) -> void:
	elsewhere[system] = _pack()
	system = to
	natural = its_natural
	seen = {}
	stock = {}
	boards = {}
	short = {}
	if not PORTS.has(port):
		port = "kestrel"
	_stock_up()
	trade = Trade.new(hash("%d run %d" % [galaxy_seed, to]))
	if elsewhere.has(to):
		var kept: Dictionary = elsewhere[to]
		for p in PORTS:
			if not kept.stock.has(p):
				continue
			stock[p].assign(kept.stock[p])
			short[p].assign(kept.short[p])
			# A board kept by an older version had three lines: post a new one.
			if not kept.boards.has(p) or kept.boards[p].size() != BOARD_SIZE:
				continue
			for n in BOARD_SIZE:
				var row: Array = kept.boards[p][n]
				var job := _job(row)
				job.shelf = row[-1]
				boards[p][n] = job
		seen = kept.seen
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
	cfg.set_value("world", "stock", stock)
	cfg.set_value("world", "seen", seen)
	cfg.set_value("ship", "jobs", jobs.map(_row))
	cfg.set_value("ship", "loot", loot)
	law.save_to(cfg)
	cfg.set_value("galaxy", "seed", galaxy_seed)
	cfg.set_value("galaxy", "shape", SHAPE)
	cfg.set_value("galaxy", "dens", dens)
	cfg.set_value("galaxy", "history", history)
	cfg.set_value("galaxy", "system", system)
	cfg.set_value("galaxy", "course", course)
	cfg.set_value("galaxy", "goal_system", goal_system)
	cfg.set_value("galaxy", "goal_place", goal_place)
	cfg.set_value("galaxy", "elsewhere", elsewhere)
	cfg.set_value("galaxy", "natural", natural)
	trade.save_to(cfg)
	cfg.set_value("world", "short", short)
	cfg.save(path)


func load_save(path := SAVE_PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	credits = cfg.get_value("ship", "credits", START_CREDITS)
	cargo.assign(cfg.get_value("ship", "cargo", cargo))
	levels.merge(cfg.get_value("ship", "levels", {}), true)
	port = cfg.get_value("ship", "port", "kestrel")
	hull = cfg.get_value("ship", "hull", 100.0)
	ammo = cfg.get_value("ship", "ammo", 6)
	fuel = cfg.get_value("ship", "fuel", TANK)
	last_settled = cfg.get_value("ship", "last_settled", -1)
	clock = cfg.get_value("world", "clock", 0.0)
	var saved: Dictionary = cfg.get_value("world", "stock", {})
	for p in saved:
		if not stock.has(p):
			var shelf: Array[float] = []
			stock[p] = shelf
		stock[p].assign(saved[p])
	seen = cfg.get_value("world", "seen", seen)
	law.load_from(cfg)
	galaxy_seed = cfg.get_value("galaxy", "seed", galaxy_seed)
	system = cfg.get_value("galaxy", "system", system)
	course = cfg.get_value("galaxy", "course", -1)
	goal_system = cfg.get_value("galaxy", "goal_system", -1)
	goal_place = cfg.get_value("galaxy", "goal_place", "")
	elsewhere = cfg.get_value("galaxy", "elsewhere", {})
	natural = cfg.get_value("galaxy", "natural", natural)
	trade.load_from(cfg)
	var bare: Dictionary = cfg.get_value("world", "short", {})
	for p in bare:
		if not short.has(p):
			var none: Array[float] = []
			short[p] = none
		short[p].assign(bare[p])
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
	if galaxy_seed != 0 and cfg.get_value("galaxy", "shape", 1) != SHAPE:
		_move_house()
	return true


## The galaxy has been laid out anew: keep the pilot and the ship, start again at home.
func _move_house() -> void:
	system = -1
	course = -1
	last_settled = -1
	elsewhere = {}
	dens = {}
	history = {}
	seen = {}
	port = "kestrel"
	natural = HOME_NATURAL.duplicate(true)
	stock = {}
	boards = {}
	short = {}
	jobs.clear()
	_stock_up()
	trade = Trade.new(galaxy_seed)
