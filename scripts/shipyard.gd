## Ships you buy for yourself: the hulls on sale, the parts that go in them, the
## yard's queue and the ships you have left around the galaxy. No scene code here.
class_name Shipyard
extends RefCounted

## Sizes, and the standing a power wants before it sells you one.
enum Size { SMALL, MEDIUM, LARGE, CAPITAL }
const SIZE_NAMES := ["SMALL", "MEDIUM", "LARGE", "CAPITAL"]
const STANDING := [Law.DISTRUST + 0.1, 0.0, 30.0, 60.0]
const LOCKED := ["THE %s WON'T SELL TO YOU", "THE %s MUST LIKE YOU", "THE %s MUST TRUST YOU", "THE %s MUST HONOUR YOU"]
const TRUSTED := 30.0            ## and this much before it sells the best parts

## The hulls every power builds, in the order of its models (see Designs.hull_model). speed, toughness
## (damage taken) and guns are against the fighter a pilot starts in.
const HULLS := [
	{"role": "FIGHTER", "size": Size.SMALL, "price": 9000, "time": 240.0, "hold": 12, "speed": 1.1, "taken": 1.0, "guns": 1.0},
	{"role": "COURIER", "size": Size.SMALL, "price": 12000, "time": 360.0, "hold": 30, "speed": 1.2, "taken": 1.1, "guns": 0.6},
	{"role": "GUNSHIP", "size": Size.MEDIUM, "price": 85000, "time": 2100.0, "hold": 40, "speed": 0.85, "taken": 0.5, "guns": 2.0},
	{"role": "FREIGHTER", "size": Size.MEDIUM, "price": 110000, "time": 3000.0, "hold": 150, "speed": 0.7, "taken": 0.6, "guns": 1.0},
	{"role": "DESTROYER", "size": Size.LARGE, "price": 450000, "time": 7200.0, "hold": 80, "speed": 0.55, "taken": 0.2, "guns": 3.5},
	{"role": "HAULER", "size": Size.LARGE, "price": 600000, "time": 9000.0, "hold": 500, "speed": 0.45, "taken": 0.25, "guns": 1.5},
	{"role": "CARRIER", "size": Size.CAPITAL, "price": 2500000, "time": 18000.0, "hold": 200, "speed": 0.35, "taken": 0.1, "guns": 5.0},
	{"role": "COLONY SHIP", "size": Size.CAPITAL, "price": 3000000, "time": 21600.0, "hold": 600, "speed": 0.3, "taken": 0.1, "guns": 1.0},
	{"role": "MINER", "size": Size.MEDIUM, "price": 30000, "time": 900.0, "hold": 60, "speed": 0.65, "taken": 0.6, "guns": 0.5},
]
const MINER := 8
## The order the shipyard lists them in, miners in a group of their own.
const LISTED := [0, 1, 2, 3, MINER, 4, 5, 6, 7]
## Each power's names for them, in the order of Designs.FACTIONS.
const NAMES := [
	["LANCER", "HERALD", "HALBERD", "QUARTERMASTER", "JUSTICIAR", "LEGION", "SOVEREIGN", "EXODUS", "PROSPECTOR"],
	["BROKER", "PARCEL", "WARDEN", "DIVIDEND", "UNDERWRITER", "BULKLINE", "CHAIRMAN", "PROSPECTUS", "DIGGER"],
	["MAGPIE", "MULE", "MASTIFF", "PACKRAT", "WARHORSE", "CARAVAN", "HOMESTEAD", "WANDERER", "GOPHER"],
	["CANTOR", "ECHO", "TENOR", "PSALM", "DIRGE", "LITANY", "ANTIPHON", "REFRAIN", "STONESONG"],
	["SEEDLING", "DRIFTER", "THORNBACK", "GOURD", "MANTIS", "ORCHARD", "WORLDTREE", "SEEDFALL", "BURROWER"],
]

