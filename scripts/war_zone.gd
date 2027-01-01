## A whole system at war. While the pilot is in it, patrols clash, convoys are raided
## and stations are attacked whether they join in or not; where an enemy fleet has
## come, the system is besieged and can change hands. What nobody is there to see is
## settled by the numbers, and what the pilot flies into is fought ship by ship (see
## Battle). Every ship lost comes out of a real navy. No scene or input code here.
class_name WarZone
extends RefCounted

const LIFE := {"clash": 120.0, "raid": 110.0, "assault": 170.0, "storm": 240.0}
## How far each moves the siege towards the system falling (won by the attackers)
## or being relieved (won by the defenders).
const WEIGHT := {"clash": 0.07, "raid": 0.08, "assault": 0.17, "storm": 1.0}
const MOST_SIEGE := 3       ## fights going on at once under siege
const MOST_BORDER := 2      ## and where the war is only next door
const GAP_SIEGE := [25.0, 55.0]
const GAP_BORDER := [90.0, 180.0]
const START := 0.5
const FALLS := 0.8           ## this far gone, the fleets go in for the station
const LONGEST := 1500.0     ## a siege still undecided by then is forced to an end
const EAGER := 1.15         ## the side that came looking for the fight sends a few more
const GUNS := 3.0           ## what a station's own guns are worth in its defence
const NOBODY := -1

var history: History
var zones := {}             ## system -> what is going on there, as saved
var system := -1
var engaged := -1           ## the action the pilot is in, which waits for them
var _rng := RandomNumberGenerator.new()


func _init(its_history: History, seed_value := 0) -> void:
	history = its_history
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


## Whether a place in a system is one of the fights.
static func war_site(name: String) -> bool:
	return name == "front" or name.begins_with("war:")


## What is going on where the pilot is, or {} in a system at peace.
func here() -> Dictionary:
	return zones.get(system, {})


func actions() -> Array:
	return here().get("actions", [])


func action(id: int) -> Dictionary:
	for a: Dictionary in actions():
		if a.id == id:
			return a
	return {}


func besieged() -> bool:
	return here().get("siege", false)


## The fight that matters most just now: the storm, an assault, else the oldest.
func main_action() -> Dictionary:
	var best := {}
	var rank := {"storm": 3, "assault": 2, "clash": 1, "raid": 1}
	for a: Dictionary in actions():
		if best.is_empty() or rank[a.kind] > rank[best.kind]:
			best = a
	return best


## Who holds a gate next to this system and is at war with its owner, or is raiding it.
static func foe_of(its_history: History, atlas: Atlas, at: int) -> int:
	var holder := atlas.holder(at)
	if holder < 0:
		return NOBODY
	var f: Faction = its_history.sim.factions[holder]
	for other: int in atlas.gates(at):
		var o := atlas.holder(other)
		if o >= 0 and f.wars.has(o):
			return o
	var raider: int = its_history.raided().get(at, NOBODY)
	return raider if raider != holder else NOBODY


## Keeps the war here true to the galaxy. `front` is the fleet that has come to this
## system (see History.fronts), or {}; `foe` a power with no fleet here but close by.
## `stations` are the places that can be attacked. Returns what has happened.
func update(at: int, front: Dictionary, holder: int, foe: int, stations: Array, gates: Array) -> Array:
	var events: Array = []
	system = at
	var zone: Dictionary = zones.get(at, {})
	var att := int(front.att) if not front.is_empty() else foe
	var siege := not front.is_empty()
	if holder < 0 or att < 0 or att == holder:
		if not zone.is_empty():
			zones.erase(at)
			engaged = -1
			if zone.holder == holder:
				events.append({"what": "peace"})
		return events
	if zone.is_empty() or zone.att != att or zone.holder != holder or zone.siege != siege \
			or (siege and zone.fleet != front.id):
		# A side taken in one war here stands while the same two are at it.
		var side: int = zone.get("side", NOBODY)
		if side != att and side != holder:
			side = NOBODY
		zone = {"att": att, "holder": holder, "siege": siege, "fleet": int(front.get("id", NOBODY)),
			"balance": START, "age": 0.0, "wait": 0.0, "no": int(zone.get("no", 0)), "side": side, "actions": []}
		zones[at] = zone
		engaged = -1
		# You arrive in the middle of it, not before it.
		var first: Array = ["clash", "raid"] if siege else ["clash"]
		# Strong enough, the defenders meet a fleet at the gate it came in by; else
		# they wait for it at the station.
		var met := ""
		var fleet := history._fleet(zone.fleet) if siege else null
		if fleet != null:
			var way := history.atlas.route(fleet.from, at)
			var from: int = way[-2] if way.size() > 1 else fleet.from
			if gates.has("gate:%d" % from) and Warship.total(history.sim.posted(history.sim.factions[holder], at)) >= fleet.ships * 0.5:
				met = "gate:%d" % from
		for kind: String in first:
			events.append_array(_start(kind, stations, gates, met if kind == "clash" else ""))
		# Some way through already, so that they do not all end together.
		for i in zone.actions.size():
			zone.actions[i].age = LIFE[zone.actions[i].kind] * (0.25 * i)
		zone.wait = _gap()
	zone.stations = stations.duplicate()
	zone.gates = gates.duplicate()
	return events


