## The civilian ships you can meet where you are, and the pirates who wait for them.
## The ships are the market's: each has an owner, a job and a load, and goes on with it
## whether you are there or not. No scene code here, so it can be tested alone.
class_name Trade
extends RefCounted

enum State { PORT, ROUTE, ATTACKED }

const FIRST_RAID := 70.0
const RAID_MIN := 150.0          ## seconds between pirate attacks
const RAID_MAX := 270.0
const RAID_TIME := 360.0         ## how long a ship holds out on its own
const LOSS_CHANCE := 0.7         ## if nobody comes


## A ship as it is seen from the system you are in.
class Hauler:
	var name := ""
	var faction := 1
	var from := "kestrel"
	var to := "picket"
	var good := 0
	var load := 0
	var state := State.PORT
	var wait := 0.0              ## attacked: until it is over
	var progress := 0.0          ## along the way, 0 to 1
	var duration := 180.0
	var grudge := false          ## the player shot at it, and it will say so


var haulers: Array = []          ## Market.Ship: those under way here
var raid_in := FIRST_RAID
var engaged := false             ## the player is there: the game settles it, not the clock
var news: Array[String] = []     ## newest last
## [kind, ship] for the game to react to: "mayday", "lost", "escaped", "report".
var events: Array = []
var _found: Market.Ship          ## the one the player has come to
var _under: Market.Ship          ## the one the pirates have
var _rng := RandomNumberGenerator.new()


var raiders := ""        ## whose war party is working this system, or nobody's


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


## The ship being attacked, or null.
func mayday() -> Market.Ship:
	return _under if _under != null and _under.state == State.ATTACKED and not _under.gone else null


## Looks again at who is here.
func look(economy: Economy) -> void:
	haulers = economy.market.visible(economy.system)


func tick(delta: float, economy: Economy) -> void:
	look(economy)
	for ship: Market.Ship in economy.market.reports:
		economy.law.assault(ship.faction)
		_tell("%s REPORTED YOU FOR FIRING" % ship.name)
		events.append(["report", ship])
	economy.market.reports.clear()
	var h := mayday()
	if h != null and not engaged:
		h.wait -= delta
		if h.wait <= 0.0:
			if _rng.randf() < LOSS_CHANCE:
				lose(h, economy)
				events.append(["lost", h])
			else:
				economy.market.release(h)
				_under = null
				_tell("%s GOT AWAY ON ITS OWN" % h.name)
				events.append(["escaped", h])
	raid_in -= delta
	if raid_in <= 0.0:
		_raid(economy)


## The player has arrived; the clock stops for this one.
func meet(h: Market.Ship) -> void:
	engaged = true
	_found = h
	h.held = true


## The player has left. A fight not yet won is decided soon after.
func part(market: Market) -> void:
	if _found != null and not _found.gone:
		if _found.state == State.ATTACKED:
			_found.wait = minf(_found.wait, 20.0)
			_found.held = false
		else:
			market.release(_found)
	engaged = false
	_found = null


## Pirates find a ship somewhere in the middle of its run.
func _raid(economy: Economy) -> void:
	if mayday() != null or engaged:
		raid_in = 30.0
		return
	var open := haulers.filter(func(h: Market.Ship) -> bool: return h.state == State.ROUTE and h.progress > 0.2 and h.progress < 0.8)
	if open.is_empty():
		raid_in = 15.0
		return
	attack(open[_rng.randi() % open.size()], economy)
	raid_in = _rng.randf_range(RAID_MIN, RAID_MAX) * (1.0 if raiders == "" else 0.4)


func attack(h: Market.Ship, economy: Economy) -> void:
	economy.market.stop(h)
	h.wait = RAID_TIME
	_under = h
	_tell("%s JUMPED THE %s" % ["PIRATES" if raiders == "" else raiders + " RAIDERS", h.name])
	events.append(["mayday", h])


## The pirates are beaten off: it carries on.
func rescue(h: Market.Ship, market: Market) -> void:
	# While the player is by it, it stays where it is: part() sends it on.
	h.state = State.ROUTE
	_under = null
	_tell("%s IS SAFE" % h.name)
	if not engaged:
		market.release(h)


## The ship is destroyed, and its load never arrives. Its owner buys another later.
func lose(h: Market.Ship, economy: Economy) -> void:
	if h.load > 0:
		_tell("%s LOST. %s SHORT AT %s" % [h.name, Economy.GOODS[h.good][0], Economy.place_name(h.to)])
	else:
		_tell("%s LOST" % h.name)
	economy.market.lose(h)
	haulers.erase(h)
	if h == _under:
		_under = null
	if h == _found:
		engaged = false
		_found = null


## What its owners pay for saving it.
func reward(h: Market.Ship) -> int:
	return 100 + roundi(h.load * Economy.GOODS[h.good][1] * 0.08)


func _tell(text: String) -> void:
	news.append(text)
	if news.size() > 4:
		news.pop_front()


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("trade", "raid_in", raid_in)
	cfg.set_value("trade", "news", news)


func load_from(cfg: ConfigFile) -> void:
	raid_in = cfg.get_value("trade", "raid_in", FIRST_RAID)
	news.assign(cfg.get_value("trade", "news", []))