const SLOTS := ["engine", "gun1", "gun2", "shield", "extra"]
const SLOT_NAMES := {"engine": "ENGINE", "gun1": "GUN 1", "gun2": "GUN 2", "shield": "SHIELD", "extra": "EXTRA"}
## price is for a small ship; bigger hulls pay more for the same part.
const ENGINES := [
	{"name": "CRUISE DRIVE", "price": 0, "speed": 1.0, "says": "PLAIN AND SOUND"},
	{"name": "SPRINT DRIVE", "price": 600, "speed": 1.1, "says": "A LITTLE QUICKER"},
	{"name": "RACE DRIVE", "price": 1800, "speed": 1.2, "says": "AS FAST AS SHE GETS", "best": true},
]
## damage for a hit, seconds between shots and how long a shot lives, against the usual.
const GUNS := [
	{"name": "PULSE CANNON", "price": 0, "damage": 1.0, "every": 1.0, "reach": 1.0, "says": "STEADY FIRE"},
	{"name": "SCATTER GUN", "price": 400, "damage": 1.6, "every": 1.0, "reach": 0.45, "says": "HITS HARD UP CLOSE"},
	{"name": "LONG LANCE", "price": 1900, "damage": 2.2, "every": 2.0, "reach": 1.7, "says": "SLOW, REACHES FAR"},
	{"name": "RAIL DRIVER", "price": 4000, "damage": 2.0, "every": 1.4, "reach": 1.4, "says": "HARD AND FAR", "best": true},
]
const SHIELDS := [
	{"name": "SCREEN MK 1", "price": 0, "power": 1.0, "says": "THE USUAL SCREEN"},
	{"name": "SCREEN MK 2", "price": 700, "power": 1.3, "says": "SOAKS UP MORE"},
	{"name": "SCREEN MK 3", "price": 2000, "power": 1.6, "says": "THE HEAVIEST MADE", "best": true},
]
const EXTRAS := [
	{"name": "NOTHING", "price": 0, "hold": 0, "taken": 1.0, "says": "LEFT EMPTY"},
	{"name": "CARGO RACK", "price": 500, "hold": 8, "taken": 1.0, "says": "MORE ROOM IN THE HOLD"},
	{"name": "ARMOUR PLATE", "price": 1500, "hold": 0, "taken": 0.8, "says": "HULL TAKES LESS HARM"},
]
const PRICE_SCALE := [1, 4, 15, 40]      ## parts by the size of the ship

const BASIC := {"engine": 0, "gun1": 0, "gun2": 0, "shield": 0, "extra": 0}
const STANDARD := {"engine": 1, "gun1": 0, "gun2": 0, "shield": 1, "extra": 1}
const BEST := {"engine": 2, "gun1": 3, "gun2": 3, "shield": 2, "extra": 2}
const PRESET_NAMES := ["BASIC", "STANDARD", "BEST"]

const CARGO_ROLES := ["COURIER", "FREIGHTER", "HAULER"]   ## these can be given a captain, and haul
const CAPTAIN_FEE := 1000        ## to sign a captain on, who then keeps a share
const MOST := 6                  ## ships of your own, the one you fly among them
const SCRAPED_TOGETHER := 900.0  ## a yard this long without the goods builds anyway
const FERRY_PRICE := 900         ## for a captain to bring a ship, and per gate
const FERRY_PER_GATE := 300
const FERRY_TIME := 720.0
const FERRY_TIME_PER_GATE := 240.0

## The ship you are in. "starter" is the fighter every pilot begins with, which is
## made better on the YOUR SHIP page; bought ships have their parts.
var own := {"id": 0, "hull": -1, "faction": -1, "parts": {}}
var fleet: Array = []            ## the others: as `own`, with system, port, damage, ammo, ferry
var slips: Array = []            ## being built, the first in line first at each station
var _next := 1


static func list(slot: String) -> Array:
	match slot:
		"engine":
			return ENGINES
		"shield":
			return SHIELDS
		"extra":
			return EXTRAS
	return GUNS


