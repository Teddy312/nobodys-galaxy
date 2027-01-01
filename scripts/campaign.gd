## War fleets on the move. A fleet gathers at its base, flies out through the gate and
## across to its target, and nothing happens there until it arrives. The defenders hear
## of it as it sets out and send what is near. Ships that lose fly home the same way.
## No scene code here.
class_name Campaign
extends RefCounted

const GATHER := 240.0        ## a fleet assembles at its base this long before it leaves
const SHORTEST := 600.0      ## the flight to the target: ten to twenty minutes of warning
const LONGEST := 1200.0
const SIEGE := 600.0         ## how long a fight nobody is there to see lasts
const HOP := 240.0           ## help and ships going home take this long through a gate
const HELP_REACH := 3        ## gates from which help is sent
const HELP_SOURCES := 10     ## and from no more systems than this
const HELP_SHARE := 0.9      ## of what is posted in each
const HELP_WANTED := 1.5      ## and how much they try to gather, against what is coming
const HUNTERS := 6           ## ships sent after a pilot who fires on a fleet
const FOLLOW := 3            ## and the jumps they will follow

var history: History
var sim: GalaxySim
## Told of things as they happen: [{"fleet", "star", "power"}], for the pilot.
var warnings: Array = []
var _rng := RandomNumberGenerator.new()


func _init(its_history: History) -> void:
	history = its_history
	sim = history.sim
	sim.marches = true
	_rng.randomize()


func step(clock: float) -> bool:
	var changed := false
	if not sim.marches:
		return false
	for fleet: GalaxySim.Fleet in sim.fleets.duplicate():
		if not sim.fleets.has(fleet):
			continue
		changed = _attack(fleet, clock) or changed
	for column: GalaxySim.Fleet in sim.columns.duplicate():
		if column.kind != GalaxySim.HUNT:
			_column(column, clock)
	return changed


func _attack(fleet: GalaxySim.Fleet, clock: float) -> bool:
	if fleet.out == 0.0:
		_schedule(fleet, clock + _rng.randf() * history.turn_length() * 0.5)
	var att := sim.factions[fleet.faction]
	var s := sim.map.stars[fleet.target]
	# Peace, or the system no longer theirs to take: back they go.
	if not att.alive or s.owner < 0 or not att.wars.has(s.owner):
		sim.fleets.erase(fleet)
		if clock < fleet.out:
			sim._come_home(fleet)
		else:
			sim._disband(fleet, where(fleet, clock).system, s.owner == att.id and fleet.landed)
		return false
	if not fleet.called and clock >= fleet.out:
		fleet.called = true
		_call_help(fleet, clock)
		history.warn_of(fleet)
		warnings.append({"fleet": fleet.id, "star": fleet.target, "power": fleet.faction, "def": s.owner})
	if not fleet.landed and clock >= fleet.land:
		fleet.landed = true
		for other: GalaxySim.Fleet in sim.fleets:
			# A second wave joins the first.
			if other != fleet and other.landed and other.target == fleet.target and other.faction == fleet.faction:
				other.hulls.append_array(fleet.hulls)
				other.ships += fleet.ships
				other.hunts = other.hunts or fleet.hunts
				sim.fleets.erase(fleet)
				return false
	# With the pilot there it is fought where they can see it.
	if fleet.landed and fleet.target != history.player_at and clock >= fleet.land + SIEGE:
		history.resolve(fleet)
		return true
	return false


func _schedule(fleet: GalaxySim.Fleet, gather_from: float) -> void:
	fleet.out = maxf(gather_from + GATHER, 1.0)
	fleet.land = fleet.out + _rng.randf_range(SHORTEST, LONGEST)
	fleet.left = sim.month


## Puts a fleet at its target this moment. For the debug menu and tests.
func land_now(fleet: GalaxySim.Fleet, clock: float) -> void:
	fleet.out = clock - SHORTEST
	fleet.land = clock
	fleet.called = true
	fleet.landed = true


