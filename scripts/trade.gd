## The haulers that carry goods between Kestrel and Picket, and the pirates who
## wait for them. They are numbers until the player comes near. No scene code here,
## so it can be tested and balanced alone.
class_name Trade
extends RefCounted

enum State { PORT, ROUTE, ATTACKED }

const HAULERS := 4
const LOAD := 16                 ## crates a hauler carries
const RUN_MIN := 150.0           ## seconds from station to station
const RUN_MAX := 220.0
const FIRST_RAID := 70.0
const RAID_MIN := 150.0          ## seconds between pirate attacks
const RAID_MAX := 270.0
const RAID_TIME := 360.0         ## how long a hauler holds out on its own
const LOSS_CHANCE := 0.7         ## if nobody comes
const SHORTAGE := 25.0           ## how much dearer a lost load leaves its destination
const NAMES := ["AMBER", "GANNET", "PLODDER", "SECOND WIFE", "OXEN", "THRIFT", "MULE", "JUNIPER",
	"TINKER", "HERON", "BARLEY", "STUBBORN"]


class Hauler:
	var name := ""
	var faction := 1
	var from := "kestrel"
	var to := "picket"
	var good := 0
	var load := 0
	var state := State.PORT
	var wait := 0.0              ## in port: until it leaves; attacked: until it is over
	var progress := 0.0          ## along the way, 0 to 1
	var duration := 180.0
	var grudge := false          ## the player shot at it, and it will say so


var haulers: Array[Hauler] = []
var raid_in := FIRST_RAID
var engaged := false             ## the player is there: the game settles it, not the clock
var news: Array[String] = []     ## newest last
## [kind, hauler] for the game to react to: "mayday", "lost", "escaped", "report".
var events: Array = []
var _named := 0
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	for i in HAULERS:
		var h := Hauler.new()
		_christen(h)
		h.from = Economy.PORTS[(i + 1) % Economy.PORTS.size()]
		h.to = Economy.other(h.from)
		h.wait = 5.0 + i * 40.0
		haulers.append(h)


func _christen(h: Hauler) -> void:
	h.name = "%s %d" % [NAMES[_named % NAMES.size()], _rng.randi_range(2, 89)]
	_named += 1
	h.faction = Law.OWNERS.picket if _rng.randf() < 0.4 else Law.OWNERS.kestrel
	h.grudge = false


## The hauler being attacked, or null.
func mayday() -> Hauler:
	for h in haulers:
		if h.state == State.ATTACKED:
			return h
	return null


func tick(delta: float, economy: Economy) -> void:
	for h in haulers:
		match h.state:
			State.PORT:
				h.wait -= delta
				if h.wait <= 0.0:
					_depart(h, economy)
			State.ROUTE:
				if engaged and h == _found:
					continue
				h.progress += delta / h.duration
				if h.progress >= 1.0:
					_deliver(h, economy)
			State.ATTACKED:
				if engaged:
					continue
				h.wait -= delta
				if h.wait <= 0.0:
					if _rng.randf() < LOSS_CHANCE:
						lose(h, economy)
						events.append(["lost", h])
					else:
						h.state = State.ROUTE
						_tell("%s GOT AWAY ON ITS OWN" % h.name)
						events.append(["escaped", h])
	raid_in -= delta
	if raid_in <= 0.0:
		_raid()


var _found: Hauler               ## the one the player has come to


## The player has arrived; the clock stops for this one.
func meet(h: Hauler) -> void:
	engaged = true
	_found = h


## The player has left. A fight not yet won is decided soon after.
func part() -> void:
	if _found != null and _found.state == State.ATTACKED:
		_found.wait = minf(_found.wait, 20.0)
	engaged = false
	_found = null


func _depart(h: Hauler, economy: Economy) -> void:
	# The best load there is: cheap here, dear there. Never stims.
	var best := 0
	var gain := -INF
	for good in Economy.GOODS.size() - 1:
		var g: float = float(economy.price(h.to, good) - economy.price(h.from, good)) / float(Economy.GOODS[good][1]) \
			+ _rng.randf_range(0.0, 0.15)
		if g > gain:
			gain = g
			best = good
	h.good = best
	h.load = clampi(int(economy.stock[h.from][best]) - 10, 0, LOAD)
	economy.stock[h.from][best] -= h.load
	h.progress = 0.0
	h.duration = _rng.randf_range(RUN_MIN, RUN_MAX)
	h.state = State.ROUTE


func _deliver(h: Hauler, economy: Economy) -> void:
	economy.stock[h.to][h.good] += h.load
	if h.grudge:
		h.grudge = false
		economy.law.assault(h.faction)
		_tell("%s REPORTED YOU FOR FIRING" % h.name)
		events.append(["report", h])
	var at := h.to
	h.to = h.from
	h.from = at
	h.wait = _rng.randf_range(15.0, 45.0)
	h.state = State.PORT


## Pirates find a hauler somewhere in the middle of its run.
func _raid() -> void:
	if mayday() != null or engaged:
		raid_in = 30.0
		return
	var open := haulers.filter(func(h: Hauler) -> bool: return h.state == State.ROUTE and h.progress > 0.2 and h.progress < 0.8)
	if open.is_empty():
		raid_in = 15.0
		return
	var h: Hauler = open[_rng.randi() % open.size()]
	h.state = State.ATTACKED
	h.wait = RAID_TIME
	raid_in = _rng.randf_range(RAID_MIN, RAID_MAX)
	_tell("PIRATES JUMPED THE %s" % h.name)
	events.append(["mayday", h])


## The pirates are beaten off: it carries on.
func rescue(h: Hauler) -> void:
	h.state = State.ROUTE
	_tell("%s IS SAFE" % h.name)


## The hauler is destroyed, and its load never arrives. Another takes its place later.
func lose(h: Hauler, economy: Economy) -> void:
	economy.go_short(h.to, h.good, h.load)
	_tell("%s LOST. %s SHORT AT %s" % [h.name, Economy.GOODS[h.good][0], Economy.PORT_SHORT[h.to]])
	_christen(h)
	h.state = State.PORT
	h.wait = _rng.randf_range(70.0, 130.0)
	if h == _found:
		engaged = false
		_found = null


## What its owners pay for saving it.
func reward(h: Hauler) -> int:
	return 100 + roundi(h.load * Economy.GOODS[h.good][1] * 0.15)


func _tell(text: String) -> void:
	news.append(text)
	if news.size() > 4:
		news.pop_front()


func save_to(cfg: ConfigFile) -> void:
	var list := []
	for h in haulers:
		list.append([h.name, h.faction, h.from, h.to, h.good, h.load, h.state, h.wait, h.progress, h.duration, h.grudge])
	cfg.set_value("trade", "haulers", list)
	cfg.set_value("trade", "raid_in", raid_in)
	cfg.set_value("trade", "news", news)


func load_from(cfg: ConfigFile) -> void:
	var list: Array = cfg.get_value("trade", "haulers", [])
	for i in mini(list.size(), haulers.size()):
		var h := haulers[i]
		var row: Array = list[i]
		h.name = row[0]
		h.faction = row[1]
		h.from = row[2]
		h.to = row[3]
		h.good = row[4]
		h.load = row[5]
		# An attack is not picked up again where it was left.
		h.state = State.ROUTE if row[6] == State.ATTACKED else row[6]
		h.wait = row[7]
		h.progress = row[8]
		h.duration = row[9]
		h.grudge = row[10]
	raid_in = cfg.get_value("trade", "raid_in", FIRST_RAID)
	news.assign(cfg.get_value("trade", "news", []))
