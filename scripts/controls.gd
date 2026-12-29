## Everything 2D: the marks over the window, the dashboard below it, and the thumbs.
class_name Controls
extends Control

const AMBER := Color("#ffb340")
const CYAN := Color("#58d6ff")
const GREEN := Color("#7dff9a")
const DIM := Color("#59618a")
const PANEL := Color("#141829")
const WINDOW_SHARE := 0.56

var flight: Flight
var tuning: Tuning
var space: Space
var flash := 0.0            ## red flash after a bump
var tuning_open := false
var top_inset := 0.0

var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _throttle_finger := -1
var _drift_finger := -1
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Layout, all in canvas units.
func window_rect() -> Rect2:
	return Rect2(0, 0, size.x, size.y * WINDOW_SHARE)


func dash_rect() -> Rect2:
	var top := size.y * WINDOW_SHARE
	return Rect2(0, top, size.x, size.y - top)


func throttle_rect() -> Rect2:
	var d := dash_rect()
	return Rect2(30, d.position.y + 140, 150, d.size.y - 240)


func steer_rect() -> Rect2:
	var d := dash_rect()
	return Rect2(200, d.position.y + 120, size.x * 0.6 - 200, d.size.y - 120)


func drift_center() -> Vector2:
	var d := dash_rect()
	return Vector2(size.x - 220, d.position.y + d.size.y * 0.58)


func tune_rect() -> Rect2:
	return Rect2(size.x - 260, dash_rect().position.y + 20, 230, 90)


func row_rect(i: int) -> Rect2:
	var d := dash_rect()
	var h := (d.size.y - 260) / Tuning.ITEMS.size()
	return Rect2(30, d.position.y + 130 + h * i, size.x - 60, h - 10)


func minus_rect(i: int) -> Rect2:
	var r := row_rect(i)
	return Rect2(r.end.x - 390, r.position.y, 120, r.size.y)


func plus_rect(i: int) -> Rect2:
	var r := row_rect(i)
	return Rect2(r.end.x - 120, r.position.y, 120, r.size.y)


func reset_rect() -> Rect2:
	var d := dash_rect()
	return Rect2(30, d.end.y - 110, 320, 90)


func _input(event: InputEvent) -> void:
	if flight == null:
		return
	if event is InputEventScreenTouch:
		# Our _input gets window coordinates; bring them into canvas units.
		var at: Vector2 = make_input_local(event).position
		if event.pressed:
			press(event.index, at)
		else:
			release(event.index)
	elif event is InputEventScreenDrag:
		drag(event.index, make_input_local(event).position)


func press(finger: int, at: Vector2) -> void:
	if tune_rect().has_point(at):
		tuning_open = not tuning_open
		release_all()
		return
	if tuning_open:
		_press_tuning(at)
		return
	if _drift_finger < 0 and at.distance_to(drift_center()) < 210:
		_drift_finger = finger
		flight.drifting = true
	elif _throttle_finger < 0 and throttle_rect().grow(20).has_point(at):
		_throttle_finger = finger
		_set_throttle(at.y)
	elif _stick_finger < 0 and steer_rect().has_point(at):
		_stick_finger = finger
		_stick_origin = at
		_stick_at = at
		flight.stick = Vector2.ZERO


func drag(finger: int, at: Vector2) -> void:
	if finger == _stick_finger:
		_stick_at = at
		var reach: float = tuning.values["thumb_range"]
		var offset := ((at - _stick_origin) / reach).limit_length(1.0)
		var up := -offset.y
		if tuning.values["invert"] > 0.5:
			up = -up
		flight.stick = Vector2(offset.x, up)
	elif finger == _throttle_finger:
		_set_throttle(at.y)


func release(finger: int) -> void:
	if finger == _stick_finger:
		_stick_finger = -1
		flight.stick = Vector2.ZERO
	elif finger == _throttle_finger:
		_throttle_finger = -1
	elif finger == _drift_finger:
		_drift_finger = -1
		flight.drifting = false


## Lets go of everything, for when the app is paused or the panel opens.
func release_all() -> void:
	for finger in [_stick_finger, _throttle_finger, _drift_finger]:
		if finger >= 0:
			release(finger)


func _set_throttle(y: float) -> void:
	var r := throttle_rect()
	flight.throttle = clampf((r.end.y - y) / r.size.y, 0.0, 1.0)


func _press_tuning(at: Vector2) -> void:
	for i in Tuning.ITEMS.size():
		var key: String = Tuning.ITEMS[i][0]
		if minus_rect(i).has_point(at):
			tuning.nudge(key, -1)
		elif plus_rect(i).has_point(at):
			tuning.nudge(key, 1)
	if reset_rect().has_point(at):
		tuning.reset()
	tuning.apply(flight)


func _draw() -> void:
	if flight == null:
		return
	_draw_window()
	var d := dash_rect()
	draw_rect(d, PANEL)
	draw_rect(Rect2(d.position, Vector2(d.size.x, 8)), DIM)
	_button(tune_rect(), "BACK" if tuning_open else "TUNE", CYAN)
	if tuning_open:
		_draw_tuning()
	else:
		_draw_flying()