static func name_of(ship: Dictionary) -> String:
	return "YOUR FIGHTER" if ship.hull < 0 else NAMES[ship.faction][ship.hull]


static func hold_of(ship: Dictionary) -> int:
	return HULLS[ship.hull].hold + EXTRAS[ship.parts.extra].hold


static func carries(ship: Dictionary) -> bool:
	return ship.hull >= 0 and (ship.hull == MINER or CARGO_ROLES.has(HULLS[ship.hull].role))


static func locked_part(slot: String, n: int, standing: float) -> bool:
	return list(slot)[n].get("best", false) and standing < TRUSTED


## A preset fit, with whatever is not for sale to you left at the grade below.
static func preset(n: int, standing: float) -> Dictionary:
	var fit: Dictionary = [BASIC, STANDARD, BEST][n].duplicate()
	for slot: String in SLOTS:
		while fit[slot] > 0 and locked_part(slot, fit[slot], standing):
			fit[slot] -= 1
	return fit


static func part_price(hull: int, slot: String, n: int) -> int:
	return list(slot)[n].price * PRICE_SCALE[HULLS[hull].size]


static func price(hull: int, fit: Dictionary) -> int:
	var total: int = HULLS[hull].price
	for slot: String in SLOTS:
		total += part_price(hull, slot, fit[slot])
	return total


static func open_to(hull: int, standing: float) -> bool:
	return standing >= STANDING[HULLS[hull].size]


## The cockpit picture drawn for a ship, or "" while there is none. One for each
## power and size goes in art/cockpits.
static func cockpit(ship: Dictionary) -> String:
	if ship.hull < 0:
		return ""
	var path := "res://art/cockpits/%s_%s.png" % [Designs.FACTIONS[ship.faction], String(SIZE_NAMES[HULLS[ship.hull].size]).to_lower()]
	return path if ResourceLoader.exists(path) else ""


## Small ships you fly from the cockpit there is. A bigger one is its captain's until
## a cockpit of its own is drawn.
static func flyable(ship: Dictionary) -> bool:
	return ship.hull < 0 or HULLS[ship.hull].size == Size.SMALL or cockpit(ship) != ""


## What a ship is like to fly and fight in. `levels` are the starting fighter's.
static func stats(ship: Dictionary, levels: Dictionary) -> Dictionary:
	if ship.hull < 0:
		var power: float = Economy.GUN_POWER[levels["GUNS"]]
		var gun := {"damage": 1.0, "every": 1.0, "reach": 1.0}
		return {"hold": Economy.HOLD_SIZE[levels["HOLD"]], "speed": Economy.ENGINE_POWER[levels["ENGINE"]],
			"shield": Economy.SHIELD_POWER[levels["SHIELDS"]], "guns": [gun, gun], "power": power, "taken": 1.0,
			"class": Size.SMALL}
	var hull: Dictionary = HULLS[ship.hull]
	var fit: Dictionary = ship.parts
	return {"hold": hull.hold + EXTRAS[fit.extra].hold, "speed": hull.speed * ENGINES[fit.engine].speed,
		"shield": SHIELDS[fit.shield].power, "guns": [GUNS[fit.gun1], GUNS[fit.gun2]], "power": hull.guns,
		"taken": hull.taken * EXTRAS[fit.extra].taken, "class": hull.size}


## The four bars of the fitting page, out of ten: speed, guns, shield, cargo.
static func bars(hull: int, fit: Dictionary) -> Array:
	var s := stats({"hull": hull, "faction": 0, "parts": fit}, {})
	var guns := 0.0
	for gun: Dictionary in s.guns:
		guns += gun.damage / gun.every / 2.0
	return [clampi(roundi(s.speed * 7.0), 1, 10),
		clampi(roundi(2.0 + 3.0 * guns * sqrt(s.power)), 1, 10),
		clampi(roundi(3.0 * s.shield / sqrt(s.taken)), 1, 10),
		clampi(roundi(log(s.hold / 6.0) / log(2.0) + 1.0), 1, 10)]


