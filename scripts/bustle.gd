## The everyday traffic of a settled system, out where you fly: ships dropping in to
## every station, outpost and gate near you, ships pulling away from them, and tugs,
## miners and customs boats working round them. Where the market has a ship just
## setting out or getting in, one of these is that ship. No scene code here.
class_name Bustle
extends RefCounted

enum Run { IN, OUT, ROUND }

const RANGE := 14000.0          ## anchors this close to you have their traffic about
const DROP := 16000.0           ## and lose it again this far off
## [ships, how close in they go, how far out they drop in or jump]
const STATION := [26, 700.0, 2600.0]
const GATE := [18, 40.0, 2200.0]
const OUTPOST := [12, 200.0, 1700.0]
const ENDS := 0.12              ## a market ship this near an end of its run is about there


class Craft:
	var ship: Traffic.Ship
	var anchor := ""
	var run := 0
	var time := 0.0
	var duration := 1.0
	var start := Vector3.ZERO     ## from the anchor
	var end := Vector3.ZERO
	var radius := 0.0             ## and for one going round: how far out, how high
	var height := 0.0
	var angle := 0.0
	var turn := 0.0               ## radians a second
	var wait := 0.0               ## shot down or run off: until another takes its place


var craft: Array[Craft] = []
var gone: Array = []             ## ships struck off in the last step, for whoever drew them
var ups: Dictionary = {}         ## anchors on a world's ground -> which way is up there
var _rng := RandomNumberGenerator.new()
var _busy := {}                  ## anchor -> true
var _used := {}                  ## market ship id -> true, while one of these is it


func _init(seed_value := 5) -> void:
	_rng.seed = seed_value


func clear() -> void:
	for c in craft:
		gone.append(c.ship)
	craft.clear()
	_busy.clear()
	_used.clear()


func ships() -> Array:
	var out: Array = []
	for c in craft:
		if c.ship.state != Traffic.State.AWAY:
			out.append(c.ship)
	return out


## `places` is anchor -> where it is, as you measure; `rows` the market's ships under
## way here (see Market.visible); `owner` whose system this is.
func step(delta: float, places: Dictionary, at: Vector3, owner: int, rows: Array) -> void:
	for name: String in _busy.keys():
		if not places.has(name) or at.distance_to(places[name]) > DROP:
			_busy.erase(name)
			for c in craft.filter(func(x: Craft) -> bool: return x.anchor == name):
				_strike(c)
	for name: String in places:
		if _busy.has(name) or at.distance_to(places[name]) > RANGE:
			continue
		_busy[name] = true
		var size: Array = _size(name)
		for i in int(size[0]):
			var c := Craft.new()
			c.anchor = name
			c.run = [Run.IN, Run.OUT, Run.IN, Run.OUT, Run.ROUND][i % 5]
			craft.append(c)
			_launch(c, places, owner, rows)
			# The system did not start when you got here.
			c.time = _rng.randf() * c.duration
	for c in craft:
		_move(c, delta, places, owner, rows)


static func _size(name: String) -> Array:
	if name.begins_with("gate:"):
		return GATE
	return OUTPOST if StarSystem.outpost(name) else STATION


func _strike(c: Craft) -> void:
	gone.append(c.ship)
	_used.erase(c.ship.id)
	craft.erase(c)


## Which way the lane from here to somewhere else lies.
func _lane(name: String, places: Dictionary) -> Vector3:
	var others: Array = places.keys().filter(func(n: String) -> bool: return n != name)
	var out := Vector3(1, 0, 0)
	if not others.is_empty():
		out = ((places[others[_rng.randi() % others.size()]] as Vector3) - places[name]).normalized()
	var spread := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1, 1))
	return (out + spread * 0.18).normalized()