## Time passes in the war here. Returns what has happened: {"what", ...}.
func step(delta: float) -> Array:
	var events: Array = []
	var zone := here()
	if zone.is_empty():
		return events
	zone.age += delta
	for a: Dictionary in actions().duplicate():
		if a.id == engaged:
			continue
		a.age += delta
		if a.age >= LIFE[a.kind]:
			events.append_array(_by_numbers(a))
			if here().is_empty():
				return events
	zone.wait -= delta
	var storming: bool = actions().any(func(a: Dictionary) -> bool: return a.kind == "storm")
	if not storming and zone.siege and (zone.balance >= FALLS or (zone.age > LONGEST and zone.balance >= START)):
		events.append_array(_start("storm", zone.stations, zone.gates))
	elif not storming and zone.siege and (zone.balance <= 0.0 or zone.age > LONGEST):
		events.append_array(_end(2))
	elif not storming and zone.wait <= 0.0 and actions().size() < (MOST_SIEGE if zone.siege else MOST_BORDER):
		zone.wait = _gap()
		events.append_array(_start(_pick_kind(), zone.stations, zone.gates))
	return events


func _gap() -> float:
	var gap: Array = GAP_SIEGE if besieged() else GAP_BORDER
	return _rng.randf_range(gap[0], gap[1])


func _pick_kind() -> String:
	var zone := here()
	var roll := _rng.randf()
	# The nearer the system is to falling, the more they go for the stations.
	if zone.siege and roll < 0.2 + 0.5 * clampf(zone.balance, 0.0, 1.0) \
			and not actions().any(func(a: Dictionary) -> bool: return a.kind == "assault"):
		return "assault"
	return "raid" if _rng.randf() < 0.45 else "clash"


## [corvettes, frigates, capital ships] that each side has to draw on here: what has
## really come, and what is really posted. Without a fleet, the raiders come over from
## the systems next door.
func _stock() -> Array:
	var zone := here()
	var fleet := history._fleet(zone.fleet) if zone.siege else null
	var att: Array = [0, 0, 0]
	if fleet != null:
		att = Warship.count(fleet.hulls)
	else:
		var foe: Faction = history.sim.factions[zone.att]
		var near: Array = []
		for other: int in history.atlas.gates(system):
			if other < history.sim.map.stars.size():
				near.append_array(history.sim.posted(foe, other))
		att = Warship.count(near)
	return [att, Warship.count(history.sim.posted(history.sim.factions[zone.holder], system))]