## Sends a fleet on its way so that it arrives in `seconds`. For the debug menu.
func inbound(fleet: GalaxySim.Fleet, clock: float, seconds: float) -> void:
	fleet.out = clock - 1.0
	fleet.land = clock + seconds
	fleet.called = false


## What is near enough to help sets out, nearest first, until there are as many as
## are coming or there is nothing left to send.
func _call_help(fleet: GalaxySim.Fleet, clock: float) -> void:
	var s := sim.map.stars[fleet.target]
	var def := sim.factions[s.owner]
	var wanted := fleet.ships * HELP_WANTED - Warship.total(sim.posted(def, s.id))
	var sources := 0
	var far := {s.id: 0}
	var queue := [s.id]
	while not queue.is_empty() and wanted > 0.0:
		var id: int = queue.pop_front()
		if id != s.id and sim.map.stars[id].owner == def.id and sources < HELP_SOURCES:
			var there := sim.posted(def, id)
			var going: Array[Warship] = []
			going.assign(there.slice(0, ceili(there.size() * HELP_SHARE)))
			if not going.is_empty():
				_send_help(fleet, def, going, id, far[id], clock)
				wanted -= Warship.total(going)
				sources += 1
		if far[id] < HELP_REACH:
			for other: int in history.atlas.gates(id):
				if not far.has(other) and other < sim.map.stars.size():
					far[other] = far[id] + 1
					queue.append(other)
	# Still short: the capital sends half of what it keeps, however far off.
	if wanted > 0.0 and def.capital != s.id and not far.has(def.capital):
		var home := sim.posted(def, def.capital)
		var going: Array[Warship] = []
		going.assign(home.slice(0, home.size() / 2))
		if not going.is_empty():
			_send_help(fleet, def, going, def.capital, maxi(history.atlas.route(def.capital, s.id).size(), 1), clock)


func _send_help(attack: GalaxySim.Fleet, f: Faction, hulls: Array[Warship], from: int, hops: int, clock: float) -> void:
	sim.muster(f, hulls)
	var column := GalaxySim.Fleet.new()
	column.kind = GalaxySim.RELIEF
	column.faction = f.id
	column.from = from
	column.target = attack.target
	column.helps = attack.id
	column.left = sim.month
	column.out = clock
	column.land = clock + HOP * hops + _rng.randf_range(0.0, HOP)
	column.hulls = hulls
	column.ships = Warship.total(hulls)
	sim.fleet_no += 1
	column.id = sim.fleet_no
	sim.columns.append(column)


func _column(column: GalaxySim.Fleet, clock: float) -> void:
	if column.out == 0.0:
		column.out = clock
		column.land = clock + HOP * clampi(history.atlas.route(column.from, column.target).size(), 1, 5)
	if column.hulls.is_empty():
		sim.columns.erase(column)
		return
	if clock < column.land:
		return
	sim.columns.erase(column)
	var f := sim.factions[column.faction]
	if sim.map.stars[column.target].owner == f.id:
		for s: Warship in column.hulls:
			s.post = column.target
		sim._come_home(column)
	else:
		# Too late: it is somebody else's now.
		sim.march_home(f, column.hulls, column.target, f.capital)


## Where a fleet is: {"system", "prev", "next", "frac", "gathering", "landed"}. It
## spends an equal share of the flight in each system on its way, the last included.
func where(fleet: GalaxySim.Fleet, clock: float) -> Dictionary:
	var way: Array = [fleet.from] + history.atlas.route(fleet.from, fleet.target)
	if way[-1] != fleet.target:
		way.append(fleet.target)
	var gathering := clock < fleet.out
	var landed := fleet.out > 0.0 and clock >= fleet.land
	var along := 0.0 if gathering or fleet.land <= fleet.out else clampf((clock - fleet.out) / (fleet.land - fleet.out), 0.0, 0.999)
	var legs := along * way.size()
	var i := way.size() - 1 if landed else int(legs)
	return {"system": way[i], "prev": way[i - 1] if i > 0 else -1, "next": way[i + 1] if i + 1 < way.size() else -1,
		"frac": 1.0 if landed else legs - i, "gathering": gathering, "landed": landed}


