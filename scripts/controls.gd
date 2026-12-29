## Everything 2D: the marks over the window, the dashboard below it, and the thumbs.
class_name Controls
extends Control

const WINDOW_SHARE := 0.52
const HEADER := 112.0
const SWIPE := 90.0

var flight: Flight
var tuning: Tuning
var space: Space
var flash := 0.0            ## red flash after a bump
var tuning_open := false
var armed := false          ## only the ARM button changes this
var page := 0               ## which of Screens.PAGES the big screen shows
var power := [2, 2, 2]      ## weapons, shields, engines
var firing := false
var missile_held := false
var top_inset := 0.0:
	set(value):
		top_inset = value
		_frame = null

var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _throttle_finger := -1
var _drift_finger := -1
var _fire_finger := -1
var _missile_finger := -1
var _swipe_finger := -1
var _swipe_from := 0.0
var _frame: ImageTexture
var _frame_size := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Layout, all in canvas units.
func window_rect() -> Rect2:
	return Rect2(0, 0, size.x, size.y * WINDOW_SHARE)


func dash_rect() -> Rect2:
	var top := size.y * WINDOW_SHARE
	return Rect2(0, top, size.x, size.y - top)


## Everything under the header strip.
func body_rect() -> Rect2:
	var d := dash_rect()
	return Rect2(0, d.position.y + HEADER, size.x, d.size.y - HEADER)


## A slice of the body, given as shares of its height.
func _band(from: float, to: float, left := 20.0, right := 20.0) -> Rect2:
	var b := body_rect()
	return Rect2(left, b.position.y + b.size.y * from, size.x - left - right, b.size.y * (to - from))


func tune_rect() -> Rect2:
	return Rect2(20, dash_rect().position.y + 20, 220, 84)


func arm_rect() -> Rect2:
	return Rect2(size.x - 330, dash_rect().position.y + 16, 310, 92)


# Flying: radar in the middle, one big swipeable screen under it, thumbs at the bottom.
func radar_rect() -> Rect2:
	if armed:
		return _combat_screen(1)
	var r := _band(0.0, 0.30)
	return Rect2(size.x / 2.0 - 300, r.position.y, 600, r.size.y - 12)


func screen_rect() -> Rect2:
	return _band(0.30, 0.63, 200.0)


# Combat: ship, radar and target side by side, then power, then the thumbs.
func _combat_screen(i: int) -> Rect2:
	var w := (size.x - 40 - 24) / 3.0
	var r := _band(0.0, 0.27)
	return Rect2(20 + i * (w + 12), r.position.y, w, r.size.y - 12)


func ship_rect() -> Rect2:
	return _combat_screen(0)


func target_rect() -> Rect2:
	return _combat_screen(2)


func power_rect(i: int) -> Rect2:
	var r := _band(0.27, 0.48, 200.0)
	var h := (r.size.y - 12) / 3.0
	return Rect2(r.position.x, r.position.y + h * i, r.size.x, h - 8)


func throttle_rect() -> Rect2:
	var b := body_rect()
	var top := power_rect(0).position.y if armed else screen_rect().position.y
	return Rect2(30, top, 140, b.end.y - 90 - top)


func steer_rect() -> Rect2:
	var top := power_rect(2).end.y + 8 if armed else screen_rect().end.y + 8
	return Rect2(190, top, size.x * (0.50 if armed else 0.56) - 190, size.y - top)


func _thumb_scale() -> float:
	return clampf(steer_rect().size.y / 520.0, 0.7, 1.0)


func drift_center() -> Vector2:
	var s := steer_rect()
	if armed:
		return Vector2(size.x - 440, s.position.y + s.size.y * 0.79)
	return Vector2(size.x - 230, s.position.y + s.size.y * 0.5)


func drift_radius() -> float:
	return (95.0 if armed else 165.0) * _thumb_scale()


func fire_center() -> Vector2:
	var s := steer_rect()
	return Vector2(size.x - 175, s.position.y + s.size.y * 0.56)


func fire_radius() -> float:
	return 150.0 * _thumb_scale()


func missile_center() -> Vector2:
	var s := steer_rect()
	return Vector2(size.x - 440, s.position.y + s.size.y * 0.27)


