## What being shot at looks like from the seat: shaking, sparks, cracked glass,
## the direction the fire came from and the low hull alarm. Looks only; the
## numbers live in Combat.
class_name Damage
extends RefCounted

const LOW_HULL := 35.0
const MAX_JOLT := 7.0          ## art pixels
const HIT_SHOWN := 0.9         ## seconds an incoming fire marker stays

var jolt := Vector2.ZERO       ## how far the cockpit is knocked this frame
var trauma := 0.0              ## strength of the shaking, in art pixels
var shield_glow := 0.0         ## the shield lighting up round the canopy
var static_time := 0.0         ## monitors breaking up
var muzzle := 0.0              ## our own guns lighting the canopy
var blackout := 0.0            ## the white out when the ship is lost
var hits: Array = []           ## [world direction, seconds left, reached the hull]
var sparks: Array = []         ## [position, velocity, life]
var cracks := 0                ## 0 none, 1 below half hull, 2 nearly gone

var _spark_at: Array = []
var _clock := 0.0
var _alarm := 0.0
var _rng := RandomNumberGenerator.new()
var _crack_lines: Array = []   ## two sets of polylines


func _init() -> void:
	fit()


## Follows the cockpit, when you get into another.
func fit() -> void:
	_spark_at = _seams()
	_rng.seed = 3
	# Cracks start at the edges of the windows, away from the gunsight.
	_crack_lines = [
		_crack(_edge(-92, -215), Vector2(1.0, 0.75), 7) + _crack(_edge(125, -140), Vector2(-1.0, -0.3), 5),
		_crack(_edge(92, -215), Vector2(-0.8, 1.0), 8) + _crack(_edge(-136, -80), Vector2(1.0, -0.25), 5),
	]


## Where the window ends, that way from the gunsight.
func _edge(x: float, y: float) -> Vector2:
	var way := Vector2(x, y)
	return Cockpit.AIM + (way.normalized() * Cockpit.sight(way) if Cockpit.dressed else way)


func _crack(from: Vector2, heading: Vector2, steps: int) -> Array:
	var lines := []
	var line := PackedVector2Array([from])
	var at := from
	var dir := heading.normalized()
	for i in steps:
		dir = dir.rotated(_rng.randf_range(-0.6, 0.6))
		at += dir * _rng.randf_range(8.0, 17.0)
		line.append(at.round())
		if i % 2 == 1:
			var branch := dir.rotated(_rng.randf_range(0.7, 1.3) * (1.0 if _rng.randf() < 0.5 else -1.0))
			lines.append(PackedVector2Array([at.round(), (at + branch * _rng.randf_range(8, 20)).round()]))
	lines.append(line)
	return lines


## Where sparks fly from: along the top of the monitors, so they follow the
## cockpit if its picture is redrawn.
static func _seams() -> Array:
	var out := []
	for screen in [Cockpit.LEFT, Cockpit.RADAR, Cockpit.RIGHT]:
		var top: float = minf(screen.left, screen.right) - screen.h / 2.0 - 6.0
		out.append(Vector2(screen.x - 8.0, top))
		out.append(Vector2(screen.x + screen.w + 8.0, top))
	return out


func clear() -> void:
	jolt = Vector2.ZERO
	trauma = 0.0
	shield_glow = 0.0
	static_time = 0.0
	muzzle = 0.0
	blackout = 0.0
	hits.clear()
	sparks.clear()
	cracks = 0


func shake(strength: float) -> void:
	trauma = minf(maxf(trauma, strength), MAX_JOLT)


## A shot landed. from points from us towards whoever fired.
func hit(from: Vector3, through: bool) -> void:
	hits.append([from, HIT_SHOWN, through])
	if through:
		shake(6.0)
		static_time = 0.3
		for i in 12:
			_spark(_spark_at[_rng.randi() % _spark_at.size()])
	else:
		shake(2.5)
		shield_glow = 1.0


func lose() -> void:
	shake(MAX_JOLT)
	blackout = 1.4
	static_time = 1.5
	for at in _spark_at:
		for i in 6:
			_spark(at)


func _spark(at: Vector2) -> void:
	sparks.append([at, Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-110, 10)), _rng.randf_range(0.2, 0.7)])


func low(combat: Combat) -> bool:
	return combat.lost <= 0.0 and combat.hull <= LOW_HULL