func _text(at: Vector2, s: String, px: int, color: Color, centered := false) -> void:
	if centered:
		at.x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0
	draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _button(r: Rect2, label: String, color: Color) -> void:
	draw_rect(r, color, false, 4)
	_text(Vector2(r.get_center().x, r.get_center().y + 16), label, 44, color, true)


func _project(world: Vector3) -> Variant:
	if space.camera.is_position_behind(world):
		return null
	var vp := space.camera.get_viewport().get_visible_rect().size
	return space.camera.unproject_position(world) / vp * window_rect().size


## Arrow at the edge of the window pointing to something that is out of view.
func _pointer(world: Vector3, color: Color) -> void:
	var w := window_rect()
	var at: Variant = _project(world)
	if at != null and w.grow(-30).has_point(at):
		return
	var local := space.camera.global_transform.affine_inverse() * world
	var dir := Vector2(local.x, -local.y).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var half := w.size / 2.0 - Vector2(60, 60 + top_inset)
	var reach := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var tip := w.get_center() + dir * reach
	var side := dir.orthogonal() * 26
	draw_colored_polygon(PackedVector2Array([tip + dir * 30, tip - dir * 20 + side, tip - dir * 20 - side]), color)


func _draw_window() -> void:
	var w := window_rect()
	var c := w.get_center()
	# Where the nose points.
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + dir * 18, c + dir * 46, CYAN, 4)
	# Where the ship is really going. It separates from the crosshair when drifting.
	if flight.velocity.length() > 2.0:
		var going: Variant = _project(flight.position + flight.velocity.normalized() * 100.0)
		if going != null and w.has_point(going):
			draw_arc(going, 24, 0, TAU, 20, GREEN, 4)
		else:
			_pointer(flight.position + flight.velocity.normalized() * 100.0, Color(GREEN, 0.7))
	var ring := space.rings[space.next_ring]
	_pointer(ring.global_position, AMBER)
	var y := 80.0 + top_inset
	_text(Vector2(30, y), "SPEED %d" % roundi(flight.velocity.length()), 44, CYAN)
	_text(Vector2(size.x - 330, y), "RING %d/%d" % [space.next_ring + 1, space.rings.size()], 44, AMBER)
	_text(Vector2(size.x - 330, y + 55), "%d m   LAP %d" % [roundi(flight.position.distance_to(ring.global_position)), space.laps + 1], 34, DIM)
	if flash > 0.0:
		draw_rect(w, Color(1.0, 0.2, 0.15, flash * 0.5))
	draw_rect(Rect2(0, w.end.y - 14, w.size.x, 14), Color("#2a3052"))


func _draw_flying() -> void:
	var d := dash_rect()
	_text(Vector2(30, d.position.y + 85), "DRIFTING" if flight.drifting else "NOBODY'S GALAXY", 40, AMBER if flight.drifting else DIM)

	var t := throttle_rect()
	draw_rect(t, Color("#0b0e1c"))
	var filled := t.size.y * flight.throttle
	draw_rect(Rect2(t.position.x, t.end.y - filled, t.size.x, filled), Color(CYAN, 0.35))
	draw_rect(Rect2(t.position.x - 8, t.end.y - filled - 10, t.size.x + 16, 20), CYAN)
	draw_rect(t, DIM, false, 4)
	_text(Vector2(t.get_center().x, t.end.y + 60), "%d%%" % roundi(flight.throttle * 100), 40, CYAN, true)

	if _stick_finger >= 0:
		var reach: float = tuning.values["thumb_range"]
		draw_arc(_stick_origin, reach, 0, TAU, 48, DIM, 4)
		draw_circle(_stick_origin + (_stick_at - _stick_origin).limit_length(reach), 60, Color(CYAN, 0.6))
	else:
		var s := steer_rect()
		_text(s.get_center(), "drag to steer", 44, DIM, true)

	var c := drift_center()
	draw_circle(c, 160, Color(AMBER, 0.85 if flight.drifting else 0.15))
	draw_arc(c, 160, 0, TAU, 48, AMBER, 6)
	_text(c + Vector2(0, 18), "DRIFT", 52, PANEL if flight.drifting else AMBER, true)


func _draw_tuning() -> void:
	var d := dash_rect()
	_text(Vector2(30, d.position.y + 85), "TUNING (still flying)", 40, AMBER)
	for i in Tuning.ITEMS.size():
		var item: Array = Tuning.ITEMS[i]
		var r := row_rect(i)
		var baseline := r.get_center().y + 14
		_text(Vector2(r.position.x, baseline), item[1], 40, Color("#e8ecff"))
		_button(minus_rect(i), "-", CYAN)
		_button(plus_rect(i), "+", CYAN)
		_text(Vector2(minus_rect(i).end.x + 75, baseline), tuning.text(item[0]), 40, AMBER, true)
	_button(reset_rect(), "RESET", DIM)