func missile_radius() -> float:
	return 90.0 * _thumb_scale()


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
	if tune_rect().grow(12).has_point(at):
		tuning_open = not tuning_open
		release_all()
		return
	if tuning_open:
		_press_tuning(at)
		return
	if arm_rect().grow(12).has_point(at):
		set_armed(not armed)
		return
	# Fire comes first, so its button wins where the hit areas touch.
	if armed and _fire_finger < 0 and at.distance_to(fire_center()) < fire_radius() + 30:
		_fire_finger = finger
		firing = true
	elif armed and _missile_finger < 0 and at.distance_to(missile_center()) < missile_radius() + 25:
		_missile_finger = finger
		missile_held = true
	elif _drift_finger < 0 and at.distance_to(drift_center()) < drift_radius() + (25 if armed else 45):
		_drift_finger = finger
		flight.drifting = true
	elif _throttle_finger < 0 and throttle_rect().grow(20).has_point(at):
		_throttle_finger = finger
		_set_throttle(at.y)
	elif not armed and _swipe_finger < 0 and screen_rect().has_point(at):
		_swipe_finger = finger
		_swipe_from = at.x
	elif armed and _press_power(at):
		pass
	elif _stick_finger < 0 and steer_rect().has_point(at):
		_stick_finger = finger
		_stick_origin = at
		_stick_at = at
		flight.stick = Vector2.ZERO


## Tapping a bar moves one pip into it from whichever other system has the most.
func _press_power(at: Vector2) -> bool:
	for i in 3:
		if power_rect(i).has_point(at):
			var from := -1
			for j in 3:
				if j != i and power[j] > 0 and (from < 0 or power[j] > power[from]):
					from = j
			if from >= 0 and power[i] < 4:
				power[from] -= 1
				power[i] += 1
			return true
	return false


func set_armed(value: bool) -> void:
	if value == armed:
		return
	# Buttons move when the dashboard changes, so let go of those. Steering and throttle carry on.
	for finger in [_drift_finger, _fire_finger, _missile_finger, _swipe_finger]:
		if finger >= 0:
			release(finger)
	armed = value
	if _throttle_finger >= 0:
		release(_throttle_finger)
	Input.vibrate_handheld(30)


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
	elif finger == _swipe_finger and absf(at.x - _swipe_from) >= SWIPE:
		# Swiping left brings the next screen in, like turning a page.
		page = posmod(page - int(signf(at.x - _swipe_from)), Screens.PAGES.size())
		_swipe_from = at.x
		_swipe_finger = -1


func release(finger: int) -> void:
	if finger == _stick_finger:
		_stick_finger = -1
		flight.stick = Vector2.ZERO
	elif finger == _throttle_finger:
		_throttle_finger = -1
	elif finger == _drift_finger:
		_drift_finger = -1
		flight.drifting = false
	elif finger == _fire_finger:
		_fire_finger = -1
		firing = false
	elif finger == _missile_finger:
		_missile_finger = -1
		missile_held = false
	elif finger == _swipe_finger:
		_swipe_finger = -1


## Lets go of everything, for when the app is paused or the panel opens.
func release_all() -> void:
	for finger in [_stick_finger, _throttle_finger, _drift_finger, _fire_finger, _missile_finger, _swipe_finger]:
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
	draw_rect(d, Brass.PANEL)
	draw_rect(Rect2(d.position, Vector2(d.size.x, 8)), Brass.BRASS_LIGHT)
	draw_rect(Rect2(d.position + Vector2(0, 8), Vector2(d.size.x, 8)), Brass.BRASS_DARK)
	_button(tune_rect(), "BACK" if tuning_open else "TUNE", Brass.BRASS_LIGHT)
	if tuning_open:
		_draw_tuning()
		return
	_draw_arm()
	_draw_throttle()
	if armed:
		_draw_combat()
	else:
		_draw_flying()
	_draw_steering()


