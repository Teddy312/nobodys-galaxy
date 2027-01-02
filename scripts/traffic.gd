## The other ships at the station: who is parked where, who is coming and going.
## Positions are measured from the entrance, like Docking. No scene code here.
class_name Traffic
extends RefCounted

enum State { PARKED, LEAVING, AWAY, ARRIVING }

const KINDS := 4                              ## shuttle, fighter, freighter, hauler
const RADIUS := [7.0, 7.0, 13.0, 16.0]
const SHIPS := 34
const SPARE_PADS := 2                       ## kept empty, so there is always one for you
## Shuttles and escorts nobody keeps account of come and go by themselves.
const LOCAL_KINDS := 2
const LOCAL_IN := 0.6                        ## share of them on a pad as you arrive
const CRUISE := 34.0                          ## speed out in the open
const HOVER := 12.0                           ## speed when lifting and settling
const RUN := 200.0                            ## speed well clear of the station
const CLEAR := 650.0                          ## this far out from the entrance is well clear
## How far out ships light their drives when leaving, and drop out when arriving.
const JUMP_NEAR := 2200.0
const JUMP_FAR := 3200.0
const FLEE := [70.0, 78.0, 52.0, 44.0]      ## top speed of each kind under attack
const LABELS := ["SHUTTLE", "ESCORT", "FREIGHTER", "HAULER"]
## Kestrel is the Combine's, so most of its callers are too.
const CALLERS := [1, 1, 2, 1, 0, 1, 4, 1, 2, 1, 3]
const NAMES := ["DAWN", "LEDGER", "MARGIN", "PATIENCE", "SPARROW", "TALLY", "AMBER", "VESTA", "HOPE",
	"ODDS", "LANTERN", "BRIAR", "CINDER", "ROOK", "PROFIT", "MERCY", "HALCYON", "WREN", "SABLE", "ORCHID"]


class Ship:
	var kind := 0
	var miner := false              ## it wears the mining ship's shape
	var state := State.PARKED
	var pad := -1
	var wait := 0.0
	var position := Vector3.ZERO     ## where it is, a hub's turn included
	var basis := Basis.IDENTITY
	var at := Vector3.ZERO           ## the same in the hangar's own frame
	var facing := Basis.IDENTITY
	var path := PackedVector3Array()
	var leg := 0
	var speed := 0.0
	var faction := 1
	var name := ""
	var fleeing := false
	var id := -1                     ## the market's ship this is, or -1 for nobody
	var phase := ""                  ## what the market last said it was doing
	var key := ""                    ## which local craft this is (see Market.local_ship)
	var guard := false               ## a warship or guard boat keeping watch
	var navy := -1                   ## and the navy's ship it is, if it is one


var real := false                             ## freight comes and goes only as sync() says
var ships: Array[Ship] = []
var layout: Port                              ## the hangar; null until a station is given
var turn := Basis.IDENTITY                    ## how far a hub's drum has gone round
var _taken := {}                              ## pad -> true
var _rng := RandomNumberGenerator.new()


func _init(seed := 11) -> void:
	_rng.seed = seed
	for i in SHIPS:
		var ship := Ship.new()
		ship.kind = i % KINDS
		ship.faction = CALLERS[i % CALLERS.size()]
		ship.name = "%s %d" % [NAMES[i % NAMES.size()], 2 + (i * 7) % 90]
		ships.append(ship)
		if i % 4 == 3:
			ship.state = State.AWAY
			ship.wait = _rng.randf_range(0.0, 8.0)
		else:
			_settle(ship, _free_pad())
			ship.wait = _rng.randf_range(1.0, 45.0)
	# Start in the middle of the day: some are already on the way.
	for i in 900:
		step(1.0 / 15.0)
	_berth_neighbours()


## Moves the traffic to another kind of hangar. Ships find places in the new one.
func use(design: Port) -> void:
	if design == layout:
		return
	# With none given yet, the ships sit as in a station.
	var same := design.hub() == (layout != null and layout.hub())
	layout = design
	turn = Basis.IDENTITY
	if same:
		return
	_taken.clear()
	for ship in ships:
		ship.fleeing = false
		ship.speed = 0.0
		ship.pad = -1
		if ship.state == State.AWAY:
			continue
		_settle(ship, _free_pad())
		ship.wait = _rng.randf_range(1.0, 45.0)


