## Flight model for one ship. No scene or input code here, so it can be tested alone.
class_name Flight
extends RefCounted

## Everything the player can change in the tuning panel.
var turn_speed := 1.6        ## radians per second at full stick
var top_speed := 90.0        ## units per second at full throttle
var grip := 2.2              ## how fast the flight path follows the nose
var drift_turn_boost := 1.5  ## extra turn speed while drifting

var basis := Basis.IDENTITY
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var throttle := 0.5
var stick := Vector2.ZERO    ## x: right is positive, y: nose up is positive
var drifting := false
var boost := 1.0             ## engine power: scales speed and turning
var up := Vector3.UP         ## what the ship levels itself against

var _turn := Vector2.ZERO


func forward() -> Vector3:
	return -basis.z


func step(delta: float) -> void:
	# Turning eases in and out so small thumb jitters don't shake the view.
	_turn = _turn.lerp(stick.limit_length(1.0), 1.0 - exp(-10.0 * delta))
	var rate := turn_speed * sqrt(boost) * (drift_turn_boost if drifting else 1.0)
	basis = Basis(basis.y.normalized(), -_turn.x * rate * delta) * basis
	basis = Basis(basis.x.normalized(), _turn.y * rate * delta) * basis

	# Gently roll back to level, except when pointing nearly straight up or down.
	var level := 1.0 - absf(forward().dot(up))
	var tilt := asin(clampf(basis.x.dot(up), -1.0, 1.0))
	if up != Vector3.UP:
		# In a turning drum, feet go to the floor even from upside down.
		tilt = atan2(basis.x.dot(up), basis.y.dot(up))
	basis = Basis(basis.z.normalized(), -tilt * level * minf(1.5 * delta, 1.0)) * basis
	basis = basis.orthonormalized()

	if drifting:
		# Engines let go: the ship keeps sliding the way it was already going.
		velocity *= exp(-0.03 * delta)
	else:
		var wanted := forward() * throttle * top_speed * boost
		velocity = velocity.lerp(wanted, 1.0 - exp(-grip * delta))
	position += velocity * delta


## Called after hitting something: push off along the surface normal.
func bounce(normal: Vector3) -> void:
	var into := velocity.dot(normal)
	if into < 0.0:
		velocity -= normal * into * 1.5
		velocity *= 0.6