## A fleet or column by its number.
func fleet(id: int) -> GalaxySim.Fleet:
	for f: GalaxySim.Fleet in sim.fleets + sim.columns:
		if f.id == id:
			return f
	return null


## One ship of a fleet or column, destroyed on the way: it never arrives.
func lose(id: int, ship: int) -> void:
	var f := fleet(id)
	if f == null:
		return
	var power := sim.factions[f.faction]
	for i in f.hulls.size():
		if f.hulls[i].id == ship:
			var worth: float = Warship.STRENGTH[f.hulls[i].kind]
			f.hulls.remove_at(i)
			f.ships = maxf(f.ships - worth, 0.0)
			power.away = maxf(power.away - worth, 0.0)
			power.lost += 1
			break
	if f.hulls.is_empty():
		sim.fleets.erase(f)
		sim.columns.erase(f)


## Fleet clocks move with the game's when a save is picked up or the months are forced.
func shift(by: float) -> void:
	for f: GalaxySim.Fleet in sim.fleets + sim.columns:
		if f.out != 0.0:
			f.out += by
			f.land += by


## The ships out after the pilot, or null. `left` is the system they were last in and
## `arrives` the jumps they will still follow.
func hunters() -> GalaxySim.Fleet:
	for f: GalaxySim.Fleet in sim.columns:
		if f.kind == GalaxySim.HUNT:
			return f
	return null


## A fleet that has been fired on sends some of its corvettes after the pilot, and
## remembers them. `keep` are ships that stay where they are to be seen.
func hunt(attacked: GalaxySim.Fleet, system: int, keep: Array) -> void:
	attacked.hunts = true
	var column := hunters()
	if column != null and column.faction != attacked.faction:
		return
	var have := 0 if column == null else column.hulls.size()
	var going: Array[Warship] = []
	for i in range(attacked.hulls.size() - 1, -1, -1):
		if have + going.size() >= HUNTERS:
			break
		var ship: Warship = attacked.hulls[i]
		if ship.kind == Warship.Kind.CORVETTE and not keep.has(ship.id):
			going.append(ship)
			attacked.hulls.remove_at(i)
			attacked.ships = maxf(attacked.ships - Warship.STRENGTH[ship.kind], 0.0)
	if going.is_empty():
		return
	if column == null:
		column = GalaxySim.Fleet.new()
		column.kind = GalaxySim.HUNT
		column.faction = attacked.faction
		column.from = attacked.from
		column.target = attacked.target
		column.left = system
		column.arrives = FOLLOW
		sim.fleet_no += 1
		column.id = sim.fleet_no
		sim.columns.append(column)
	column.hulls.append_array(going)
	column.ships += Warship.total(going)


## The pilot has gone to another system. Their hunters follow, though into space
## without gates only some can. Returns false if that loses them altogether.
func follow(system: int) -> bool:
	var column := hunters()
	if column == null or column.left == system:
		return true
	column.left = system
	column.arrives -= 1
	if column.arrives < 0:
		call_off()
		return false
	# Only those with a jump drive of their own, and that is few.
	if not history.atlas.settled(system) and column.land == 0.0:
		column.land = 1.0
		var able := maxi(column.hulls.size() / 3, 1)
		var rest: Array[Warship] = []
		rest.assign(column.hulls.slice(able))
		column.hulls.resize(able)
		column.ships = Warship.total(column.hulls)
		sim.march_home(sim.factions[column.faction], rest, column.target, sim.factions[column.faction].capital)
	return true


## The hunt is over: what is left of them goes home.
func call_off() -> void:
	var column := hunters()
	if column == null:
		return
	sim.columns.erase(column)
	var f := sim.factions[column.faction]
	sim.march_home(f, column.hulls, column.target, f.capital)
