## What gets made where, what it is made from, and who uses it up. Every good in the
## galaxy comes out of one of these works. No scene code here.
class_name Industry
extends RefCounted

## The goods by number. The first six are the ones older saves knew, in their old order.
enum { FOOD, ORE, MACHINES, MEDICINE, CRYSTALS, STIMS, GAS, METAL, FUEL, ELECTRONICS, HULL, WEAPONS }
const COUNT := 12

## The works: what each makes, and what goes into one of it. The raw ones come first.
const WORKS := [
	{"name": "FARM", "makes": FOOD, "needs": {}},
	{"name": "MINE", "makes": ORE, "needs": {}},
	{"name": "GAS SKIMMER", "makes": GAS, "needs": {}},
	{"name": "CRYSTAL DIGGINGS", "makes": CRYSTALS, "needs": {}},
	{"name": "SMELTER", "makes": METAL, "needs": {ORE: 1.5}},
	{"name": "FUEL PLANT", "makes": FUEL, "needs": {GAS: 1.5}},
	{"name": "CHIP WORKS", "makes": ELECTRONICS, "needs": {METAL: 0.5, CRYSTALS: 0.5}},
	{"name": "HULL YARD", "makes": HULL, "needs": {METAL: 2.0}},
	{"name": "MACHINE SHOP", "makes": MACHINES, "needs": {METAL: 1.0, ELECTRONICS: 0.25}},
	{"name": "ARMOURY", "makes": WEAPONS, "needs": {METAL: 1.0, ELECTRONICS: 0.5}},
	{"name": "LAB", "makes": MEDICINE, "needs": {FOOD: 0.5, GAS: 0.5}},
	{"name": "STILL", "makes": STIMS, "needs": {FOOD: 1.0, CRYSTALS: 0.25}},
]
## The works that turn things into other things, which any station might have.
const FACTORIES := [4, 5, 6, 7, 8, 9, 10]

## What people use up in a minute, at a station and at an outpost in a rock.
const STATION_USE := {FOOD: 0.8, MEDICINE: 0.25, MACHINES: 0.15, FUEL: 0.35, ELECTRONICS: 0.06,
	HULL: 0.12, WEAPONS: 0.1, STIMS: 0.05}
const OUTPOST_USE := {FOOD: 0.4, MEDICINE: 0.15, MACHINES: 0.15, FUEL: 0.2, HULL: 0.05, STIMS: 0.1}
## War eats these faster.
const WAR_USE := {MEDICINE: 1.6, FUEL: 1.3, HULL: 1.6, WEAPONS: 2.0}
const SPARE := 1.8          ## what the works could make, over what is asked of them

## The player's own company.
const MINER_PRICE := 2000
const TRADER_PRICE := 3000
const OUTPOST_PRICE := 8000
const OWN_WORKS_PRICE := 3000
const SHIPS_MOST := 8
const SHIP_SHARE := 0.6      ## of what a run makes; the rest is the captain, the crew and the upkeep
const WORKS_SHARE := 1.0       ## and of what a works of yours adds
const CAPTAINS := ["ADA", "BREN", "CASS", "DOV", "ESME", "FINN", "GRETA", "HOLT", "INES", "JONAH",
	"KIRA", "LEV", "MAREN", "NILS", "OONA", "PIET", "RHEA", "SOREN", "TAMSIN", "VIGGO"]
const ABLE := 10              ## runs
const VETERAN := 30

## What goes into one unit of warship: a corvette is one, a frigate three, a capital nine.
const WARSHIP := {HULL: 20.0, WEAPONS: 8.0, FUEL: 8.0, ELECTRONICS: 3.0}
## What goes into a trader or a miner, how long a slip takes over one, and how many
## the whole galaxy asks for in a minute, for sizing the works.
const CIVIL_SHIP := {HULL: 3.0, FUEL: 2.0, ELECTRONICS: 1.0}
const BUILD_TIME := [150.0, 210.0]      ## a miner, a freighter
const SLIPS := 2                        ## ships one yard builds at once
const CIVIL_PER_MINUTE := 3.0
const SCRAPED_TOGETHER := 900.0         ## a yard this long without the goods builds anyway

## Units all the navies ask of their yards in a minute, for sizing the works.
const NAVY_PER_MINUTE := 0.6