func count() -> int:
	return 1 + fleet.size() + slips.size()


## Orders a ship from the yard you are docked at. Returns "" or why not.
func order(economy: Economy, faction: int, hull: int, fit: Dictionary) -> String:
	var standing: float = economy.law.standing[faction]
	if not open_to(hull, standing):
		return LOCKED[HULLS[hull].size] % Law.SHORT[faction]
	if SLOTS.any(func(slot: String) -> bool: return locked_part(slot, fit[slot], standing)):
		return "THE %s MUST TRUST YOU" % Law.SHORT[faction]
	if count() >= MOST:
		return "%d SHIPS IS THE MOST." % MOST
	var cost := price(hull, fit)
	if economy.credits < cost:
		return "YOU CAN'T AFFORD THAT YET."
	economy.credits -= cost
	slips.append({"id": _next, "hull": hull, "faction": faction, "parts": fit.duplicate(),
		"system": economy.system, "port": economy.port, "left": HULLS[hull].time,
		"started": false, "waited": 0.0, "short": -1})
	_next += 1
	tick(economy, 0.0)
	return ""


## Takes the goods for a hull off the station's shelf. Returns the good it lacks, or -1.
func _draw_goods(economy: Economy, build: Dictionary) -> int:
	var at: Market.Place = economy.market.place(build.system, build.port)
	if at == null:
		return -1
	var scale: int = PRICE_SCALE[HULLS[build.hull].size]
	for good: int in Industry.CIVIL_SHIP:
		# A shelf only holds so much: a great hull takes all a good one has.
		if at.stock[good] < minf(Industry.CIVIL_SHIP[good] * scale, Industry.PUT_IN):
			return good
	for good: int in Industry.CIVIL_SHIP:
		at.stock[good] = maxf(at.stock[good] - Industry.CIVIL_SHIP[good] * scale, 0.0)
	return -1


## The yards and the captains get on with it.
func tick(economy: Economy, delta: float) -> void:
	var busy := {}
	for build: Dictionary in slips.duplicate():
		var key := "%d/%s" % [build.system, build.port]
		if busy.has(key):
			continue
		busy[key] = true
		if not build.started:
			build.short = _draw_goods(economy, build)
			build.waited += delta
			build.started = build.short < 0 or build.waited >= SCRAPED_TOGETHER
			if not build.started:
				continue
		build.left -= delta
		if build.left <= 0.0:
			slips.erase(build)
			fleet.append({"id": build.id, "hull": build.hull, "faction": build.faction, "parts": build.parts,
				"system": build.system, "port": build.port, "damage": 100.0, "ammo": Combat.MISSILES, "ferry": 0.0})
			economy.notes.append("YOUR %s IS BUILT" % name_of(build))
			# The next in line starts on the next tick.
	for ship: Dictionary in fleet:
		if ship.ferry > 0.0:
			ship.ferry -= delta
			if ship.ferry <= 0.0:
				ship.ferry = 0.0
				ship.system = ship.to_system
				ship.port = ship.to_port
				economy.notes.append("YOUR %s HAS ARRIVED" % name_of(ship))


## Time that passed with the game closed, in steps so that a queue moves along.
func away(economy: Economy, seconds: float) -> void:
	var left := clampf(seconds, 0.0, 8.0 * 3600.0)
	while left > 0.0:
		tick(economy, minf(left, 60.0))
		left -= 60.0


func ferry_price(gates: int) -> int:
	return FERRY_PRICE + FERRY_PER_GATE * gates


func ferry_time(gates: int) -> float:
	return FERRY_TIME + FERRY_TIME_PER_GATE * gates


