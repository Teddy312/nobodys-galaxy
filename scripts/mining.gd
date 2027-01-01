## Mining by hand in an asteroid belt or a planet's ring: a scan picks out the rich
## rocks, the laser cuts at a vein without overheating, and the pieces that break off
## are scooped up by flying close. Positions are measured as the ship is.
class_name Mining
extends Node3D

const ROCKS := 6               ## rich rocks kept round the ship
const NEAR := 280.0            ## the first ones lie this far off, at the nearest
const FAR := 850.0             ## and at the furthest
const GONE := 2500.0           ## left this far behind, another takes its place further on
const SPENT_GONE := 1200.0     ## and one already cut out, sooner
const SCAN_TIME := 2.0         ## seconds from SCAN to the rich rocks showing
const REACH := 450.0           ## how far the laser cuts
const HEAT_UP := 0.15          ## a second of the laser, out of 1
const COOL := 0.25
const COOLED := 0.3            ## an overheated laser works again below this
const HOT := 0.6               ## above this it cuts faster, and is near to overheating
const HOT_CUT := 1.7
const PIECE_TIME := 1.1        ## seconds on the vein for a piece to break off
const PULL := 55.0             ## this close, a piece is drawn aboard
const SCOOP := 16.0
const PIECE_LIFE := 150.0


class Rock:
	var at := Vector3.ZERO
	var size := 50.0
	var good := 0              ## what its vein holds
	var left := 0              ## pieces still in it
	var base := Vector3.BACK   ## the way its vein faces
	var vein := Vector3.BACK   ## and where on that side it is just now
	var node: Node3D
	var glint: Node3D


class Piece:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var good := 0
	var age := 0.0
	var node: Node3D


var rocks: Array[Rock] = []
var pieces: Array[Piece] = []
var active := false            ## the ship is among rocks and could mine
var scanned := false           ## the rich ones are picked out
var scanning := 0.0            ## seconds left of a scan
var heat := 0.0
var overheated := false
var cutting := false           ## the laser is on
var on_vein := false           ## and on a vein
var reach := REACH             ## better gear reaches further and runs cooler
var cool := COOL
var rng := RandomNumberGenerator.new()

var _cut := 0.0
var _wander := 0.0
var _beam := MeshInstance3D.new()
var _spark: MeshInstance3D
var _meshes := {}


func _init() -> void:
	rng.randomize()