func _button(r: Rect2, label: String, color: Color, scale := 6) -> void:
	Pixel.plate(self, r, Brass.HULL, color, Brass.BRASS_DARK)
	Pixel.centred(self, r.get_center(), label, scale, color)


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
	# Where the nose points: a crosshair, or a gunsight once the weapons are armed.
	var mark := Brass.RED if armed else Brass.CYAN
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + dir * 18, c + dir * 46, mark, 4)
	if armed:
		draw_arc(c, 90, 0, TAU, 32, Color(Brass.RED, 0.8), 4)
		for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + corner * 92, c + corner * 122, Color(Brass.RED, 0.8), 8)
	# Where the ship is really going. It separates from the crosshair when drifting.
	if flight.velocity.length() > 2.0:
		var going: Variant = _project(flight.position + flight.velocity.normalized() * 100.0)
		if going != null and w.has_point(going):
			draw_arc(going, 24, 0, TAU, 20, Brass.GREEN, 4)
		else:
			_pointer(flight.position + flight.velocity.normalized() * 100.0, Color(Brass.GREEN, 0.7))
	var ring := space.rings[space.next_ring]
	_pointer(ring.global_position, Brass.AMBER)
	if flash > 0.0:
		draw_rect(w, Color(1.0, 0.2, 0.15, flash * 0.5))
	if _frame == null or _frame_size != w.size:
		_frame = Pixel.frame(w.size, top_inset)
		_frame_size = w.size
	draw_texture_rect(_frame, w, false)
	var y := 88.0 + top_inset
	Pixel.text(self, Vector2(80, y), "SPEED %d" % roundi(flight.velocity.length()), 6, Brass.CYAN)
	var race := "RING %d/%d" % [space.next_ring + 1, space.rings.size()]
	Pixel.text(self, Vector2(size.x - 80 - Pixel.width(race, 6), y), race, 6, Brass.AMBER)
	var more := "%dM  LAP %d" % [roundi(flight.position.distance_to(ring.global_position)), space.laps + 1]
	Pixel.text(self, Vector2(size.x - 80 - Pixel.width(more, 4), y + 56), more, 4, Brass.CREAM)


func _draw_arm() -> void:
	var r := arm_rect()
	Pixel.plate(self, r, Brass.RED if armed else Brass.HULL, Brass.RED.lightened(0.3), Brass.BRASS_DARK)
	Pixel.centred(self, r.get_center(), "DISARM" if armed else "ARM", 7, Brass.GLASS if armed else Brass.RED)
	# A lamp and a label between the two buttons.
	var y := tune_rect().get_center().y
	var label := "DRIFTING" if flight.drifting else ("WEAPONS ARMED" if armed else "WEAPONS SAFE")
	var mid := (tune_rect().end.x + r.position.x) / 2.0
	Pixel.centred(self, Vector2(mid + 20, y), label, 4, Brass.RED if armed else Brass.AMBER)
	Pixel.disc(self, Vector2(mid - Pixel.width(label, 4) / 2.0 - 16, y), 14, Brass.RED if armed else Brass.GREEN)


func _draw_throttle() -> void:
	var t := throttle_rect()
	var glass := Pixel.screen(self, t)
	# Lit in steps, like a row of lamps.
	var steps := 20
	var h := glass.size.y / steps
	for i in steps:
		var lit := (i + 0.5) / steps <= flight.throttle
		draw_rect(Pixel.snap(Rect2(glass.position.x + 12, glass.end.y - h * (i + 1) + 4, glass.size.x - 24, h - 8)),
			Brass.AMBER if lit else Color(Brass.AMBER, 0.12))
	var grip := glass.end.y - glass.size.y * flight.throttle
	Pixel.plate(self, Rect2(t.position.x - 8, grip - 16, t.size.x + 16, 32), Brass.BRASS, Brass.BRASS_LIGHT, Brass.BRASS_DARK)
	Pixel.centred(self, Vector2(t.get_center().x, t.end.y + 40), "%d%%" % roundi(flight.throttle * 100), 5, Brass.AMBER)


func _draw_flying() -> void:
	Screens.radar(self, Pixel.screen(self, radar_rect()), flight, space)
	var outer := screen_rect()
	var glass := Pixel.screen(self, outer)
	var name: String = Screens.PAGES[page]
	Pixel.centred(self, Vector2(glass.get_center().x, glass.position.y + 30), "<  %s  >" % name, 5, Brass.CREAM)
	for i in Screens.PAGES.size():
		var dot := Vector2(glass.get_center().x + (i - 2) * 32, glass.end.y - 20)
		draw_rect(Pixel.snap(Rect2(dot - Vector2(6, 6), Vector2(12, 12))), Brass.AMBER if i == page else Brass.AMBER_DIM.darkened(0.3))
	var inner := Rect2(glass.position + Vector2(0, 56), glass.size - Vector2(0, 104))
	match name:
		"SHIP": Screens.ship(self, inner, flight, armed)
		"MAP": Screens.map(self, inner, flight, space)
		"COMMS": Screens.comms(self, inner)
		"TRADE": Screens.trade(self, inner)
		"FLEET": Screens.fleet(self, inner)
	_round_button(drift_center(), drift_radius(), "DRIFT", Brass.AMBER, flight.drifting)


