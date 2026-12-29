## Kestrel Station's shape and the rules for docking at it.
## No scene or input code here, so it can be tested alone.
class_name Docking
extends RefCounted

const NAME := "KESTREL STATION"
const POSITION := Vector3(0, -20, 340)
## The bay faces -Z, towards the ring course.
const RADIUS := 48.0             ## the drum
const HALF_LENGTH := 36.0
const MOUTH := Vector2(19, 12)   ## half width and height of the bay door
const RING_RADIUS := 86.0
const RING_TUBE := 5.0
const RING_AT := 10.0            ## how far behind the middle the ring sits
const SPOKES := 4
const SHIP_SIZE := 3.0

const DOCK_SPEED := 35.0
const HAIL_RANGE := 450.0        ## how close to ask for docking
const LOSE_RANGE := 800.0        ## clearance runs out this far away
const GLIDE_TIME := 1.6          ## the station's tractor takes the ship the last bit

var cleared := false
var spin := 0.0                  ## the outer ring turns
var gliding := -1.0              ## seconds into the glide; below zero means flying
var _from := Transform3D.IDENTITY
var _bumped := ""


static func mouth() -> Vector3:
	return POSITION + Vector3(0, 0, -HALF_LENGTH)


func can_hail(flight: Flight) -> bool:
	return not cleared and gliding < 0.0 and flight.position.distance_to(mouth()) < HAIL_RANGE


func hail(flight: Flight) -> bool:
	if not can_hail(flight):
		return false
	cleared = true
	return true


## Puts the ship just outside the bay, heading away.
func launch(flight: Flight) -> void:
	cleared = false
	gliding = -1.0
	flight.position = mouth() + Vector3(0, 0, -22)
	flight.basis = Basis.IDENTITY
	flight.throttle = 0.4
	flight.velocity = Vector3(0, 0, -30)
	flight.stick = Vector2.ZERO
	flight.drifting = false


## True if the ship is lined up well enough for the bay to take it.
static func lined_up(flight: Flight) -> bool:
	var off := flight.position - mouth()
	return absf(off.x) < MOUTH.x and absf(off.y) < MOUTH.y and flight.forward().z > 0.6


## Call once per frame after the ship has moved. Returns "", "bumped", "fast",
## "shut" (no clearance), "glide" (the bay has the ship) or "docked".
func step(delta: float, flight: Flight) -> String:
	spin = wrapf(spin + delta * 0.12, 0.0, TAU)
	if gliding >= 0.0:
		return _glide(delta, flight)
	if cleared and flight.position.distance_to(mouth()) > LOSE_RANGE:
		cleared = false
	_bumped = ""
	_hit_ring(flight)
	_hit_drum(flight)
	if _bumped == "glide":
		gliding = 0.0
		_from = Transform3D(flight.basis, flight.position)
		flight.velocity = Vector3.ZERO
		flight.stick = Vector2.ZERO
		flight.drifting = false
	return _bumped


func _glide(delta: float, flight: Flight) -> String:
	gliding += delta
	var t := smoothstep(0.0, 1.0, minf(gliding / GLIDE_TIME, 1.0))
	var to := Transform3D(Basis(Vector3.UP, PI), mouth() + Vector3(0, 0, 24))
	flight.position = _from.origin.lerp(to.origin, t)
	flight.basis = Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), t))
	if gliding < GLIDE_TIME:
		return "glide"
	gliding = -1.0
	cleared = false
	return "docked"


func _hit_drum(flight: Flight) -> void:
	var local := flight.position - POSITION
	var flat := Vector2(local.x, local.y)
	var side := RADIUS + SHIP_SIZE - flat.length()
	var cap := HALF_LENGTH + SHIP_SIZE - absf(local.z)
	if side <= 0.0 or cap <= 0.0:
		return
	var at_door := local.z < 0.0 and absf(local.x) < MOUTH.x and absf(local.y) < MOUTH.y
	if at_door:
		if cleared and flight.velocity.length() <= DOCK_SPEED and flight.forward().z > 0.6:
			_bumped = "glide"
			return
		_push(flight, Vector3.FORWARD, cap, "shut" if not cleared else "fast")
		return
	if cap < side:
		_push(flight, Vector3(0, 0, signf(local.z) if local.z != 0.0 else -1.0), cap, "bumped")
	else:
		var out := flat.normalized() if flat.length() > 0.01 else Vector2.UP
		_push(flight, Vector3(out.x, out.y, 0), side, "bumped")


func _hit_ring(flight: Flight) -> void:
	var local := flight.position - POSITION - Vector3(0, 0, RING_AT)
	var flat := Vector2(local.x, local.y)
	if flat.length() > RING_RADIUS + RING_TUBE + SHIP_SIZE or absf(local.z) > RING_TUBE + SHIP_SIZE:
		return
	var out := flat.normalized() if flat.length() > 0.01 else Vector2.UP
	var near := Vector3(out.x, out.y, 0) * RING_RADIUS
	var off := local - near
	var reach := RING_TUBE + SHIP_SIZE
	if off.length() < reach:
		_push(flight, off.normalized(), reach - off.length(), "bumped")
		return
	for i in SPOKES:
		var dir := Vector3(cos(spin + TAU * i / SPOKES), sin(spin + TAU * i / SPOKES), 0)
		near = Geometry3D.get_closest_point_to_segment(local, dir * RADIUS, dir * RING_RADIUS)
		off = local - near
		reach = 2.0 + SHIP_SIZE
		if off.length() < reach and off.length() > 0.01:
			_push(flight, off.normalized(), reach - off.length(), "bumped")
			return


func _push(flight: Flight, normal: Vector3, depth: float, why: String) -> void:
	flight.position += normal * depth
	flight.bounce(normal)
	_bumped = why