func _ready() -> void:
	var line := BoxMesh.new()
	line.size = Vector3(0.28, 0.28, 1.0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(0.45, 0.95, 1.0, 0.8)
	_beam.mesh = line
	_beam.material_override = glow
	_beam.visible = false
	add_child(_beam)
	_spark = Glow.add(self, Color(0.6, 0.95, 1.0, 0.9), 14.0)
	_spark.visible = false


static func colour(good: int) -> Color:
	return Color("#b78aff") if Economy.GOODS[good][0] == "CRYSTALS" else Color("#ffb84a")


## Whether there are rocks to mine where the ship is: {"up": the flat of the field}, or
## nothing. Not in cruise, which rushes past them.
static func field(system: StarSystem, at: Vector3, cruising: bool) -> Dictionary:
	if cruising or system.hole:
		return {}
	if system.in_belt(at):
		return {"up": Vector3.UP}
	var ring := system.ring_at(at)
	if not ring.is_empty() and absf(ring.h) < 200.0 and ring.out > StarSystem.RING_IN and ring.out < StarSystem.RING_OUT:
		return {"up": ring.up}
	return {}


func can_scan() -> bool:
	return active and not scanned and scanning <= 0.0


func can_cut() -> bool:
	return active and scanned


func scan() -> bool:
	if not can_scan():
		return false
	scanning = SCAN_TIME
	return true


## Rich rocks still holding something.
func rich() -> Array[Rock]:
	var out: Array[Rock] = []
	if scanned:
		for rock in rocks:
			if rock.left > 0:
				out.append(rock)
	return out


func vein_at(rock: Rock) -> Vector3:
	return rock.at + rock.vein * rock.size * 1.04


## One step. `where` is what field() found, `firing` whether LASER is held. Returns
## what happened: "struck" (the ship hit a rich rock), "found", "overheated", "cut" (a
## piece broke off), "spent", "got" (a piece came aboard) or "full".
func step(delta: float, flight: Flight, economy: Economy, where: Dictionary, firing: bool) -> Array[String]:
	var events: Array[String] = []
	active = not where.is_empty()
	visible = active
	if not active:
		scanned = false
		scanning = 0.0
		cutting = false
		on_vein = false
		_cool(delta)
		_drop_pieces()
		return events
	_keep_field(flight, where.up)
	if scanning > 0.0:
		scanning -= delta
		if scanning <= 0.0:
			scanned = true
			# Each shows its vein to whoever scanned it.
			for rock in rocks:
				_face(rock, flight.position)
			events.append("found")
	cutting = firing and scanned and not overheated
	on_vein = false
	_wander += delta
	var from := flight.position
	var way := flight.forward()
	var end := from + way * reach
	var target: Rock
	if cutting:
		for rock in rocks:
			var to := vein_at(rock) - from
			var far := to.length()
			# Near enough on the glowing spot, and it is on this side of the rock.
			if rock.left > 0 and far < reach and way.angle_to(to) < maxf(atan(10.0 / far), 0.06) \
					and rock.vein.dot(-to / far) > 0.15:
				target = rock
				end = vein_at(rock)
				break
		if target == null:
			var nearest := reach
			for rock in rocks:
				var hit := _ray_hit(from, way, rock)
				if hit < nearest:
					nearest = hit
					end = from + way * hit
		on_vein = target != null
		heat = minf(heat + HEAT_UP * delta, 1.0)
		if on_vein:
			# The vein creeps about, so the nose has to follow it.
			target.vein = _turned(target.base, Vector2(cos(_wander * 1.3), sin(_wander * 1.9)) * 0.14)
			end = vein_at(target)
			_cut += delta * (HOT_CUT if heat > HOT else 1.0)
			if _cut >= PIECE_TIME:
				_cut -= PIECE_TIME
				_break_off(target)
				events.append("cut")
				if target.left <= 0:
					events.append("spent")
		if heat >= 1.0:
			overheated = true
			cutting = false
			_cut = 0.0
			# Burnt: a piece of the vein is spoiled.
			if target != null and target.left > 0:
				target.left -= 1
			events.append("overheated")
	else:
		_cool(delta)
	_show_beam(flight, end)
	for rock in rocks:
		if rock.glint != null:
			rock.glint.position = rock.vein * rock.size * 1.0
			# Nothing gives a rich rock away until it has been scanned.
			rock.glint.visible = scanned and rock.left > 0
		var apart := from - rock.at
		var solid := rock.size * 0.95 + 2.0
		if apart.length_squared() < solid * solid:
			flight.position = rock.at + apart.normalized() * solid
			from = flight.position
			flight.bounce(apart.normalized())
			events.append("struck")
	_gather(delta, flight, economy, events)
	return events


## Positions are now measured from somewhere else.
func shift(by: Vector3) -> void:
	if by.length() > GONE * 4.0:
		clear()
		return
	for rock in rocks:
		rock.at += by
		rock.node.position = rock.at
	for piece in pieces:
		piece.at += by
		piece.node.position = piece.at


func clear() -> void:
	for rock in rocks:
		rock.node.queue_free()
	rocks.clear()
	_drop_pieces()
	scanned = false
	scanning = 0.0


func _cool(delta: float) -> void:
	heat = maxf(heat - cool * delta, 0.0)
	if heat <= COOLED:
		overheated = false
	_beam.visible = false
	if _spark != null:
		_spark.visible = false


func _drop_pieces() -> void:
	for piece in pieces:
		piece.node.queue_free()
	pieces.clear()


## Keeps its number of rich rocks round the ship, as the belt keeps the others.
func _keep_field(flight: Flight, up: Vector3) -> void:
	var first := rocks.is_empty()
	for i in range(rocks.size() - 1, -1, -1):
		var far := rocks[i].at.distance_to(flight.position)
		if far > GONE or (rocks[i].left <= 0 and far > SPENT_GONE):
			rocks[i].node.queue_free()
			rocks.remove_at(i)
	# All left behind at once: lay them out close, as on coming in.
	first = first or rocks.is_empty()
	while rocks.size() < ROCKS:
		var flat := up.cross(Vector3(0.31, 0.2, 0.93)).normalized().rotated(up, rng.randf() * TAU)
		var far := rng.randf_range(NEAR, FAR) if first else rng.randf_range(900.0, 1600.0)
		var rock := Rock.new()
		rock.at = flight.position + flat * far + up * rng.randf_range(-60.0, 60.0)
		# The first of a new field is ahead and within a short flight.
		if first and rocks.is_empty():
			rock.at = flight.position + flight.forward().slide(up).normalized().rotated(up, rng.randf_range(-0.3, 0.3)) * NEAR * 1.2
		rock.size = rng.randf_range(28.0, 62.0)
		rock.good = Economy.good_index("CRYSTALS" if rng.randf() < 0.25 else "ORE")
		rock.left = rng.randi_range(5, 9)
		_face(rock, flight.position)
		_build(rock)
		rocks.append(rock)


func _face(rock: Rock, ship: Vector3) -> void:
	var toward := (ship - rock.at).normalized()
	rock.base = _turned(toward, Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.35, 0.35)))
	rock.vein = rock.base


