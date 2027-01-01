## Flying close to a world. The ship goes round with its ground as the world spins,
## levels itself to the ground below, goes faster the higher it is and cannot fly into
## the land. No scene code, so it can be tested alone.
##
## While this holds, the ship is where positions are measured from: the flight's own
## position stays at zero and the system's offset from the world carries it, kept in
## the world's own ground at full precision.
class_name Landfall
extends RefCounted

const NEAR := 0.052       ## closer to the ground than this many radii, you go round with it
const LEAVE := 0.062      ## and let go again above this
const BERTH := 100000.0    ## not while a station or anything else is this close
const CLEAR := 30.0       ## metres the ship keeps off the ground
const QUICKEST := 30000.0 ## metres a second, however high
const CLIMB := 6.0        ## near the ground, never less than a full burn takes this many seconds per metre

var body := ""
var surface: Surface
var fixed := PackedFloat64Array([0.0, 0.0, 0.0])  ## from the world's middle, in its own ground
var turn := Basis.IDENTITY                        ## how the world was turned at the last step
var ground := 0.0                                 ## the land's height under the ship
var struck := 0.0                                 ## how hard the ship just met the ground
var _held := PackedFloat64Array()                 ## the offset as this last set it


func active() -> bool:
	return body != ""


## Which way is up from here, in the world's own ground.
func up_fixed() -> Vector3:
	return _to_vector(fixed).normalized()


## The same in the system's directions.
func up() -> Vector3:
	return (turn * up_fixed()).normalized()


## Metres above the world's round, where the sea lies.
func altitude() -> float:
	return sqrt(fixed[0] * fixed[0] + fixed[1] * fixed[1] + fixed[2] * fixed[2]) - surface.radius


## Metres above what is underneath.
func above_ground() -> float:
	return altitude() - ground


## The solid world close enough to go round with, or "".
static func find(system: StarSystem, at: Vector3) -> String:
	for name: String in system.calls() + system.sites.keys() + (["distress"] if system.marked else []):
		if system.on_ground(name):
			continue
		if at.distance_to(system.local(name)) < BERTH:
			return ""
	for name: String in system.bodies():
		var world: Dictionary = system.places[name]
		if not Surface.solid(world):
			continue
		var height := at.distance_to(system.local(name)) - system.radius(name)
		if height < system.radius(name) * NEAR:
			return name
	return ""


## Takes hold of the ship. Returns what to add to every position held, so that the
## ship comes to be at zero.
func enter(system: StarSystem, name: String, at: Vector3, land: Surface) -> Vector3:
	body = name
	surface = land
	turn = system.turn(name)
	var mine := system.absolute(system.anchor)
	var theirs := system.absolute(name)
	var rel := Vector3(mine[0] - theirs[0] + system.offset[0] + at.x, mine[1] - theirs[1] + system.offset[1] + at.y,
		mine[2] - theirs[2] + system.offset[2] + at.z)
	var own := turn.inverse() * rel
	fixed = PackedFloat64Array([own.x, own.y, own.z])
	ground = surface.floor_under(fixed)
	_anchor(system)
	return -at


func leave(flight: Flight) -> void:
	body = ""
	flight.level_up = Vector3.UP
	flight.reach = 1.0
	flight.level_any_way = false


## Whether something else has moved the ship, such as a jump or a teleport.
func stale(system: StarSystem, flight: Flight) -> bool:
	return system.anchor != body or system.offset != _held or not system.places.has(body) \
		or flight.position.length() > 1.0


## Before the ship flies its step: the world has turned a little, and takes the ship
## along.
func before(system: StarSystem, flight: Flight) -> void:
	var now := system.turn(body)
	var spun := (now * turn.inverse()).orthonormalized()
	turn = now
	flight.basis = (spun * flight.basis).orthonormalized()
	flight.velocity = spun * flight.velocity
	_anchor(system)
	flight.position = Vector3.ZERO
	flight.level_up = up()
	flight.level_any_way = true
	# The higher you are, the faster you go: down from orbit in well under a minute.
	var plain := maxf(flight.top_speed * flight.boost, 1.0)
	flight.reach = clampf(maxf(above_ground(), 0.0) / CLIMB / plain, 2.5, QUICKEST / plain)


## After it: takes its movement into the world's ground, follows the curve of the
## world round and keeps it off the land.
func after(system: StarSystem, flight: Flight) -> void:
	struck = 0.0
	var was := up()
	var moved := turn.inverse() * flight.position
	for i in 3:
		fixed[i] += moved[i]
	flight.position = Vector3.ZERO
	var now := up()
	var round := was.cross(now)
	if round.length() > 1.0e-7:
		var bend := Basis(round.normalized(), was.angle_to(now))
		flight.basis = (bend * flight.basis).orthonormalized()
		flight.velocity = bend * flight.velocity
	ground = surface.floor_under(fixed)
	var low := ground + CLEAR - altitude()
	if low > 0.0:
		var own := up_fixed()
		for i in 3:
			fixed[i] += own[i] * low
		var sinking := -flight.velocity.dot(now)
		if sinking > 0.0:
			struck = sinking
			flight.velocity += now * sinking
		# The nose comes up with the ground, rather than boring into it.
		var dip := flight.forward().dot(now)
		if dip < 0.0:
			var side := flight.forward().cross(now)
			if side.length() > 0.001:
				flight.basis = (Basis(side.normalized(), minf(-dip, 0.05)) * flight.basis).orthonormalized()
	_anchor(system)


func _anchor(system: StarSystem) -> void:
	var out := turn * _to_vector(fixed)
	system.anchor = body
	system.offset = PackedFloat64Array([out.x, out.y, out.z])
	_held = system.offset.duplicate()


static func _to_vector(of: PackedFloat64Array) -> Vector3:
	return Vector3(of[0], of[1], of[2])
