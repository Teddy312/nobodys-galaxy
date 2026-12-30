## The cockpit leaning as the ship turns: it is thrown a little to the outside of
## the turn, as your head would be, and settles back when the nose stops. Looks
## only; nothing about flying or where you tap changes.
class_name Sway
extends RefCounted

const MOST := Vector2(7, 5)    ## art pixels at a full turn, sideways and up or down
const FULL_TURN := 1.4         ## radians per second that leans it all the way
const STIFFNESS := 80.0
const DAMPING := 13.0          ## a touch loose, so it swings once as it settles
const SNAP := 0.25             ## radians in one step: a jump elsewhere, not a turn

var offset := Vector2.ZERO     ## art pixels the cockpit sits from its resting place

var _speed := Vector2.ZERO
var _last := Basis.IDENTITY
var _known := false


func clear() -> void:
	offset = Vector2.ZERO
	_speed = Vector2.ZERO
	_known = false


## basis is the way the ship points now.
func tick(delta: float, basis: Basis) -> void:
	var want := Vector2.ZERO
	if _known:
		var nose := _last.inverse() * -basis.z
		var yaw := atan2(nose.x, -nose.z)
		var pitch := asin(clampf(nose.y, -1.0, 1.0))
		if maxf(absf(yaw), absf(pitch)) < SNAP:
			want.x = clampf(yaw / delta / FULL_TURN, -1.0, 1.0) * MOST.x
			want.y = -clampf(pitch / delta / FULL_TURN, -1.0, 1.0) * MOST.y
	_last = basis
	_known = true
	# Small steps, so a slow frame cannot throw the spring about.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, 1.0 / 60.0)
		_speed += ((want - offset) * STIFFNESS - _speed * DAMPING) * step
		offset += _speed * step
		left -= step
	if want == Vector2.ZERO and offset.length() < 0.05 and _speed.length() < 0.5:
		offset = Vector2.ZERO
		_speed = Vector2.ZERO