static func _turned(way: Vector3, by: Vector2) -> Vector3:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	return (way + side * by.x + side.cross(way) * by.y).normalized()


## How far along the ray it meets the rock, or INF.
static func _ray_hit(from: Vector3, way: Vector3, rock: Rock) -> float:
	var to := rock.at - from
	var along := to.dot(way)
	var off := to.length_squared() - along * along
	var size := rock.size * 0.95
	if along <= 0.0 or off > size * size:
		return INF
	return along - sqrt(size * size - off)


func _build(rock: Rock) -> void:
	var shape := rng.randi() % 4
	var key := "rock%d" % shape
	if not _meshes.has(key):
		_meshes[key] = Belt.rock(shape + 20, Color("#7d6a5c"))
	rock.node = Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _meshes[key]
	body.scale = Vector3.ONE * rock.size
	body.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	rock.node.add_child(body)
	rock.glint = Node3D.new()
	rock.glint.visible = false
	rock.node.add_child(rock.glint)
	var shard := BoxMesh.new()
	shard.size = Vector3.ONE
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = colour(rock.good)
	for i in 5:
		var bit := MeshInstance3D.new()
		bit.mesh = shard
		bit.material_override = skin
		var tall := rng.randf_range(0.11, 0.2) * rock.size
		bit.scale = Vector3(tall * 0.3, tall, tall * 0.3)
		bit.position = Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16), rng.randf_range(-0.05, 0.05)) * rock.size
		bit.rotation = Vector3(rng.randf_range(-0.8, 0.8), rng.randf() * TAU, rng.randf_range(-0.8, 0.8))
		rock.glint.add_child(bit)
	Glow.add(rock.glint, Color(colour(rock.good), 0.55), rock.size * 0.7)
	rock.node.position = rock.at
	add_child(rock.node)


func _break_off(rock: Rock) -> void:
	rock.left -= 1
	var piece := Piece.new()
	piece.good = rock.good
	piece.at = vein_at(rock)
	piece.speed = (rock.vein + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))) * 20.0
	piece.node = Node3D.new()
	var bit := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.6, 2.0, 3.0)
	bit.mesh = box
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = colour(piece.good).darkened(0.15)
	bit.material_override = skin
	piece.node.add_child(bit)
	Glow.add(piece.node, Color(colour(piece.good), 0.7), 9.0)
	piece.node.position = piece.at
	add_child(piece.node)
	pieces.append(piece)


func _gather(delta: float, flight: Flight, economy: Economy, events: Array[String]) -> void:
	for i in range(pieces.size() - 1, -1, -1):
		var piece := pieces[i]
		piece.age += delta
		var to := flight.position - piece.at
		var far := to.length()
		var room := economy.used() < economy.hold()
		if far < PULL and room:
			piece.speed = to / maxf(far, 0.1) * maxf(45.0, flight.velocity.length() + 25.0)
		else:
			piece.speed *= exp(-0.8 * delta)
		piece.at += piece.speed * delta
		piece.node.position = piece.at
		piece.node.rotate(Vector3(0.4, 1.0, 0.3).normalized(), delta * 2.0)
		if flight.position.distance_to(piece.at) < SCOOP:
			if room:
				economy.cargo[piece.good] += 1
				events.append("got:%d" % piece.good)
			elif piece.age > 0.0:
				events.append("full")
				continue
		elif piece.age < PIECE_LIFE:
			continue
		piece.node.queue_free()
		pieces.remove_at(i)


func _show_beam(flight: Flight, end: Vector3) -> void:
	if not cutting:
		_beam.visible = false
		_spark.visible = false
		return
	var start := flight.position + flight.basis * Vector3(0.0, -4.0, -6.0)
	var to := end - start
	var far := to.length()
	if far < 1.0:
		return
	var up := Vector3.UP if absf(to.y / far) < 0.99 else Vector3.RIGHT
	_beam.transform = Transform3D(Basis.looking_at(to, up), start + to * 0.5)
	_beam.scale = Vector3(1.0, 1.0, far)
	_beam.visible = true
	_spark.position = end
	_spark.scale = Vector3.ONE * (18.0 if on_vein else 7.0) * (0.85 + 0.15 * sin(_wander * 30.0))
	_spark.visible = far < reach - 1.0