## A captain flies a ship to the station you are docked at. Returns "" or why not.
func send_for(economy: Economy, id: int, gates: int) -> String:
	for ship: Dictionary in fleet:
		if ship.id == id and ship.ferry <= 0.0:
			if economy.credits < ferry_price(gates):
				return "YOU CAN'T AFFORD THAT YET."
			economy.credits -= ferry_price(gates)
			ship.ferry = ferry_time(gates)
			ship.to_system = economy.system
			ship.to_port = economy.port
			return ""
	return "SHE IS ALREADY ON HER WAY."


func here(economy: Economy, ship: Dictionary) -> bool:
	return ship.ferry <= 0.0 and ship.system == economy.system and ship.port == economy.port


## Changes over to a ship parked here. `damage` and `ammo` are those of the one you
## leave. Returns "" or why not.
func board(economy: Economy, id: int, damage: float, ammo: int) -> String:
	for i in fleet.size():
		var ship: Dictionary = fleet[i]
		if ship.id != id:
			continue
		if not here(economy, ship):
			return "SHE ISN'T HERE."
		if not flyable(ship):
			return "HER CAPTAIN FLIES HER FOR NOW."
		if economy.used() > stats(ship, economy.levels).hold:
			return "TOO MUCH IN THE HOLD FOR HER."
		var left := own.duplicate(true)
		left.merge({"system": economy.system, "port": economy.port, "damage": damage, "ammo": ammo, "ferry": 0.0}, true)
		own = {"id": ship.id, "hull": ship.hull, "faction": ship.faction, "parts": ship.parts}
		economy.hull = ship.damage
		economy.ammo = ship.ammo
		fleet[i] = left
		return ""
	return "SHE ISN'T HERE."


## Gives a parked cargo ship to a captain, who trades or mines with it. Returns the
## captain's ship, or null and why not in `note`.
func hire(economy: Economy, id: int) -> Dictionary:
	for i in fleet.size():
		var ship: Dictionary = fleet[i]
		if ship.id != id:
			continue
		if not carries(ship) or ship.ferry > 0.0:
			return {"no": "IT CAN'T TAKE A CAPTAIN NOW."}
		if economy.market.own_ships().size() + economy.market.own_builds().size() >= economy.ships_most():
			return {"no": "%d CAPTAINS IS THE MOST." % economy.ships_most()}
		if economy.credits < CAPTAIN_FEE:
			return {"no": "YOU CAN'T AFFORD THAT YET."}
		economy.credits -= CAPTAIN_FEE
		fleet.remove_at(i)
		var out := ship.duplicate(true)
		return {"ship": economy.market.commission(ship.system, ship.port, out, Law.LAWGIVER)}
	return {"no": "IT ISN'T YOURS."}


## Pays the captain off: the ship is parked where it lies. Returns "" or why not.
func lay_off(economy: Economy, ship: Market.Ship) -> String:
	if ship.state != Trade.State.PORT or ship.load > 0:
		return "TELL IT TO HOLD, AND WAIT TILL IT DOCKS."
	if count() >= MOST:
		return "%d SHIPS IS THE MOST." % MOST
	var back := ship.hull.duplicate(true)
	back.merge({"system": ship.sys, "port": ship.port, "ferry": 0.0}, true)
	fleet.append(back)
	economy.market.withdraw(ship)
	return ""


## A galaxy laid out anew: every ship you own is brought home with you.
func move_house() -> void:
	for ship: Dictionary in fleet + slips:
		ship.system = -1
		ship.port = "kestrel"
		if ship.has("ferry"):
			ship.ferry = 0.0


func settle_in(id: int) -> void:
	for ship: Dictionary in fleet + slips:
		if ship.system < 0:
			ship.system = id


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("yard", "own", own)
	cfg.set_value("yard", "fleet", fleet)
	cfg.set_value("yard", "slips", slips)
	cfg.set_value("yard", "next", _next)


## Saves from before the shipyard have only the fighter.
func load_from(cfg: ConfigFile) -> void:
	own = cfg.get_value("yard", "own", own)
	fleet = cfg.get_value("yard", "fleet", [])
	slips = cfg.get_value("yard", "slips", [])
	_next = cfg.get_value("yard", "next", 1)