func tick(delta: float, combat: Combat, sound: Sound) -> void:
	_clock += delta
	trauma = maxf(trauma - delta * 22.0, 0.0)
	jolt = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1)).normalized() * trauma if trauma > 0.3 else Vector2.ZERO
	shield_glow = maxf(shield_glow - delta * 3.0, 0.0)
	static_time = maxf(static_time - delta, 0.0)
	muzzle = maxf(muzzle - delta * 12.0, 0.0)
	blackout = maxf(blackout - delta * 1.2, 0.0)
	cracks = 0 if combat.hull > 55.0 else (1 if combat.hull > 25.0 else 2)
	for h in hits:
		h[1] -= delta
	hits = hits.filter(func(h: Array) -> bool: return h[1] > 0.0)
	for s in sparks:
		s[1].y += 260.0 * delta
		s[0] += s[1] * delta
		s[2] -= delta
	sparks = sparks.filter(func(s: Array) -> bool: return s[2] > 0.0)
	if low(combat):
		if _rng.randf() < delta * 2.5:
			for i in 4:
				_spark(_spark_at[_rng.randi() % _spark_at.size()])
		# The alarm sounds while there is a fight; afterwards the lamp is enough.
		_alarm -= delta
		if _alarm <= 0.0 and combat.fighting():
			_alarm = 1.3
			sound.play("alarm")
	else:
		_alarm = 0.0


## A small turn of the view to go with the jolt. Doesn't move the ship.
func camera_shake() -> Basis:
	if jolt == Vector2.ZERO:
		return Basis.IDENTITY
	return Basis.from_euler(Vector3(jolt.y * 0.0022, jolt.x * 0.0022, jolt.x * 0.0015))


## On the canopy, under the cockpit picture: cracks, shield light and gun light.
func draw_glass(on: CanvasItem, combat: Combat, firing: bool) -> void:
	for level in cracks:
		for line in _crack_lines[level]:
			on.draw_polyline(line, Color(0.0, 0.0, 0.05, 0.7), 3.0)
			on.draw_polyline(Transform2D(0.0, Vector2(0, -1)) * line, Color(Holo.LIGHT, 0.8), 1.0)
	if shield_glow > 0.0:
		for i in 5:
			on.draw_rect(Rect2(Vector2.ONE * i * 5.0, Vector2(360 - i * 10.0, Cockpit.SILL - i * 10.0)),
				Color(Holo.CYAN, shield_glow * (0.34 - i * 0.06)), false, 5.0)
	if muzzle > 0.0 and firing:
		for x in [40.0, 320.0]:
			for i in 4:
				on.draw_circle(Vector2(x, Cockpit.AIM.y + 80.0), 10.0 + i * 9.0, Color(Holo.CYAN, 0.07 * muzzle))


## Sparks jumping off the console.
func draw_console(on: CanvasItem) -> void:
	for s in sparks:
		var at: Vector2 = s[0].round()
		on.draw_line(at, (at - s[1] * 0.025).round(), Color(Holo.ORANGE, minf(s[2] * 4.0, 1.0)), 1.0)
		on.draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color(Holo.CREAM, minf(s[2] * 4.0, 1.0)))


## Drawn in a monitor's own pixels.
func draw_static(on: CanvasItem, size: Vector2) -> void:
	if static_time <= 0.0:
		return
	for i in 7:
		var y := _rng.randi_range(0, int(size.y) - 3)
		on.draw_rect(Rect2(0, y, size.x, _rng.randi_range(1, 3)), Color(Holo.LIGHT, _rng.randf_range(0.08, 0.4)))


func draw_alarm(on: CanvasItem, combat: Combat, top: float) -> void:
	if not low(combat):
		return
	var pulse := 0.5 + 0.5 * sin(_clock * 7.0)
	for i in 4:
		on.draw_rect(Rect2(i * 4.0, top + i * 4.0, 360 - i * 8.0, Cockpit.SILL - top - i * 8.0),
			Color(Holo.RED, (0.12 + 0.2 * pulse) * (1.0 - i * 0.24)), false, 4.0)
	Pixel.centred(on, Vector2(180, top + 200), "HULL LOW", 1, Color(Holo.RED, 0.5 + 0.5 * pulse))


## Red or blue wedges round the gunsight, on the side the fire came from. Canvas units.
func draw_hits(on: CanvasItem, centre: Vector2, camera: Camera3D, art_scale: float) -> void:
	for h in hits:
		if h[0] == Vector3.ZERO:
			continue
		var local: Vector3 = camera.global_transform.basis.inverse() * h[0]
		var dir := Vector2(local.x, -local.y)
		# Fire from behind shows at the bottom, fire from straight ahead at the top.
		if dir.length() < 0.25:
			dir = Vector2.DOWN if local.z > 0.0 else Vector2.UP
		var angle := dir.angle()
		var alpha: float = h[1] / HIT_SHOWN
		var color := Color(Holo.RED if h[2] else Holo.CYAN, alpha * 0.9)
		on.draw_arc(centre, 78.0 * art_scale, angle - 0.4, angle + 0.4, 12, color, 7.0 * art_scale)
		on.draw_arc(centre, 90.0 * art_scale, angle - 0.22, angle + 0.22, 8, Color(color, alpha * 0.45), 4.0 * art_scale)