## A few ships sit close to where the player parks, and leave while you watch.
func _berth_neighbours() -> void:
	var wishes := [10, 9, 5]
	var next := 0
	for ship in ships:
		if next == wishes.size():
			return
		if ship.state == State.AWAY and not _taken.has(wishes[next]):
			_settle(ship, wishes[next])
			ship.wait = 15.0 + next * 20.0
			next += 1
	# Too few were away: move parked ones over.
	for ship in ships:
		if next == wishes.size():
			return
		if ship.state == State.PARKED and not ship.pad in wishes and not _taken.has(wishes[next]):
			_taken.erase(ship.pad)
			_settle(ship, wishes[next])
			ship.wait = 15.0 + next * 20.0
			next += 1


func taken(pad: int) -> bool:
	return _taken.has(pad)


## Reserves a pad for the player: the first free one on the wish list, or any.
func claim(wishes: Array) -> int:
	for pad in wishes:
		if not _taken.has(pad):
			_taken[pad] = true
			return pad
	var pad := _free_pad(0)
	_taken[pad] = true
	return pad


func release(pad: int) -> void:
	_taken.erase(pad)


func moving() -> int:
	var count := 0
	for ship in ships:
		if ship.state == State.LEAVING or ship.state == State.ARRIVING:
			count += 1
	return count


func docked_count() -> int:
	var count := 0
	for ship in ships:
		if ship.state == State.PARKED:
			count += 1
	return count