func _draw_combat() -> void:
	var ship := Pixel.screen(self, ship_rect())
	Pixel.centred(self, Vector2(ship.get_center().x, ship.position.y + 26), "YOUR SHIP", 4, Brass.CREAM)
	var unit := maxf(floorf(ship.size.y / 100.0) * 4.0, 4.0)
	Screens.ship_art(self, ship.get_center() - Vector2(0, unit), unit, Brass.AMBER, flight.throttle)
	Pixel.centred(self, Vector2(ship.get_center().x, ship.end.y - 26), "HULL 100%", 4, Brass.AMBER)
	Screens.radar(self, Pixel.screen(self, radar_rect()), flight, space)
	var target := Pixel.screen(self, target_rect())
	Pixel.centred(self, Vector2(target.get_center().x, target.position.y + 26), "TARGET", 4, Brass.CREAM)
	Pixel.centred(self, target.get_center(), "NO TARGET", 4, Brass.AMBER_DIM)
	var names := ["WEAPONS", "SHIELDS", "ENGINES"]
	for i in 3:
		var r := power_rect(i)
		Pixel.plate(self, r, Brass.HULL, Brass.BRASS, Brass.BRASS_DARK)
		Pixel.text(self, Vector2(r.position.x + 24, r.get_center().y - 18), names[i], 5, Brass.AMBER)
		var pip := (r.size.x - 290) / 4.0
		for k in 4:
			draw_rect(Pixel.snap(Rect2(r.position.x + 270 + pip * k, r.position.y + 12, pip - 12, r.size.y - 24)),
				Brass.AMBER if k < power[i] else Color(Brass.AMBER, 0.12))
	_round_button(fire_center(), fire_radius(), "FIRE", Brass.RED, firing)
	_round_button(missile_center(), missile_radius(), "MSL", Brass.RED, missile_held)
	_round_button(drift_center(), drift_radius(), "DRIFT", Brass.AMBER, flight.drifting)
	if firing or missile_held:
		Pixel.centred(self, Vector2(size.x / 2.0, window_rect().end.y - 110), "NO GUNS FITTED YET", 5, Brass.CREAM)


func _round_button(c: Vector2, radius: float, label: String, color: Color, held: bool) -> void:
	Pixel.disc(self, c, radius, Brass.BRASS_DARK)
	Pixel.disc(self, c - Vector2(0, 0 if held else 8), radius - 14, color if held else color.darkened(0.72))
	Pixel.centred(self, c - Vector2(0, 0 if held else 8), label, 8 if radius > 120 else 6, Brass.GLASS if held else color)


func _draw_steering() -> void:
	if _stick_finger >= 0:
		var reach: float = tuning.values["thumb_range"]
		draw_arc(_stick_origin, reach, 0, TAU, 48, Brass.BRASS, 4)
		Pixel.disc(self, _stick_origin + (_stick_at - _stick_origin).limit_length(reach), 60, Color(Brass.CYAN, 0.6))
	else:
		var s := steer_rect()
		Pixel.centred(self, s.get_center() - Vector2(20, 0), "DRAG TO STEER", 4, Brass.AMBER_DIM)


func _draw_tuning() -> void:
	var d := dash_rect()
	Pixel.text(self, Vector2(280, d.position.y + 46), "TUNING (STILL FLYING)", 5, Brass.AMBER)
	for i in Tuning.ITEMS.size():
		var item: Array = Tuning.ITEMS[i]
		var r := row_rect(i)
		Pixel.text(self, Vector2(r.position.x, r.get_center().y - 18), item[1], 5, Brass.CREAM)
		_button(minus_rect(i), "-", Brass.CYAN)
		_button(plus_rect(i), "+", Brass.CYAN)
		Pixel.centred(self, Vector2(minus_rect(i).end.x + 75, r.get_center().y), tuning.text(item[0]), 5, Brass.AMBER)
	_button(reset_rect(), "RESET", Brass.BRASS_LIGHT)