func _start(kind: String, stations: Array, gates: Array, at_gate := "") -> Array:
	var zone := here()
	var stock := _stock()
	var att: Array
	var def: Array
	var reserves: Array = [[0, 0, 0], [0, 0, 0]]
	if kind == "storm":
		# Everything that is here goes in: nothing more is coming that has not set out.
		att = stock[0]
		def = stock[1]
		# Everything else stops: this is the fight that counts.
		zone.actions = zone.actions.filter(func(a: Dictionary) -> bool: return a.id == engaged)
	else:
		var sizes: Array = {"clash": [[5, 8], [4, 7]], "raid": [[5, 7], [3, 5]], "assault": [[11, 15], [5, 8]]}[kind]
		# The side with more ships at hand sends more of them.
		var press := clampf(sqrt(_strength(history.navy(zone.att)) / maxf(_strength(history.navy(zone.holder)), 1.0)), 0.8, 1.25) * EAGER
		att = [roundi(_rng.randi_range(sizes[0][0], sizes[0][1]) * press), 0, 0]
		def = [_rng.randi_range(sizes[1][0], sizes[1][1]), 0, 0]
		if kind == "assault":
			att[1] = 1 if _rng.randf() < 0.6 else 0
		elif kind == "clash" and _rng.randf() < 0.25:
			att[1] = 1
			def[1] = 1
		# With hardly a fighter left, a frigate has to go instead.
		if stock[0][0] < 3 and stock[0][1] > 0:
			att[1] = maxi(att[1], 1)
		if stock[1][0] < 3 and stock[1][1] > 0:
			def[1] = maxi(def[1], 1)
		# Nobody sends ships they do not have.
		for i in 3:
			att[i] = mini(att[i], stock[0][i])
			def[i] = mini(def[i], stock[1][i])
	if _total(att) == 0 or _total(def) == 0:
		if kind == "storm":
			return _end(1 if _total(att) > 0 else 2)
		# Nobody left to fight with: a siege cannot go on, or nothing stands in its way.
		if zone.siege and zone.actions.is_empty():
			if _total(att) == 0:
				return _end(2)
			zone.balance = FALLS
		return []
	var place := at_gate
	var taken: Array = zone.actions.map(func(a: Dictionary) -> String: return a.place)
	if kind == "assault" or kind == "storm":
		var open: Array = stations.filter(func(s: String) -> bool: return kind == "storm" or not taken.has(s))
		if open.is_empty():
			return []
		# The storm goes for the station that runs the system.
		place = open[0] if kind == "storm" else open[_rng.randi() % open.size()]
	elif kind == "raid" and not gates.is_empty():
		place = gates[_rng.randi() % gates.size()]
	zone.no += 1
	var a := {"id": zone.no, "kind": kind, "place": place, "att": att.duplicate(), "def": def.duplicate(),
		"reserves": reserves, "age": 0.0, "seed": _rng.randi() % 100000}
	zone.actions.append(a)
	return [{"what": "start", "action": a}]


func _front() -> Dictionary:
	for f: Dictionary in history.fronts(0.0):
		if f.id == here().get("fleet", NOBODY):
			return f
	return {}


static func _total(force: Array) -> int:
	return force[0] + force[1] + force[2]


static func _strength(force: Array) -> float:
	return force[0] + 3.0 * force[1] + 9.0 * force[2]


## Nobody was there to see it: the numbers decide, and take their toll.
func _by_numbers(a: Dictionary) -> Array:
	var att := _strength(a.att)
	var def := _strength(a.def) + (GUNS if a.kind == "assault" or a.kind == "storm" else 0.0)
	var odds := att * att / maxf(att * att + def * def, 0.001)
	var winner := 1 if _rng.randf() < odds else 2
	var down: Array = [[0, 0, 0], [0, 0, 0]]
	for side in 2:
		var share := _rng.randf_range(0.05, 0.2) if side == winner - 1 else _rng.randf_range(0.3, 0.55)
		var force: Array = a.att if side == 0 else a.def
		for i in 3:
			down[side][i] = mini(force[i], int(force[i] * share + _rng.randf()))
	lose(a.id, down[0], down[1])
	return finish(a.id, winner)


## Ships of an action destroyed: [corvettes, frigates, capital ships] of each side.
## They were real ships of a real navy.
func lose(id: int, att_down: Array, def_down: Array) -> void:
	var a := action(id)
	var zone := here()
	if a.is_empty():
		return
	for i in 3:
		a.att[i] = maxi(a.att[i] - att_down[i], 0)
		a.def[i] = maxi(a.def[i] - def_down[i], 0)
	if zone.siege:
		history.casualties(zone.fleet, zone.holder, att_down, def_down)
	else:
		history.losses(zone.att, att_down)
		history.losses(zone.holder, def_down, system)


## An action is over: side 1 (the attackers) or 2 (the defenders) won it.
func finish(id: int, winner: int) -> Array:
	var a := action(id)
	var zone := here()
	if a.is_empty():
		return []
	zone.actions.erase(a)
	if engaged == id:
		engaged = -1
	var events: Array = [{"what": "over", "action": a, "winner": winner}]
	if a.kind == "storm":
		events.append_array(_end(winner))
	elif zone.siege:
		zone.balance += WEIGHT[a.kind] * (1.0 if winner == 1 else -1.0)
	return events


## The siege is decided: the system falls, or holds.
func _end(winner: int) -> Array:
	var zone := here()
	zones.erase(system)
	engaged = -1
	history.settle(zone.fleet, winner == 1)
	return [{"what": "decided", "winner": zone.att if winner == 1 else zone.holder,
		"loser": zone.holder if winner == 1 else zone.att, "fleet": zone.fleet, "side": zone.side, "taken": winner == 1}]