## Another system: other people's ships call at its station.
func belong(owner: int, system: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d ships" % system)
	for i in ships.size():
		var ship := ships[i]
		var caller: int = CALLERS[i % CALLERS.size()]
		ship.faction = owner if caller == Faction.Culture.COMBINE else caller
		ship.name = "%s %d" % [NAMES[rng.randi() % NAMES.size()], rng.randi_range(2, 91)]
		ship.fleeing = false


## Makes the station's ships the ones the market has here: see Market.at_port. With
## `instant` you have just come in, and the docked ones are already on their pads.
func sync(rows: Array, instant := false) -> void:
	var by_id := {}
	for row: Dictionary in rows:
		by_id[row.id] = row
	var wishes := [10, 9, 5]     ## the pads beside where you park fill first
	for ship in ships:
		if instant:
			if ship.pad >= 0:
				_taken.erase(ship.pad)
				ship.pad = -1
			ship.state = State.AWAY
			ship.id = -1
			ship.fleeing = false
			ship.speed = 0.0
			_show(ship)
		elif ship.id >= 0 and not by_id.has(ship.id):
			if ship.state == State.PARKED:
				_depart(ship)
			if ship.state == State.AWAY or ship.state == State.LEAVING:
				ship.id = -1
	var bound := {}
	for ship in ships:
		if ship.id >= 0:
			bound[ship.id] = ship
	for row: Dictionary in rows:
		var ship: Ship = bound.get(row.id)
		if ship == null:
			if row.phase == "out":
				continue
			# A miner is a freighter to look at, a trader a freighter or a hauler.
			var kind: int = row.get("kind", 2 if row.job == Market.Job.MINER else 2 + row.id % 2)
			for other in ships:
				if other.id < 0 and other.state == State.AWAY and (ship == null or other.kind == kind):
					ship = other
					if other.kind == kind:
						break
			if ship == null:
				continue
			ship.id = row.id
			ship.phase = ""
		ship.name = row.name
		ship.faction = row.faction
		ship.miner = row.job == Market.Job.MINER
		ship.key = ""
		if row.phase == "out":
			if ship.state == State.PARKED:
				_depart(ship)
		elif ship.state == State.AWAY and ship.phase != row.phase and ship.phase != "docked":
			if instant and row.phase == "docked":
				var pad := -1
				while not wishes.is_empty() and pad < 0:
					var wish: int = wishes.pop_front()
					if not _taken.has(wish):
						pad = wish
				if pad < 0:
					pad = _free_pad()
				if pad >= 0:
					_settle(ship, pad)
			else:
				_arrive(ship)
		ship.phase = row.phase


## The shuttle and escort places are taken by the system's local craft: `who` gives
## number i of them, or nothing while it is being replaced. With `instant` you have
## just come in, and some are parked while the rest are on their way.
func crew(who: Callable, instant := false) -> void:
	for i in ships.size():
		var ship := ships[i]
		if ship.id >= 0 or ship.kind >= LOCAL_KINDS or (ship.state != State.AWAY and ship.key == ""):
			continue
		var row: Dictionary = who.call(i)
		var newcomer := ship.key == ""
		ship.key = row.get("key", "")
		if row.is_empty():
			# Nobody has this place. As you arrive, its pad is empty.
			if instant and ship.state != State.AWAY:
				if ship.pad >= 0:
					_taken.erase(ship.pad)
				ship.pad = -1
				ship.state = State.AWAY
				ship.wait = 5.0
			continue
		ship.name = row.name
		ship.faction = row.faction
		ship.miner = false
		if ship.state != State.AWAY or not (instant or newcomer):
			continue
		if not instant:
			ship.wait = _rng.randf_range(5.0, 60.0)
			continue
		var pad := _free_pad() if _rng.randf() < LOCAL_IN else -1
		if pad >= 0:
			_settle(ship, pad)
			ship.wait = _rng.randf_range(2.0, 60.0)
		else:
			ship.wait = _rng.randf_range(1.0, 40.0)


## Under attack: drop everything and run for open space.
func flee(ship: Ship) -> void:
	if ship.fleeing or ship.state == State.AWAY:
		return
	if ship.pad >= 0:
		_taken.erase(ship.pad)
		ship.pad = -1
	ship.fleeing = true
	ship.state = State.LEAVING
	ship.path = PackedVector3Array([ship.at, _jump_point(-1.0 if ship.at.x < 0.0 else 1.0)])
	ship.leg = 1


## Shot down. Another ship takes its place in the traffic later.
func destroy(ship: Ship) -> void:
	if ship.pad >= 0:
		_taken.erase(ship.pad)
		ship.pad = -1
	ship.state = State.AWAY
	ship.fleeing = false
	ship.speed = 0.0
	ship.wait = _rng.randf_range(60.0, 140.0)
	ship.name = "%s %d" % [NAMES[_rng.randi() % NAMES.size()], _rng.randi_range(2, 91)]


func step(delta: float) -> void:
	for ship in ships:
		match ship.state:
			State.PARKED:
				if not real or _local(ship):
					ship.wait -= delta
				if ship.wait <= 0.0:
					_depart(ship)
			State.AWAY:
				if not real or _local(ship):
					ship.wait -= delta
				if ship.wait <= 0.0:
					_arrive(ship)
			_:
				_move(ship, delta)
		_show(ship)


## Sets a ship down somewhere in the hangar's frame.
func put(ship: Ship, at: Vector3) -> void:
	ship.at = at
	_show(ship)


func _show(ship: Ship) -> void:
	ship.position = turn * ship.at
	ship.basis = turn * ship.facing


func _pads() -> int:
	return Docking.pads(layout)


func _free_pad(spare := SPARE_PADS) -> int:
	var free := []
	for i in _pads():
		if not _taken.has(i):
			free.append(i)
	return -1 if free.size() <= spare else free[_rng.randi() % free.size()]


func _local(ship: Ship) -> bool:
	return ship.id < 0 and ship.key != ""


func _pad_at(pad: int) -> Vector3:
	return layout.pad_at(pad) if layout != null else Docking.plain_pad(pad)


func _up(pad: int) -> Vector3:
	return layout.pad_up(pad) if layout != null else Vector3.UP


func _tunnel() -> float:
	return layout.tunnel if layout != null else 90.0


func _rest(pad: int, kind: int) -> Vector3:
	return _pad_at(pad) + _up(pad) * (3.5 if kind < 2 else 7.5)


## Above its pad, clear of the sheds, on the way between the pad and the lane.
func _over(pad: int) -> Vector3:
	var at := _pad_at(pad)
	if layout != null and layout.hub():
		return at + _up(pad) * _rng.randf_range(60.0, 120.0)
	return Vector3(at.x, _rng.randf_range(-22.0, 6.0), at.z)


func _settle(ship: Ship, pad: int) -> void:
	_taken[pad] = true
	ship.pad = pad
	ship.state = State.PARKED
	ship.wait = _rng.randf_range(8.0, 50.0)
	ship.at = _rest(pad, ship.kind)
	if layout != null and layout.hub():
		ship.facing = Basis.looking_at(Vector3(0, 0, -1 if pad % 2 == 0 else 1), _up(pad))
	else:
		ship.facing = Basis(Vector3.UP, 0.0 if pad % 4 < 2 else PI) * Basis(Vector3.UP, -PI / 2.0)
	_show(ship)


## A spot far out in front where a drive catches or lets go; side is -1 or 1.
func _jump_point(side: float) -> Vector3:
	return Vector3(side * _rng.randf_range(300.0, 1600.0), _rng.randf_range(-400.0, 900.0), -_rng.randf_range(JUMP_NEAR, JUMP_FAR))


## Outgoing ships use one side of the entrance and incoming ones the other, above the middle.
func _depart(ship: Ship) -> void:
	var up := _over(ship.pad)
	var side := -32.0
	ship.path = PackedVector3Array([ship.at, up,
		Vector3(side, 11, _tunnel() + 50), Vector3(side, 11, -30),
		Vector3(_rng.randf_range(-500, -150), _rng.randf_range(-80, 200), -700), _jump_point(-1.0)])
	ship.leg = 1
	ship.state = State.LEAVING


func _arrive(ship: Ship) -> void:
	var pad := _free_pad()
	if pad < 0:
		ship.wait = 3.0
		return
	_taken[pad] = true
	ship.pad = pad
	var rest := _rest(pad, ship.kind)
	var side := 32.0
	ship.at = _jump_point(1.0)
	var approach := Vector3(_rng.randf_range(150, 500), _rng.randf_range(-80, 200), -700)
	ship.path = PackedVector3Array([ship.at, approach, Vector3(side, 11, -30), Vector3(side, 11, _tunnel() + 50),
		_over(pad), rest])
	ship.leg = 1
	ship.state = State.ARRIVING
	ship.facing = Basis.looking_at((ship.path[1] - ship.at).normalized())
	# Out of cruise, still carrying speed.
	ship.speed = RUN


func _move(ship: Ship, delta: float) -> void:
	var target := ship.path[ship.leg]
	var off := target - ship.at
	# Straight off the pad and onto it is done gently.
	var gentle := (ship.state == State.LEAVING and ship.leg == 1 and not ship.fleeing) \
		or (ship.state == State.ARRIVING and ship.leg == ship.path.size() - 1)
	var wanted := HOVER if gentle else CRUISE
	var brake := 30.0
	if target.z < -400.0 or ship.at.z < -400.0:
		wanted = CRUISE * 3.0
	if ship.at.z < -CLEAR:
		wanted = RUN
		brake = 80.0
	if ship.fleeing:
		wanted = FLEE[ship.kind]
		brake = 30.0
	ship.speed = move_toward(ship.speed, wanted, delta * brake)
	var step := ship.speed * delta
	if off.length() > 0.5:
		var up := Vector3.UP
		if layout != null and layout.hub() and ship.pad >= 0 and ship.at.z > layout.tunnel:
			up = _up(ship.pad)
		var flat := off - up * off.dot(up) * 0.7
		if not gentle and flat.length() > 0.1 and absf(flat.normalized().dot(up)) < 0.99:
			var heading := Basis.looking_at(flat.normalized(), up)
			ship.facing = Basis(ship.facing.get_rotation_quaternion().slerp(heading.get_rotation_quaternion(), minf(delta * 3.0, 1.0)))
	if off.length() > step:
		ship.at += off / off.length() * step
		return
	ship.at = target
	ship.leg += 1
	# A leaving ship's pad is free as soon as it has lifted off it.
	if ship.state == State.LEAVING and ship.leg == 2:
		_taken.erase(ship.pad)
		ship.pad = -1
	if ship.leg < ship.path.size():
		return
	ship.speed = 0.0
	if ship.state == State.ARRIVING:
		var facing := ship.facing
		_settle(ship, ship.pad)
		ship.facing = facing
	else:
		ship.state = State.AWAY
		ship.fleeing = false
		ship.wait = _rng.randf_range(1.0, 8.0)
