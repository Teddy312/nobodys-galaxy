## The other ships at the station: who is parked where, who is coming and going.
## Positions are measured from the entrance, like Docking. No scene code here.
class_name Traffic
extends RefCounted

enum State { PARKED, LEAVING, AWAY, ARRIVING }

const KINDS := 4                              ## shuttle, fighter, freighter, hauler
const RADIUS := [7.0, 7.0, 13.0, 16.0]
const SHIPS := 22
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
	var state := State.PARKED
	var pad := -1
	var wait := 0.0
	var position := Vector3.ZERO
	var basis := Basis.IDENTITY
	var path := PackedVector3Array()
	var leg := 0
	var speed := 0.0
	var faction := 1
	var name := ""
	var fleeing := false


var ships: Array[Ship] = []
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
	var pad := _free_pad()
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


## Under attack: drop everything and run for open space.
func flee(ship: Ship) -> void:
	if ship.fleeing or ship.state == State.AWAY:
		return
	if ship.pad >= 0:
		_taken.erase(ship.pad)
		ship.pad = -1
	ship.fleeing = true
	ship.state = State.LEAVING
	ship.path = PackedVector3Array([ship.position, _jump_point(-1.0 if ship.position.x < 0.0 else 1.0)])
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
				ship.wait -= delta
				if ship.wait <= 0.0:
					_depart(ship)
			State.AWAY:
				ship.wait -= delta
				if ship.wait <= 0.0:
					_arrive(ship)
			_:
				_move(ship, delta)


func _free_pad() -> int:
	var free := []
	for i in Docking.pad_count():
		if not _taken.has(i):
			free.append(i)
	return -1 if free.is_empty() else free[_rng.randi() % free.size()]


func _rest(pad: int, kind: int) -> Vector3:
	return Docking.pad_at(pad) + Vector3(0, 3.5 if kind < 2 else 7.5, 0)


func _settle(ship: Ship, pad: int) -> void:
	_taken[pad] = true
	ship.pad = pad
	ship.state = State.PARKED
	ship.wait = _rng.randf_range(8.0, 50.0)
	ship.position = _rest(pad, ship.kind)
	ship.basis = Basis(Vector3.UP, 0.0 if ship.pad % 4 < 2 else PI) * Basis(Vector3.UP, -PI / 2.0)


## A spot far out in front where a drive catches or lets go; side is -1 or 1.
func _jump_point(side: float) -> Vector3:
	return Vector3(side * _rng.randf_range(300.0, 1600.0), _rng.randf_range(-400.0, 900.0), -_rng.randf_range(JUMP_NEAR, JUMP_FAR))


## Outgoing ships use one side of the entrance and incoming ones the other, above the middle.
func _depart(ship: Ship) -> void:
	var up := Vector3(ship.position.x, _rng.randf_range(-22.0, 6.0), ship.position.z)
	var side := -32.0
	ship.path = PackedVector3Array([ship.position, up,
		Vector3(side, 11, Docking.TUNNEL + 50), Vector3(side, 11, -30),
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
	ship.position = _jump_point(1.0)
	var approach := Vector3(_rng.randf_range(150, 500), _rng.randf_range(-80, 200), -700)
	ship.path = PackedVector3Array([ship.position, approach, Vector3(side, 11, -30), Vector3(side, 11, Docking.TUNNEL + 50),
		Vector3(rest.x, _rng.randf_range(-22.0, 6.0), rest.z), rest])
	ship.leg = 1
	ship.state = State.ARRIVING
	ship.basis = Basis.looking_at((ship.path[1] - ship.position).normalized())
	# Out of cruise, still carrying speed.
	ship.speed = RUN


func _move(ship: Ship, delta: float) -> void:
	var target := ship.path[ship.leg]
	var off := target - ship.position
	# Straight up and down is done gently.
	var gentle := Vector2(off.x, off.z).length() < 1.0
	var wanted := HOVER if gentle else CRUISE
	var brake := 30.0
	if target.z < -400.0 or ship.position.z < -400.0:
		wanted = CRUISE * 3.0
	if ship.position.z < -CLEAR:
		wanted = RUN
		brake = 80.0
	if ship.fleeing:
		wanted = FLEE[ship.kind]
		brake = 30.0
	ship.speed = move_toward(ship.speed, wanted, delta * brake)
	var step := ship.speed * delta
	if off.length() > 0.5:
		var flat := Vector3(off.x, off.y * 0.3, off.z)
		if not gentle and flat.length() > 0.1:
			var heading := Basis.looking_at(flat.normalized())
			ship.basis = Basis(ship.basis.get_rotation_quaternion().slerp(heading.get_rotation_quaternion(), minf(delta * 3.0, 1.0)))
	if off.length() > step:
		ship.position += off / off.length() * step
		return
	ship.position = target
	ship.leg += 1
	# A leaving ship's pad is free as soon as it has lifted off it.
	if ship.state == State.LEAVING and ship.leg == 2:
		_taken.erase(ship.pad)
		ship.pad = -1
	if ship.leg < ship.path.size():
		return
	ship.speed = 0.0
	if ship.state == State.ARRIVING:
		var basis := ship.basis
		_settle(ship, ship.pad)
		ship.basis = basis
	else:
		ship.state = State.AWAY
		ship.fleeing = false
		ship.wait = _rng.randf_range(1.0, 8.0)