## Building. What has to be hauled to a site before work starts, and the seconds it
## then takes.
const STATION_NEEDS := {METAL: 40.0, MACHINES: 20.0, HULL: 30.0}
const MODULE_NEEDS := {METAL: 20.0, MACHINES: 10.0, ELECTRONICS: 4.0}
const STATION_TIME := 7200.0
const WAIT_FOR_GOODS := 10800.0      ## a site this long short of goods makes do
const STATIONS_MOST := 8
## The pieces a station of yours is put together from, on a grid round its core.
enum Module { FACTORY, HANGAR, HABITAT, DEFENCE }
const MODULES := [
	{"name": "FACTORY", "price": 3000, "time": 3600.0},
	{"name": "HANGAR", "price": 4000, "time": 3600.0},
	{"name": "HABITAT", "price": 3000, "time": 2400.0},
	{"name": "DEFENCE", "price": 3000, "time": 2400.0},
]
const GRID := Vector2i(5, 3)         ## the core sits in the middle
const HANGAR_SHIPS := 2
const HABITAT_RENT := 8.0            ## credits a minute from a habitat with all it needs
const FACTION_SITE_TIME := 3600.0
const COLONY_NEEDS := {METAL: 40.0, MACHINES: 20.0, HULL: 30.0, FOOD: 20.0}
const FACTIONS_FOUND := 12           ## new stations the powers put up in one galaxy

## Raids on your stations.
const RAID_EVERY := [5400.0, 10800.0]
const RAID_WARNING := 600.0

const WORKS_PRICE := 150.0    ## what a power pays to put up new works
const WORKS_AT_A_PORT := 3
const SHORT_ENOUGH := 0.12    ## share of a good its people go without before it acts
const REPAIR_HULL := 80.0     ## hull parts to rebuild a wrecked station
const REPAIR_UNAIDED := 3000.0  ## minutes it takes survivors to do it with nothing

## How full a shelf is kept. A price is normal at Economy.USUAL, so much is cheap.
const MADE_HERE := 115.0
const PUT_IN := 65.0        ## something the works here are fed with
const USED_HERE := 52.0
const PASSING := 68.0       ## neither: traders keep a little


## The works at home, where a new pilot learns to trade: port -> numbers into WORKS.
const HOME := {"kestrel": [0, 10, 8, 6, 5], "picket": [1, 3, 2, 4, 11], "picket_city": [6], "picket_camp": [1]}


## The stations that have one job and no works, by their port id.
const SPECIAL := {"kestrel_yard": "shipyard", "kestrel_wharf": "wharf", "kestrel_dock": "equipment_dock",
	"kestrel_trade": "trading", "kestrel_guard": "defence"}
const TRADE_STOCK := 90.0    ## what a trading station keeps of everything
const DOCK_PRICE := 0.75     ## what an upgrade costs at an equipment dock


static func special(port: String) -> bool:
	return SPECIAL.has(port)


## Which of Port.TYPES a station is, or "" for an ordinary one: its own job, or
## what its works make of it.
static func station_type(port: String, works: Array) -> String:
	if special(port):
		return SPECIAL[port]
	if not StarSystem.hangar(port) or works.is_empty():
		return ""
	if works.has(4) or works.has(5):
		return "refinery"
	return "factory" if works.any(func(n: int) -> bool: return n >= 6) else ""


static func use_of(kind: String) -> Dictionary:
	return OUTPOST_USE if kind == "picket" else STATION_USE


## The works of each port in a system: {port id: [numbers into WORKS]}. `ports` is as
## Atlas.ports gives them; `food` and `ore` are how good the system's worlds are, 0 to 3.
static func works(ports: Array, food: float, ore: float, home: bool, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var stations: Array = []
	var rocks: Array = []
	for p: Dictionary in ports:
		out[p.id] = []
		if special(p.id):
			continue
		if StarSystem.outpost(p.id) and not p.get("city", false):
			rocks.append(p.id)
		else:
			stations.append(p.id)
	if home:
		for id: String in HOME:
			if out.has(id):
				out[id] = HOME[id].duplicate()
		return out
	for p: Dictionary in ports:
		if p.den:
			out[p.id].append(11)
	# Farms where things grow, mines where there is ore.
	if food > 0.5:
		out[stations[rng.randi() % stations.size()]].append(0)
	if ore > 0.5 and not rocks.is_empty():
		out[rocks[rng.randi() % rocks.size()]].append(1)
	# Where the ore is good, somebody smelts it on the spot.
	if ore > 1.2 and rng.randf() < 0.6:
		out[stations[rng.randi() % stations.size()]].append(4)
	if rng.randf() < 0.35:
		out[stations[rng.randi() % stations.size()]].append(2)
	if rng.randf() < 0.22 and not rocks.is_empty():
		out[rocks[rng.randi() % rocks.size()]].append(3)
	if rng.randf() < 0.05 and not rocks.is_empty():
		var rock: String = rocks[rng.randi() % rocks.size()]
		if not out[rock].has(11):
			out[rock].append(11)
	for id: String in stations:
		if rng.randf() < 0.75:
			var factory: int = FACTORIES[rng.randi() % FACTORIES.size()]
			if not out[id].has(factory):
				out[id].append(factory)
	return out


## What a young colony has: a farm where things grow, a mine where there is ore.
static func colony_works(food: float, ore: float) -> Dictionary:
	return {"kestrel": [0] if food > 0.5 else [], "picket": [1] if ore > 0.5 else []}


## The names of the works at a port, for the player to read.
static func names(numbers: Array) -> Array:
	return numbers.map(func(n: int) -> String: return WORKS[n].name)