## A ship for this run: a new record each time, so nothing carries over from the last.
func _launch(c: Craft, places: Dictionary, owner: int, rows: Array) -> void:
	if c.ship != null:
		gone.append(c.ship)
		_used.erase(c.ship.id)
	var ship := Traffic.Ship.new()
	c.ship = ship
	c.time = 0.0
	c.wait = 0.0
	ship.kind = _rng.randi() % Traffic.KINDS
	var caller: int = Traffic.CALLERS[_rng.randi() % Traffic.CALLERS.size()]
	ship.faction = owner if caller == Faction.Culture.COMBINE or _rng.randf() < 0.5 else caller
	ship.name = "%s %d" % [Traffic.NAMES[_rng.randi() % Traffic.NAMES.size()], _rng.randi_range(2, 91)]
	ship.state = Traffic.State.ARRIVING if c.run == Run.IN else Traffic.State.LEAVING
	for row: Variant in rows:
		var real := row as Market.Ship
		if c.run == Run.ROUND or _used.has(real.id) or real.mine or real.state != Trade.State.ROUTE or real.held:
			continue
		if (c.run == Run.OUT and real.from == c.anchor and real.progress < ENDS) \
				or (c.run == Run.IN and real.to == c.anchor and real.progress > 1.0 - ENDS):
			_used[real.id] = true
			ship.id = real.id
			ship.name = real.name
			ship.faction = Market.look(real)
			ship.miner = real.job == Market.Job.MINER
			ship.kind = 2 if ship.miner else 2 + real.id % 2
			break
	var size: Array = _size(c.anchor)
	if c.run == Run.ROUND:
		ship.miner = ship.miner or (StarSystem.outpost(c.anchor) and _rng.randf() < 0.6)
		c.radius = _rng.randf_range(float(size[1]) + 350.0, float(size[2]) * 0.6)
		c.height = _rng.randf_range(-350.0, 450.0)
		c.angle = _rng.randf() * TAU
		c.turn = _rng.randf_range(28.0, 55.0) / c.radius * (1.0 if _rng.randf() < 0.5 else -1.0)
		c.duration = _rng.randf_range(90.0, 180.0)
		return
	var way := _lane(c.anchor, places)
	var side := way.cross(Vector3.UP).normalized() * _rng.randf_range(40.0, 160.0)
	var near := way * float(size[1]) + side * (1.0 if c.anchor.begins_with("gate:") == false else 0.1)
	var far := way * _rng.randf_range(float(size[2]) * 0.6, float(size[2]) * 1.4) + side * 3.0
	c.start = far if c.run == Run.IN else near
	c.end = near if c.run == Run.IN else far
	c.duration = c.start.distance_to(c.end) / _rng.randf_range(50.0, 110.0)


func _move(c: Craft, delta: float, places: Dictionary, owner: int, rows: Array) -> void:
	var ship := c.ship
	if ship.state == Traffic.State.AWAY:
		# Shot down: another comes along in a while.
		if c.wait <= 0.0:
			c.wait = _rng.randf_range(20.0, 60.0)
		c.wait -= delta
		if c.wait <= 0.0:
			_launch(c, places, owner, rows)
		return
	c.time += delta
	if ship.fleeing:
		ship.speed = move_toward(ship.speed, Traffic.FLEE[ship.kind] * 2.0, delta * 60.0)
		ship.position += -ship.basis.z * ship.speed * delta
		if ship.position.distance_to(places[c.anchor]) > float(_size(c.anchor)[2]) * 1.5:
			ship.state = Traffic.State.AWAY
		return
	if c.time >= c.duration:
		_launch(c, places, owner, rows)
		ship = c.ship
	var old := c.anchor
	var forward: Vector3
	var offset: Vector3
	if c.run == Run.ROUND:
		var a := c.angle + c.turn * c.time
		offset = Vector3(cos(a) * c.radius, c.height, sin(a) * c.radius)
		forward = Vector3(-sin(a), 0, cos(a)) * signf(c.turn)
		ship.speed = absf(c.turn) * c.radius
	else:
		var t := clampf(c.time / c.duration, 0.0, 1.0)
		# In fast and easing off; out slowly and then away.
		var eased := 1.0 - pow(1.0 - t, 1.8) if c.run == Run.IN else pow(t, 1.8)
		offset = c.start.lerp(c.end, eased)
		forward = (c.end - c.start).normalized()
		ship.speed = c.start.distance_to(c.end) / c.duration
	# Nobody flies through the ground under a city or a camp.
	if ups.has(old):
		var up: Vector3 = ups[old]
		var high := offset.dot(up)
		if high < 90.0:
			offset += up * (90.0 - high + maxf(-high, 0.0) * 0.4)
	ship.position = (places[old] as Vector3) + offset
	if forward.length_squared() > 0.5 and absf(forward.y) < 0.99:
		ship.basis = Basis.looking_at(forward)
	ship.at = ship.position
