## A long way across a world in one go: climb, cruise high over it and drop down just
## short of the place. It moves the ship along a great circle while Landfall holds it.
## No scene or input code here, so it can be tested alone.
class_name Hop
extends RefCounted

const SHORT := 1500.0     ## metres short of the place it lets go
const ABOVE := 500.0      ## and this far over it
const WORTH_IT := 8000.0  ## nearer than this you can fly it

var active := false
var place := ""
var _from := Vector3.UP
var _axis := Vector3.RIGHT
var _angle := 0.0
var _low := 0.0           ## metres from the world's middle, at the start
var _end := 0.0           ## and at the end
var _arch := 0.0
var _time := 0.0
var _takes := 10.0
var _dir := Vector3.UP    ## the place


## `dir` is the way to the place from the world's middle in its own ground, and
## `high` how far from that middle it stands.
func start(land: Landfall, name: String, dir: Vector3, high: float) -> void:
	var radius := land.surface.radius
	place = name
	_dir = dir
	_from = land.up_fixed()
	_axis = _from.cross(dir)
	_axis = _axis.normalized() if _axis.length() > 1.0e-6 else _from.cross(Vector3.UP).normalized()
	_angle = maxf(_from.angle_to(dir) - SHORT / radius, 0.0)
	_low = radius + land.altitude()
	_end = high + ABOVE
	var far := _angle * radius
	_arch = minf(clampf(far * 0.25, 6000.0, 150000.0), radius * 0.045)
	_takes = clampf(7.0 + far / 400000.0, 8.0, 20.0)
	_time = 0.0
	active = true


func stop() -> void:
	active = false


## How much of the way is behind, 0 to 1.
func done() -> float:
	return clampf(_time / _takes, 0.0, 1.0)


func _at(s: float, radius: float) -> Vector3:
	var high := lerpf(_low, _end, s) + _arch * sin(PI * s)
	# Never so high that the ship loses hold of the world.
	high = minf(high, maxf(_low, radius * (1.0 + Landfall.LEAVE * 0.96)))
	return _from.rotated(_axis, _angle * s) * high


## Moves the ship on. True once it has arrived.
func step(delta: float, land: Landfall, system: StarSystem, flight: Flight) -> bool:
	var radius := land.surface.radius
	var was := _at(smoothstep(0.0, 1.0, done()), radius)
	_time += delta
	var now := _at(smoothstep(0.0, 1.0, done()), radius)
	land.fixed = PackedFloat64Array([now.x, now.y, now.z])
	var up := now.normalized()
	land.ground = land.surface.floor_under(land.fixed)
	var low := land.ground + Landfall.CLEAR - land.altitude()
	if low > 0.0:
		for i in 3:
			land.fixed[i] += up[i] * low
	var arrived := done() >= 1.0
	# The nose goes where the ship does, and at the end it is on the place.
	var ahead := _dir * (_end - ABOVE) - now if arrived else now - was
	if ahead.length() > 0.01 and absf(ahead.normalized().dot(up)) < 0.98:
		var wanted := land.turn * Basis.looking_at(ahead, up)
		flight.basis = flight.basis.orthonormalized().slerp(wanted.orthonormalized(), 1.0 if arrived else minf(delta * 4.0, 1.0))
	flight.velocity = Vector3.ZERO if arrived else land.turn * ((now - was) / maxf(delta, 0.001))
	flight.position = Vector3.ZERO
	land._anchor(system)
	if arrived:
		flight.throttle = 0.0
		active = false
	return arrived
