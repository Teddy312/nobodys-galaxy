## The everyday traffic of a settled system, out where you fly: ships dropping in to
## every station, outpost and gate near you, ships pulling away from them, tugs and
## miners working round them, and the guard. Every one of them is somebody: a local
## craft with its place on the books, one of the market's ships just setting out or
## getting in, or a warship of the holder's navy. No scene code here.
class_name Bustle
extends RefCounted

enum Run { IN, OUT, ROUND }

const RANGE := 14000.0          ## anchors this close to you have their traffic about
const DROP := 16000.0           ## and lose it again this far off
## [ships if nobody says otherwise, how close in they go, how far out they drop in or jump]
const STATION := [4, 700.0, 2600.0]
const GATE := [3, 40.0, 2200.0]
const OUTPOST := [3, 200.0, 1700.0]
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
	var wait := 0.0              ## lost: until the next look for who has its place
	var slot := 0                ## which of the anchor's craft this is
	var guard := false           ## on watch
	var extra := false           ## a market ship, here only while it comes or goes
	var joining := false         ## on watch, and still on its way in
	var leaving := false         ## and going off again


var craft: Array[Craft] = []
var gone: Array = []             ## ships struck off in the last step, for whoever drew them
var who: Callable                 ## (anchor, slot, guard) -> the local craft there, or {}
var posts: Dictionary = {}       ## anchor -> how many stand guard there
var counts: Dictionary = {}      ## anchor -> how many local craft work round it
var hangar := ""                 ## whose own coming and going is shown from its pads (Traffic)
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
		var locals := int(counts.get(name, size[0]))
		for i in locals + int(posts.get(name, 0)):
			var c := Craft.new()
			c.anchor = name
			c.guard = i >= locals
			c.slot = i - locals if c.guard else i
			c.run = Run.ROUND if c.guard else [Run.IN, Run.OUT, Run.IN, Run.OUT, Run.ROUND][i % 5]
			craft.append(c)
			_launch(c, places, owner)
			# The system did not start when you got here.
			c.time = _rng.randf() * c.duration
	_watch(places, owner)
	_market(places, owner, rows)
	for c in craft.duplicate():
		_move(c, delta, places, owner)


## Patrols come in and go off again as the watch changes while you are there.
func _watch(places: Dictionary, owner: int) -> void:
	for name: String in _busy:
		if not places.has(name):
			continue
		var on := craft.filter(func(c: Craft) -> bool: return c.anchor == name and c.guard and not c.leaving)
		var want := int(posts.get(name, 0))
		for i in range(on.size(), want):
			var c := Craft.new()
			c.anchor = name
			c.guard = true
			c.slot = i
			c.run = Run.ROUND
			craft.append(c)
			_launch(c, places, owner)
			# It drops in from further out, to the place its round starts.
			c.joining = true
			c.end = Vector3(cos(c.angle) * c.radius, c.height, sin(c.angle) * c.radius)
			c.start = c.end + _lane(name, places) * float(_size(name)[2])
			c.duration = c.start.distance_to(c.end) / 110.0
			c.run = Run.IN
		for c: Craft in on:
			if c.slot < want:
				continue
			c.leaving = true
			c.joining = false
			c.run = Run.OUT
			c.start = c.ship.position - (places[name] as Vector3)
			c.end = c.start + _lane(name, places) * float(_size(name)[2])
			c.duration = c.start.distance_to(c.end) / 110.0
			c.time = 0.0


## The market's ships that are just leaving one of these places, or nearly there.
func _market(places: Dictionary, owner: int, rows: Array) -> void:
	var about := {}              ## those still near an end of their run
	for c in craft:
		if c.extra:
			about[c.ship.id] = true
	for row: Variant in rows:
		var real := row as Market.Ship
		if real.mine or real.state != Trade.State.ROUTE or real.held:
			continue
		if real.progress < ENDS or real.progress > 1.0 - ENDS:
			about[real.id] = true
		if _used.has(real.id):
			continue
		var run := -1
		var anchor := ""
		if real.from != hangar and _busy.has(real.from) and real.progress < ENDS and places.has(real.from):
			run = Run.OUT
			anchor = real.from
		elif real.to != hangar and _busy.has(real.to) and real.progress > 1.0 - ENDS and places.has(real.to):
			run = Run.IN
			anchor = real.to
		if run < 0:
			continue
		var c := Craft.new()
		c.anchor = anchor
		c.run = run
		c.extra = true
		craft.append(c)
		_launch(c, places, owner)
		_used[real.id] = true
		c.ship.id = real.id
		c.ship.name = real.name
		c.ship.faction = Market.look(real)
		c.ship.miner = real.job == Market.Job.MINER
		c.ship.kind = 2 if c.ship.miner else 2 + real.id % 2
	for id: int in _used.keys():
		if not about.has(id):
			_used.erase(id)


static func _size(name: String) -> Array:
	if name.begins_with("gate:"):
		return GATE
	return OUTPOST if StarSystem.outpost(name) else STATION


func _strike(c: Craft) -> void:
	gone.append(c.ship)
	craft.erase(c)


## Which way the lane from here to somewhere else lies.
func _lane(name: String, places: Dictionary) -> Vector3:
	var others: Array = places.keys().filter(func(n: String) -> bool: return n != name)
	var out := Vector3(1, 0, 0)
	if not others.is_empty():
		out = ((places[others[_rng.randi() % others.size()]] as Vector3) - places[name]).normalized()
	var spread := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1, 1))
	return (out + spread * 0.18).normalized()


## The craft's next run. It is the same ship as before, coming back or going again.
func _launch(c: Craft, places: Dictionary, owner: int) -> void:
	if c.ship != null:
		gone.append(c.ship)
	var ship := Traffic.Ship.new()
	c.ship = ship
	c.time = 0.0
	c.wait = 0.0
	ship.state = Traffic.State.ARRIVING if c.run == Run.IN else Traffic.State.LEAVING
	if not c.extra:
		var row: Dictionary = who.call(c.anchor, c.slot, c.guard) if who.is_valid() else {}
		if row.is_empty():
			# Nobody has this place just now.
			ship.state = Traffic.State.AWAY
			c.wait = 10.0
		else:
			ship.key = row.key
			ship.name = row.name
			ship.faction = row.faction
			ship.guard = c.guard
			ship.navy = row.get("navy", -1)
			ship.kind = 1 if c.guard else int(row.kind)
			ship.miner = not c.guard and ship.kind >= 2 and row.miner and StarSystem.outpost(c.anchor)
	var size: Array = _size(c.anchor)
	if c.run == Run.ROUND:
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


## A run is over: a local craft turns round, and a market ship goes on its way.
func _next(c: Craft, places: Dictionary, owner: int) -> void:
	if c.extra or c.leaving:
		_strike(c)
		return
	if c.joining:
		c.joining = false
		c.run = Run.ROUND
		c.time = 0.0
		c.duration = _rng.randf_range(90.0, 180.0)
		return
	if c.run != Run.ROUND:
		c.run = Run.OUT if c.run == Run.IN else Run.IN
	elif c.ship.key != "" and c.time > 0.0:
		# Going round has no end to it: carry on as you are.
		c.time -= c.duration
		c.angle += c.turn * c.duration
		return
	_launch(c, places, owner)


func _move(c: Craft, delta: float, places: Dictionary, owner: int) -> void:
	var ship := c.ship
	if ship.state == Traffic.State.AWAY:
		if c.extra or c.leaving:
			_strike(c)
			return
		# Just shot down: its place stays empty for a while.
		if c.wait <= 0.0:
			c.wait = _rng.randf_range(40.0, 90.0)
		c.wait -= delta
		if c.wait <= 0.0:
			_launch(c, places, owner)
		return
	c.time += delta
	if ship.fleeing:
		ship.speed = move_toward(ship.speed, Traffic.FLEE[ship.kind] * 2.0, delta * 60.0)
		ship.position += -ship.basis.z * ship.speed * delta
		if ship.position.distance_to(places[c.anchor]) > float(_size(c.anchor)[2]) * 1.5:
			ship.state = Traffic.State.AWAY
			c.wait = 60.0
		return
	if c.time >= c.duration:
		_next(c, places, owner)
		if not craft.has(c):
			return
		ship = c.ship
		if ship.state == Traffic.State.AWAY:
			return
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
