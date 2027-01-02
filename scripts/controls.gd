## The cockpit: its picture, what is lit on top of it, and the thumbs.
## Input arrives in canvas units; drawing and layout are in the picture's own pixels.
class_name Controls
extends Control

const SWIPE := 90.0         ## canvas units a thumb travels to turn the page
const THROTTLE_TRAVEL := 72.0
const TAP_TIME := 0.3       ## seconds; a shorter touch is a tap, a longer one a hold
const TAP_SLOP := 30.0      ## canvas units a tapping thumb may wander
const AIM_TIME := 0.45      ## the same two for a tap out of the window, where the
const AIM_SLOP := 54.0      ## thumb also steers and is rarely quite still
const PLACE_REACH := 30.0   ## art pixels round a small or far off thing that still hit it
const EDGE := 16            ## art pixels of picture mirrored past its edges, for when it moves
const NEAR := 12.0          ## art pixels round a left hand control that are still its own
const BAR := 4              ## art pixels: a canopy bar thinner than this hides nothing from a tap
const LINE_UP := 0.1         ## radians off the star the drive will still start at
const HOLD := 0.2            ## and how far the nose may wander while it winds up

var flight: Flight
var tuning: Tuning
var space: Space
var combat: Combat
var docking: Docking
var sound: Sound
var cruise: Cruise
var economy: Economy
var damage := Damage.new()
var sway := Sway.new()
var active := true          ## false while docked, when the hangar has the screen
var flash := 0.0            ## red flash after a bump
var tuning_open := false
var armed := false          ## only the ARM button changes this
var page := 0               ## which of Screens.PAGES the middle monitor shows
var power := [2, 2, 2]      ## weapons, shields, engines
var firing := false
var lasing := false
var missile_held := false
var drift_locked := false    ## a tap on DRIFT keeps it on, leaving the thumb free to fire
var top_inset := 0.0        ## canvas units hidden by a camera notch
var settle: Callable        ## pays the bounty
var card_time := 0.0        ## seconds the bounty card stays up after a refusal
var answer_left: Callable   ## seconds the patrol still waits
var sides: Callable         ## the two war fleets to choose between, or []
var join: Callable          ## takes side 1 or 2
var hunting := false        ## armed near a station: pirates find you once you are clear
var map_open := false       ## the star map has the screen
var gps_far := ""           ## the star the GPS wants a jump to
var open_map: Callable
var open_places: Callable
var pick_place: Callable    ## a place tapped through the window becomes the course
var hopping: Callable       ## whether a hop across a world is under way
var hop_to: Callable        ## the place one would take you to, or ""
var hop_button: Callable    ## starts it or calls it off
var jumping := 0.0          ## seconds left in a gate tunnel
var course_text := ""
var jump_ly := 0.0          ## how long the next jump is, or zero when there is none
var fuel := 0.0
var jump_aim := Vector3.ZERO ## the way to the star the drive would jump to
var jump_name := ""
var sling_ly := 0.0       ## how far a slingshot from here would throw you, or zero
var hole_at := 1.0e12     ## radii out from a black hole
var charging := 0.0       ## seconds before the drive fires
var jump: Callable
var can_scan_system: Callable
var scan_system: Callable
var to_study: Callable      ## worlds here still to be looked at closely
var _swipe_y := 0.0
var _swipe_time := 0.0

var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _throttle_finger := -1
var _drift_finger := -1
var _fire_finger := -1
var _missile_finger := -1
var _laser_finger := -1
var _swipe_finger := -1
var _swipe_from := 0.0
var _drift_time := 0.0
var _drift_was_locked := false
var _taps := {}             ## finger -> [where it landed, seconds down], for tapping what is outside
const PLAIN_COCKPIT := preload("res://art/cockpit.png")
var _art: Texture2D = PLAIN_COCKPIT
var _pixels := {}           ## cockpit picture -> its pixels, to tell window from cockpit
var _own_cockpit := ""
var preview := ""           ## a cockpit the debug menu is showing instead of yours
var hull_faction := -1      ## whose cockpit this is, or -1 for the first one
var hull_size := 0
var crown := 0.0            ## rows of the picture above the 780, seen on tall screens
var _own_name := ""
var _fitted := ""
const ADVERT_FACTION := 1   ## the Combine
const ADVERTS := [["DRINK NOVA COLA!", "ICE COLD IN EVERY HOLD"],
	["DRINK NOVA COLA!", "NOW 2 FOR 1 AT ALL HUBS"], ["CHAIRMAN CLASS", "YOU HAVE EARNED IT"]]
const ADVERT_ROWS := [51.0, 78.0, 43.0]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The picture fills the width and sits on the bottom edge, so thumbs find
## the same places on every phone. Short screens lose some of the roof.
func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func to_canvas(art: Vector2) -> Vector2:
	return art_origin() + art * art_scale()


## The cockpit of the ship you are in: its own picture if it has one. `called` is the ship's name.
func cockpit(path: String, called := "") -> void:
	_own_cockpit = path
	_own_name = called
	_fit(preview if preview != "" else path)


## The debug menu looks round another ship's cockpit; "" goes back to yours.
func try_cockpit(path: String) -> void:
	preview = path
	_fit(path if path != "" else _own_cockpit)


func _fit(path: String) -> void:
	_art = load(path) if path != "" else PLAIN_COCKPIT
	# The file is named for the power and the size: art/cockpits/mandate_large.png.
	var name := path.get_file().get_basename()
	hull_faction = Designs.FACTIONS.find(name.get_slice("_", 0))
	var sizes := Shipyard.SIZE_NAMES.map(func(s: String) -> String: return s.to_lower())
	hull_size = maxi(sizes.find(name.get_slice("_", 1)), 0)
	crown = _art.get_height() - Cockpit.ART.y
	Cockpit.use(name)
	Screens.hull_faction = hull_faction
	if name != _fitted:
		_fitted = name
		damage.fit()
	# Looking round another's cockpit, it is that power's first ship of the size.
	Screens.hull_name = Shipyard.NAMES[hull_faction][hull_size * 2] if preview != "" and hull_faction >= 0 else _own_name
	queue_redraw()


## The Combine sells the space over your head: the boards in its bigger ships.
func _draw_advert() -> void:
	if Cockpit.dressed and Cockpit.layout.has("ADVERT"):
		Pixel.centred(self, Cockpit.layout.ADVERT, ADVERTS[0][0], 1, Color("#ff78c4"))
	if hull_faction != ADVERT_FACTION or hull_size == 0:
		return
	var lines: Array = ADVERTS[hull_size - 1]
	var y: float = ADVERT_ROWS[hull_size - 1]
	Pixel.centred(self, Vector2(180, y - 7), lines[0], 1, Color("#ff78be"))
	Pixel.centred(self, Vector2(180, y + 7), lines[1], 1, Color("#96e1ff"))


func to_art(at: Vector2) -> Vector2:
	return (at - art_origin()) / art_scale()


## Where the 3D view goes: its middle lines up with the gunsight.
func view_rect() -> Rect2:
	var aim := to_canvas(Cockpit.AIM).y
	var half := maxf(aim, (Cockpit.VIEW_ROWS - Cockpit.AIM.y) * art_scale())
	return Rect2(0, aim - half, size.x, half * 2.0)


## Highest art row that is on screen and clear of a notch.
func top_row() -> float:
	return clampf(to_art(Vector2(0, top_inset)).y, 0.0, 200.0)


## The row the words in the window are set out from: lower where a cockpit has something in the way.
func word_row() -> float:
	return top_row() + Cockpit.layout.get("TOP", 0.0)


## Words in the window. Round a faction's own cockpit they have a dark edge: its frame can be behind them.
func _say(at: Vector2, text: String, scale: int, colour: Color) -> void:
	if Cockpit.dressed:
		for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			Pixel.centred(self, at + off, text, scale, Color(Holo.INK, 0.8 * colour.a))
	Pixel.centred(self, at, text, scale, colour)


func tune_rect() -> Rect2:
	return Rect2(4, top_row() + 44, 40, 17)


func row_rect(i: int) -> Rect2:
	return Rect2(20, 456 + i * 32, 320, 27)


func minus_rect(i: int) -> Rect2:
	var r := row_rect(i)
	return Rect2(196, r.position.y, 40, r.size.y)


func plus_rect(i: int) -> Rect2:
	var r := row_rect(i)
	return Rect2(296, r.position.y, 40, r.size.y)


func reset_rect() -> Rect2:
	return Rect2(24, 718, 70, 28)


func _input(event: InputEvent) -> void:
	if flight == null or not active or map_open:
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


func tick(delta: float) -> void:
	_drift_time += delta
	card_time = maxf(card_time - delta, 0.0)
	_swipe_time += delta
	for finger in _taps:
		_taps[finger][1] += delta


func press(finger: int, at: Vector2) -> void:
	var art := to_art(at)
	var near := _near_control(art)
	if tune_rect().grow(5).has_point(art):
		sound.play("click")
		tuning_open = not tuning_open
		release_all()
		return
	if tuning_open:
		_press_tuning(art)
		return
	if card_shown() and pay_rect().grow(4).has_point(art):
		settle.call()
		return
	if sides.is_valid() and not (sides.call() as Array).is_empty():
		for side in [1, 2]:
			if side_rect(side).grow(3).has_point(art):
				sound.play("click")
				join.call(side)
				return
	if jumping > 0.0 and (Cockpit.ARM_HIT.has_point(art) or Cockpit.CRUISE_HIT.has_point(art)):
		return
	if jump_shown() and jump_hit().grow(3).has_point(art):
		var no := jump_blocked()
		if no == "" or charging > 0.0:
			jump.call()
		else:
			combat.say(no)
			sound.play("deny")
		return
	if cruise_shown() and Cockpit.CRUISE_HIT.has_point(art):
		_press_cruise()
		return
	if cruise.active() and Cockpit.DOCK_HIT.has_point(art):
		cruise.autopilot = not cruise.autopilot
		flight.stick = Vector2.ZERO
		sound.play("click")
		return
	if Cockpit.ARM_HIT.has_point(art):
		if cruise.active():
			combat.say("GUNS LOCKED IN CRUISE")
			sound.play("deny")
			return
		if docking.inside:
			combat.say("GUNS LOCKED INDOORS")
			sound.play("deny")
			return
		set_armed(not armed)
		return
	if not cruise.active() and docking.can_hail(flight) and Cockpit.DOCK_HIT.has_point(art):
		if StarSystem.hangar(docking.in_reach(flight)) and economy.law.wanted():
			card_time = 8.0
			combat.say("REFUSED: YOU HAVE A BOUNTY")
			sound.play("deny")
			return
		if docking.dead:
			combat.say("NOBODY ANSWERS")
			sound.play("deny")
			return
		docking.hail(flight)
		combat.say("CLEARED TO DOCK" if StarSystem.hangar(docking.cleared_for) else "%s: COME ON DOWN" % Economy.PORT_SHORT[docking.cleared_for])
		sound.play("cleared")
		Input.vibrate_handheld(30)
		return
	if system_scan_shown() and Cockpit.SYSTEM_SCAN_HIT.grow(3).has_point(art):
		scan_system.call()
		return
	if mine_shown() and space.mining.can_scan() and not system_scan_shown() and Cockpit.SCAN_HIT.grow(3).has_point(art):
		space.mining.scan()
		combat.say("SCANNING THE ROCKS", Mining.SCAN_TIME)
		sound.play("scan")
		return
	if mine_shown() and space.mining.can_cut() and _laser_finger < 0 and art.distance_to(Cockpit.FIRE_AT) < Cockpit.FIRE_RADIUS + 6:
		_laser_finger = finger
		lasing = true
		if space.mining.overheated:
			sound.play("deny")
		return
	if armed and _fire_finger < 0 and art.distance_to(Cockpit.FIRE_AT) < Cockpit.FIRE_RADIUS + 6:
		_fire_finger = finger
		firing = true
	elif armed and _missile_finger < 0 and art.distance_to(Cockpit.MISSILE_AT) < Cockpit.MISSILE_RADIUS + 6:
		_missile_finger = finger
		missile_held = true
		combat.launch(flight)
	elif _drift_finger < 0 and not cruise.cruising() and Cockpit.DRIFT_HIT.has_point(art):
		_drift_finger = finger
		_drift_time = 0.0
		_drift_was_locked = drift_locked
		drift_locked = false
		flight.drifting = true
	elif _throttle_finger < 0 and (near == "throttle" or Cockpit.THROTTLE_HIT.has_point(art)):
		_throttle_finger = finger
		_set_throttle(art.y)
	elif armed and _on_monitor(Cockpit.RIGHT, art):
		combat.next_part()
		sound.play("target")
	elif _on_monitor(Cockpit.RIGHT, art) and open_places.is_valid():
		open_places.call()
	elif near == "pages" or _on_monitor(Cockpit.LEFT, art):
		if armed:
			_press_power(Cockpit.in_screen(Cockpit.LEFT, art).x)
		elif _swipe_finger < 0:
			_swipe_finger = finger
			_swipe_from = at.x
			_swipe_y = at.y
			_swipe_time = 0.0
	elif (_stick_finger >= 0 or art.x >= Cockpit.STEER_EDGE) and (art.y < 500.0 or through_window(at)):
		_taps[finger] = [at, 0.0]
	# The joystick comes last: only a thumb that is on nothing else steers.
	elif near == "" and _stick_finger < 0 and art.x < Cockpit.STEER_EDGE:
		_taps[finger] = [at, 0.0]
		_stick_finger = finger
		_stick_origin = at
		_stick_at = at
		flight.stick = Vector2.ZERO


func _on_monitor(screen: Dictionary, art: Vector2) -> bool:
	return Rect2(0, 0, screen.w, screen.h).grow(3).has_point(Cockpit.in_screen(screen, art))


## The left hand control or glass a thumb is on, or just by, or "". Right on one
## comes before near another.
func _near_control(art: Vector2) -> String:
	if Cockpit.THROTTLE_HIT.has_point(art):
		return "throttle"
	if _on_monitor(Cockpit.LEFT, art):
		return "pages"
	if Cockpit.THROTTLE_HIT.grow(NEAR).has_point(art):
		return "throttle"
	var left: Dictionary = Cockpit.LEFT
	if Rect2(0, 0, left.w, left.h).grow(NEAR).has_point(Cockpit.in_screen(left, art)):
		return "pages"
	var radar: Dictionary = Cockpit.RADAR
	if Rect2(0, 0, radar.w, radar.h).grow(NEAR).has_point(Cockpit.in_screen(radar, art)) \
			or Cockpit.THROTTLE_READOUT.grow(NEAR).has_point(art):
		return "glass"
	return ""


## Whether a point of the screen looks out through the window, with none of the
## cockpit in the way. The picture is clear where the window is.
func through_window(at: Vector2) -> bool:
	var spot := Vector2i((_art_transform().affine_inverse() * at).floor())
	if _clear(spot):
		return true
	return [Vector2i(BAR, 0), Vector2i(0, BAR)].any(func(way: Vector2i) -> bool:
		return _clear(spot - way) and _clear(spot + way))


func _clear(spot: Vector2i) -> bool:
	if not _pixels.has(_art):
		var image := _art.get_image()
		if image.is_compressed():
			image.decompress()
		_pixels[_art] = image
	var picture: Image = _pixels[_art]
	var size_px := picture.get_size()
	# Above the picture is roof; past its sides and bottom it carries on mirrored.
	spot.y += int(crown)
	if spot.y < 0:
		return false
	if spot.x < 0:
		spot.x = -1 - spot.x
	elif spot.x >= size_px.x:
		spot.x = 2 * size_px.x - 1 - spot.x
	if spot.y >= size_px.y:
		spot.y = 2 * size_px.y - 1 - spot.y
	return picture.get_pixelv(spot.clamp(Vector2i.ZERO, size_px - Vector2i.ONE)).a < 0.5


## The cruise button is there whenever you are out flying and not coming in to dock.
func cruise_shown() -> bool:
	return cruise.active() or (docking.phase == Docking.Phase.FREE and not docking.inside and not docking.cleared)


## SCAN SYSTEM is there out in the wild, until it has been done.
func system_scan_shown() -> bool:
	return active and can_scan_system.is_valid() and can_scan_system.call() and not combat.fighting() \
		and docking.phase == Docking.Phase.FREE and not docking.inside and not docking.cleared \
		and not (cruise.active() and jump_shown())


## The mining controls are there among rocks, with the guns away and nothing else on.
func mine_shown() -> bool:
	return active and not armed and space.mining.active and not cruise.active() and not combat.fighting() \
		and docking.phase == Docking.Phase.FREE and not docking.inside and not docking.cleared


## The jump button is there when the course goes on by drive.
func jump_shown() -> bool:
	if jump_ly <= 0.0 or not cruise_shown() or cruise.threading:
		return false
	return cruise.active() or not docking.can_hail(flight)


func jump_hit() -> Rect2:
	return Cockpit.CRUISE_JUMP_HIT if cruise.active() else Cockpit.JUMP_HIT


## Deep enough by a black hole that the jump would be thrown further.
func slinging() -> bool:
	return sling_ly > 0.0 and hole_at < BlackHoles.SLING


## How far the nose is off the star, in radians.
func off_star() -> float:
	return 0.0 if jump_aim == Vector3.ZERO else flight.forward().angle_to(jump_aim)


## Why the drive will not fire here, or "". `slack` is how far off the star it allows.
func jump_blocked(slack := LINE_UP) -> String:
	if combat.fighting() or combat.countdown >= 0.0:
		return "NOT UNDER FIRE"
	if (Atlas.JUMP_MAX if slinging() else jump_ly) > fuel:
		return "NOT ENOUGH FUEL"
	if flight.position.distance_to(docking.mouth()) < 1500.0 or flight.position.distance_to(docking.picket()) < 800.0:
		return "TOO CLOSE TO THE STATION"
	if off_star() > slack:
		return "LINE UP WITH THE STAR" if charging <= 0.0 else "OFF THE STAR: DRIVE STOPPED"
	return ""


func _clear_of_gates() -> bool:
	return docking.system.gates().all(func(g: String) -> bool:
		return flight.position.distance_to(docking.system.local(g)) >= Main.PATROLLED.gate)


## Whether the cruise button means a hop across this world just now.
func hop_open() -> bool:
	return hopping.is_valid() and (hopping.call() or hop_to.call() != "")


## Why the drive will not engage here, or "".
func cruise_blocked() -> String:
	if combat.fighting() or combat.countdown >= 0.0:
		return "PATROL TOO CLOSE" if combat.patrolled() else "PIRATES TOO CLOSE"
	var lock := cruise.locked_by(flight.position, flight.forward())
	if lock != "":
		if docking.system.is_body(lock):
			var word := "CLIMB FIRST" if cruise.too_low(lock, flight.position) else "PULL AWAY"
			return "%s: %s" % [StarSystem.NAMES[lock], word]
		return "%s: %dM MORE" % [StarSystem.NAMES[lock], ceili(-cruise.clear_of(lock, flight.position))]
	return ""


func _press_cruise() -> void:
	if hop_open():
		hop_button.call()
		return
	if cruise.active():
		var was := cruise.cruising()
		cruise.drop(flight)
		combat.say("CRUISE OFF")
		sound.play("cleared" if was else "click")
		return
	var why := cruise_blocked()
	if why != "":
		combat.say(why)
		sound.play("deny")
		return
	release_all()
	set_armed(false)
	cruise.engage(flight, economy.usual_course())
	sound.play("arm")
	Input.vibrate_handheld(30)


## Tapping a column moves one pip into it from whichever other system has the most.
func _press_power(x: float) -> void:
	var i := clampi(int(x / (Cockpit.LEFT.w / 3.0)), 0, 2)
	var from := -1
	for j in 3:
		if j != i and power[j] > 0 and (from < 0 or power[j] > power[from]):
			from = j
	if from >= 0 and power[i] < 4:
		power[from] -= 1
		power[i] += 1
		sound.play("click")


func set_armed(value: bool) -> void:
	if value == armed:
		return
	# What the buttons do changes, so let go of them. Steering, throttle and drift carry on.
	for finger in [_fire_finger, _missile_finger, _laser_finger, _swipe_finger]:
		if finger >= 0:
			release(finger)
	armed = value
	hunting = armed
	if armed and _clear_of_stations():
		hunting = false
		combat.provoke()
	sound.play("arm" if armed else "disarm")
	Input.vibrate_handheld(30)


func _clear_of_stations() -> bool:
	return flight.position.distance_to(docking.mouth()) >= Main.PATROLLED.kestrel \
		and flight.position.distance_to(docking.picket()) >= Main.PATROLLED.picket \
		and _clear_of_gates()


func card_shown() -> bool:
	return active and economy != null and economy.law.wanted() and (combat.patrolled() or card_time > 0.0)


func pay_rect() -> Rect2:
	return Rect2(80, word_row() + 152, 200, 34)


func _draw_card() -> void:
	if not card_shown():
		return
	var short := economy.law.fine > economy.credits
	var r := pay_rect()
	Pixel.plate(self, r, Color("#b8551a"), Color("#ffb340"), Color("#5a2408"))
	var top := "SURRENDER: ALL CR AND CARGO" if short else "PAY BOUNTY: %d CR" % economy.law.fine
	Pixel.centred(self, r.get_center() + Vector2(0, -6), top, 1, Holo.CREAM)
	if combat.hold_fire:
		Pixel.centred(self, r.get_center() + Vector2(0, 7), "THEY FIRE IN %dS" % ceili(answer_left.call()), 1, Holo.CREAM)


func side_rect(side: int) -> Rect2:
	return Rect2(80, word_row() + 152 + (side - 1) * 38, 200, 34)


func _draw_sides() -> void:
	var names: Array = sides.call() if sides.is_valid() else []
	for i in names.size():
		var r := side_rect(i + 1)
		Pixel.plate(self, r, Color(Holo.GLASS, 0.92), Holo.ORANGE if i == 0 else Holo.CYAN, Holo.DIM)
		Pixel.centred(self, r.get_center() + Vector2(0, -6), "FIGHT FOR %s" % names[i], 1, Holo.CREAM)
		Pixel.centred(self, r.get_center() + Vector2(0, 7), "ATTACKING" if i == 0 else "DEFENDING", 1, Holo.ORANGE if i == 0 else Holo.CYAN)


## A quick tap on a ship picks it as the target; on a station, gate, pod, planet,
## moon or the sun it becomes the course, as picking it from the list does.
func _tap(at: Vector2) -> void:
	if not through_window(at):
		return
	var best: Combat.Pirate = null
	var best_distance := 45.0 * art_scale()
	for p in combat.everyone():
		var seen: Variant = _project(p.position)
		if seen == null:
			continue
		var shown: Vector2 = seen
		var apart := at.distance_to(seen)
		# A big ship is tapped anywhere along its length.
		if p.size > 0:
			var half: Vector3 = p.forward * Battle.LENGTH[p.size] * 0.45
			var bow: Variant = _project(p.position + half)
			var stern: Variant = _project(p.position - half)
			if bow != null and stern != null:
				shown = Geometry2D.get_closest_point_to_segment(at, bow, stern)
				apart = at.distance_to(shown)
		if apart < best_distance and through_window(shown):
			best = p
			best_distance = apart
	var place := place_under(at, best_distance if best != null else INF)
	if place != "":
		if pick_place.is_valid():
			pick_place.call(place)
	elif best != null:
		# Tapping a bystander again lets them go.
		if (best.civil != null or best.navy >= 0) and combat.target == best:
			combat.target = combat.pirates[0] if not combat.pirates.is_empty() else null
		else:
			combat.target = best
		sound.play("target")


## The place seen under a point of the window, or "". Small things (stations, the gate,
## pods) must be nearer the point than `beat`; worlds are found only when nothing else is.
func place_under(at: Vector2, beat := INF) -> String:
	if not through_window(at):
		return ""
	var system := docking.system
	var eye := space.eye
	var found := ""
	var nearest := beat
	for place in _seen_places():
		var to := _place_at(place)
		var seen: Variant = _project(to)
		if seen == null or _hidden(to - eye, eye):
			continue
		# A station close up is as big as it looks.
		var reach := PLACE_REACH * art_scale()
		if StarSystem.hangar(place):
			var half := docking.design(place).bounds.size.length() / 4.0
			var edge: Variant = _project(to + space.into.inverse() * space.camera.global_basis.x * half)
			if edge != null:
				reach = maxf(reach, (seen as Vector2).distance_to(edge))
		var off := at.distance_to(seen)
		# A small thing behind the cockpit cannot be seen; a big station shows round it.
		if reach <= PLACE_REACH * art_scale() and not through_window(seen):
			continue
		if off < reach and off < nearest:
			found = place
			nearest = off
	if found != "" or beat < INF:
		return found
	var ray := _ray(at)
	# A far world is a point of light: give it the same room as other small things.
	var slack := ray.angle_to(_ray(at + Vector2(PLACE_REACH * art_scale(), 0)))
	var closest := INF
	for body: String in system.bodies():
		var to := system.local(body) - eye
		var size := asin(minf(system.radius(body) / to.length(), 1.0))
		var gap := to.length() - system.radius(body)
		if size < slack:
			var seen: Variant = _project(eye + to)
			if seen == null or not through_window(seen):
				continue
		if ray.angle_to(to) <= maxf(size, slack) and gap < closest:
			found = body
			closest = gap
	return found


## The direction out of the window through a point of it.
func _ray(at: Vector2) -> Vector3:
	var view := view_rect()
	var vp := space.camera.get_viewport().get_visible_rect().size
	return space.into.inverse() * space.camera.project_ray_normal((at - view.position) / view.size * vp)


## The small things that are drawn just now: the station and outpost here, the nearest
## gate, pods adrift, a cry for help and whatever wears the course mark.
func _seen_places() -> Array:
	var system := docking.system
	var here: Array = system.sites.keys().filter(func(n: String) -> bool:
		return not WarZone.war_site(n) and n != "belt" and not n.begins_with("ring:"))
	if system.marked:
		here.append("distress")
	if not system.calls().is_empty():
		var calls := system.calls()
		for name: String in [docking.host, docking.rock]:
			if calls.has(name):
				here.append(name)
		var gate := ""
		for name: String in system.gates():
			if gate == "" or flight.position.distance_to(system.local(name)) < flight.position.distance_to(system.local(gate)):
				gate = name
		if gate != "":
			here.append(gate)
	here = here.filter(func(n: String) -> bool:
		return flight.position.distance_to(_place_at(n)) < Space.SEEN)
	# The marks show at any distance: a tap on one means what it names, not a world behind.
	if not docking.leaving and not docking.cleared:
		var heading: String = cruise.target if cruise.active() else _usual_course()
		if not system.is_body(heading) and (system.places.has(heading) or system.sites.has(heading)):
			here.append(heading)
		if system.marked:
			here.append("distress")
	return here


## Whether a world stands between the eye and something this far off in that direction.
func _hidden(to: Vector3, eye: Vector3) -> bool:
	var system := docking.system
	for body: String in system.bodies():
		var middle := system.local(body) - eye
		var along := middle.dot(to.normalized())
		if along > 0.0 and along < to.length() \
				and (middle - to.normalized() * along).length() < system.radius(body):
			return true
	return false


func drag(finger: int, at: Vector2) -> void:
	if _taps.has(finger) and at.distance_to(_taps[finger][0]) > AIM_SLOP:
		_taps.erase(finger)
	if finger == _stick_finger:
		_stick_at = at
		var reach: float = tuning.values["thumb_range"]
		var offset := ((at - _stick_origin) / reach).limit_length(1.0)
		var up := -offset.y
		if tuning.values["invert"] > 0.5:
			up = -up
		flight.stick = Vector2(offset.x, up)
	elif finger == _throttle_finger:
		_set_throttle(to_art(at).y)
	elif finger == _swipe_finger and Screens.PAGES[page] == "MAP" and _swipe_y - at.y >= SWIPE:
		# A swipe up on the map page opens the whole galaxy.
		_swipe_finger = -1
		open_map.call()
	elif finger == _swipe_finger and absf(at.x - _swipe_from) >= SWIPE:
		# Swiping left brings the next screen in, like turning a page.
		page = posmod(page - int(signf(at.x - _swipe_from)), Screens.PAGES.size())
		_swipe_from = at.x
		_swipe_finger = -1
		sound.play("click")


func release(finger: int) -> void:
	if _taps.has(finger):
		if _taps[finger][1] < AIM_TIME:
			_tap(_taps[finger][0])
		_taps.erase(finger)
	if finger == _stick_finger:
		_stick_finger = -1
		flight.stick = Vector2.ZERO
	elif finger == _throttle_finger:
		_throttle_finger = -1
	elif finger == _drift_finger:
		_drift_finger = -1
		drift_locked = _drift_time < TAP_TIME and not _drift_was_locked
		flight.drifting = drift_locked
	elif finger == _fire_finger:
		_fire_finger = -1
		firing = false
	elif finger == _missile_finger:
		_missile_finger = -1
		missile_held = false
	elif finger == _laser_finger:
		_laser_finger = -1
		lasing = false
	elif finger == _swipe_finger:
		_swipe_finger = -1
		if _swipe_time < TAP_TIME and Screens.PAGES[page] == "MAP" and open_map.is_valid():
			open_map.call()


## Lets go of everything, for when the app is paused or the panel opens.
func release_all() -> void:
	_swipe_time = TAP_TIME
	for finger in [_stick_finger, _throttle_finger, _drift_finger, _fire_finger, _missile_finger, _laser_finger, _swipe_finger]:
		if finger >= 0:
			release(finger)
	_taps.clear()
	drift_locked = false
	flight.drifting = false


func _set_throttle(y: float) -> void:
	flight.throttle = clampf((768.0 - y) / THROTTLE_TRAVEL, 0.0, 1.0)


func _press_tuning(art: Vector2) -> void:
	for i in Tuning.ITEMS.size():
		var key: String = Tuning.ITEMS[i][0]
		if minus_rect(i).has_point(art):
			tuning.nudge(key, -1)
			sound.play("click")
		elif plus_rect(i).has_point(art):
			tuning.nudge(key, 1)
			sound.play("click")
	if reset_rect().has_point(art):
		tuning.reset()
	tuning.apply(flight)


## Draws in art pixels from here on.
func _art_space(extra := Transform2D.IDENTITY) -> void:
	draw_set_transform_matrix(_art_transform(extra))


## From art pixels to the canvas, with the cockpit's lean and shake.
func _art_transform(extra := Transform2D.IDENTITY) -> Transform2D:
	var s := art_scale()
	var jolt := Transform2D.IDENTITY
	if damage.jolt != Vector2.ZERO:
		# Grown a touch while it shakes, so no gap opens at the sides.
		var middle := Cockpit.ART / 2.0
		jolt = Transform2D(0.0, Vector2.ONE * 1.025, 0.0, middle * -0.025 + damage.jolt)
	var lean := Transform2D(0.0, sway.offset)
	return Transform2D(0.0, Vector2(s, s), 0.0, art_origin()) * lean * jolt * extra


## The cockpit picture, carried on past its sides and bottom so that leaning
## never opens a gap at the edge of the screen. Drawn on `on`: here, or the sunlight.
func draw_picture(on: CanvasItem) -> void:
	var w := Cockpit.ART.x
	var h := Cockpit.ART.y + crown
	for x: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(-1, 2.0 * w)]:
		for y: Vector2 in [Vector2(1, 0), Vector2(-1, 2.0 * h)]:
			# x and y are each [scale, shift]: as it is, or mirrored about an edge.
			var from := Rect2(0, 0, w, h)
			if x.x < 0.0:
				from.position.x = 0.0 if x.y == 0.0 else w - EDGE
				from.size.x = EDGE
			if y.x < 0.0:
				from.position.y = h - EDGE
				from.size.y = EDGE
			on.draw_set_transform_matrix(_art_transform(Transform2D(Vector2(x.x, 0), Vector2(0, y.x), Vector2(x.y, y.y - crown))))
			on.draw_texture_rect_region(_art, from, from)


## Where the throttle handle is in its slot.
func _lever_at() -> Vector2:
	return Cockpit.THROTTLE_LOW.lerp(Cockpit.THROTTLE_HIGH, flight.throttle)


## The handle that belongs to a faction's own cockpit, on the same as its picture.
func draw_handle(on: CanvasItem) -> void:
	if Cockpit.lever != null and flight != null:
		on.draw_set_transform_matrix(_art_transform())
		on.draw_texture(Cockpit.lever, (_lever_at() + Cockpit.layout.LEVER).round())


func _draw() -> void:
	if flight == null:
		return
	_draw_window_marks()
	# Very tall screens have room above the picture: close the roof.
	var roof := art_origin().y - crown * art_scale()
	if roof > 0:
		draw_rect(Rect2(0, 0, size.x, roof + EDGE * art_scale()), Holo.HULL)
	draw_picture(self)
	_art_space()
	_draw_advert()
	Holo.tint(hull_faction)
	Screens.hull_size = hull_size
	_draw_monitors()
	for screen in [Cockpit.LEFT, Cockpit.RADAR, Cockpit.RIGHT]:
		_art_space(Cockpit.on_screen(screen))
		if screen == Cockpit.RADAR:
			# The break up stays inside the round glass.
			_art_space(Cockpit.on_screen(screen) * Transform2D(0.0, Vector2(14, 14)))
			damage.draw_static(self, Vector2(screen.w, screen.h) - Vector2(28, 28))
			continue
		damage.draw_static(self, Vector2(screen.w, screen.h))
	_art_space()
	damage.draw_console(self)
	_draw_controls()
	_draw_hud()
	Holo.tint(-1)
	_draw_card()
	_draw_sides()
	damage.draw_alarm(self, combat, top_row())
	# The corner buttons stay still, like MAP.
	_art_space(Transform2D(0.0, -sway.offset))
	if active:
		_button(tune_rect(), "BACK" if tuning_open else "TUNE", Holo.BLUE)
	if tuning_open:
		_draw_tuning()


func _button(r: Rect2, text: String, color: Color) -> void:
	Pixel.plate(self, r, Holo.GLASS, color, Holo.DIM)
	Pixel.centred(self, r.get_center(), text, 1, Holo.LIGHT)


func _draw_monitors() -> void:
	_art_space(Cockpit.on_screen(Cockpit.RADAR))
	Screens.radar(self, Vector2(Cockpit.RADAR.w, Cockpit.RADAR.h), flight, space, combat)
	_art_space(Cockpit.on_screen(Cockpit.LEFT))
	var left := Vector2(Cockpit.LEFT.w, Cockpit.LEFT.h)
	if armed:
		Screens.power_panel(self, left, power)
	else:
		Screens.page(self, left, page, flight, space, armed, combat, docking, economy, gps_far)
	_art_space(Cockpit.on_screen(Cockpit.RIGHT))
	var right := Vector2(Cockpit.RIGHT.w, Cockpit.RIGHT.h)
	if armed or (combat.target != null and combat.target.civil != null and not docking.cleared):
		Screens.target(self, right, flight, combat)
	elif (docking.cleared or docking.phase != Docking.Phase.FREE) \
			and not docking.system.on_ground(docking.port if docking.phase != Docking.Phase.FREE else docking.cleared_for):
		Screens.docking(self, right, flight, docking)
	else:
		Screens.nav(self, right, flight, economy, cruise)


## A word on a button cap, outlined so it reads on any colour.
func _cap_label(at: Vector2, text: String, scale: int, cap: Color) -> void:
	for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		Pixel.centred(self, at + off, text, scale, cap.darkened(0.8))
	Pixel.centred(self, at, text, scale, Color("#fffaec"))


func _round_button(c: Vector2, radius: float, text: String, held: bool) -> void:
	Pixel.disc(self, c + Vector2(0, 3), radius + 3, Holo.INK)
	Pixel.disc(self, c, radius, Color("#7a1418"))
	Pixel.disc(self, c - Vector2(0, 0 if held else 2), radius - 3, Holo.RED if held else Color("#c42a30"))
	_cap_label(c, text, 2 if radius > 28 else 1, Holo.RED)


func _draw_controls() -> void:
	if Cockpit.dressed:
		_draw_dressed()
	else:
		_draw_lever()
	_draw_buttons()


## Throttle lever, riding in its slot, and the readout of the first cockpit.
func _draw_lever() -> void:
	var lever := _lever_at()
	draw_line(Cockpit.THROTTLE_LOW, Cockpit.THROTTLE_HIGH, Holo.INK, 7)
	draw_line(Cockpit.THROTTLE_LOW, lever, Holo.ORANGE, 3)
	Pixel.plate(self, Rect2(lever - Vector2(17, 9), Vector2(34, 17)), Color("#2b3346"), Color("#8fa6c8"), Holo.INK)
	draw_rect(Rect2(lever - Vector2(11, 3).floor(), Vector2(22, 5)), Holo.ORANGE)

	var readout := Cockpit.THROTTLE_READOUT
	draw_rect(readout, Holo.GLASS)
	Pixel.text(self, readout.position + Vector2(4, 6), "THR", 1, Holo.ORANGE)
	for k in 10:
		var lit := flight.throttle > (k + 0.5) / 10.0
		draw_rect(Rect2(readout.position + Vector2(26 + k * 6, 4), Vector2(5, 11)), Holo.GREEN if lit else Color(Holo.GREEN, 0.15))
	# In cruise, the mark to hold coming in.
	if cruise.cruising():
		var mark := readout.position + Vector2(25 + Cruise.SWEET * 60.0, 1)
		draw_rect(Rect2(mark, Vector2(2, 15)), Holo.ORANGE)


## The same in a faction's own cockpit. Its lights come on up to the handle.
func _draw_dressed() -> void:
	var own := Cockpit.layout
	if own.has("TRACK"):
		draw_line(Cockpit.THROTTLE_LOW, _lever_at(), Holo.ORANGE, own.TRACK)
	if own.has("NOTCHES"):
		var steps: Array = own.NOTCHES
		var wide: Vector2 = own.NOTCH[0]
		for i in steps.size():
			if flight.throttle > 0.01 and flight.throttle > float(i) / (steps.size() - 1) - 0.01:
				for spot: Vector2 in steps[i]:
					draw_rect(Rect2((spot - wide / 2.0).round(), wide), own.NOTCH[1])
	draw_handle(self)
	if own.has("PLATE"):
		Pixel.centred(self, own.PLATE + Vector2(0, 1), Screens.hull_name, 1, Color("#ffe296"))
		Pixel.centred(self, own.PLATE, Screens.hull_name, 1, Color("#462208"))

	var bar := Cockpit.THROTTLE_READOUT
	var y := bar.position.y + floorf((bar.size.y - 7.0) / 2.0)
	var value := str(roundi(flight.throttle * 100.0))
	Pixel.text(self, Vector2(bar.position.x + 3, y), "THR", 1, Holo.LIGHT)
	Pixel.text(self, Vector2(bar.end.x - 3 - Pixel.width(value, 1), y), value, 1, Holo.CREAM)
	var from := bar.position.x + 24
	var dots := own.has("DOTS")
	var step := 7.0 if dots else 5.0
	var count := floori((bar.end.x - 23 - from) / step)
	for k in count:
		var at := Vector2(from + k * step, y)
		var lit := flight.throttle > (k + 0.5) / count
		if dots:
			var colour := Holo.LIGHT if lit else Holo.GLASS.lerp(Holo.LIGHT, 0.28)
			draw_rect(Rect2(at + Vector2(0, 2), Vector2(5, 3)), colour)
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(3, 5)), colour)
			if lit:
				draw_rect(Rect2(at + Vector2(1, 2), Vector2(1, 1)), Holo.CREAM)
		else:
			draw_rect(Rect2(at + Vector2(0, -1), Vector2(4, 9)), Holo.ORANGE if lit else Holo.GLASS.lerp(Holo.ORANGE, 0.22))
	# In cruise, the mark to hold coming in.
	if cruise.cruising():
		draw_rect(Rect2(roundf(from + Cruise.SWEET * count * step) - 1, y - 2, 2, 11), Holo.CREAM)


func _draw_buttons() -> void:
	var drift := Color("#ff8a28") if Cockpit.dressed else Holo.ORANGE
	if flight.drifting:
		draw_colored_polygon(PackedVector2Array(Cockpit.DRIFT_CAP), Color(1, 1, 1, 0.45))
	if drift_locked and Cockpit.dressed:
		Pixel.centred(self, Cockpit.DRIFT_AT - Vector2(0, 5), "DRIFT", 1, drift.darkened(0.8))
		Pixel.centred(self, Cockpit.DRIFT_AT + Vector2(0, 5), "LOCKED", 1, drift.darkened(0.8))
	else:
		_cap_label(Cockpit.DRIFT_AT, "DRIFT", 2, drift)
		if drift_locked:
			Pixel.centred(self, Vector2(301, 764), "LOCKED", 1, Holo.LIGHT)
	if armed:
		draw_colored_polygon(PackedVector2Array(Cockpit.ARM_CAP), Color(1, 1, 1, 0.25))
		_cap_label(Cockpit.ARM_AT, "DISARM", 1, Holo.RED)
		_round_button(Cockpit.FIRE_AT, Cockpit.FIRE_RADIUS, "FIRE", firing)
		_round_button(Cockpit.MISSILE_AT, Cockpit.MISSILE_RADIUS, "MSL", missile_held)
		Pixel.centred(self, Cockpit.MISSILE_AT + Vector2(0, 11), str(combat.ammo), 1, Holo.CREAM)
		# Gun charge, as a ring round the fire button.
		draw_arc(Cockpit.FIRE_AT, Cockpit.FIRE_RADIUS + 6, -PI / 2.0, -PI / 2.0 + TAU * combat.energy / 100.0,
			40, Holo.CYAN, 3)
	else:
		_cap_label(Cockpit.ARM_AT, "ARM", 2, Holo.RED)
	if mine_shown() and space.mining.can_cut():
		var hot: bool = space.mining.overheated
		_round_button(Cockpit.FIRE_AT, Cockpit.FIRE_RADIUS, "HOT" if hot else "LASER", lasing and not hot)
		# Heat, as a ring round the button.
		draw_arc(Cockpit.FIRE_AT, Cockpit.FIRE_RADIUS + 6, -PI / 2.0, -PI / 2.0 + TAU * space.mining.heat,
			40, _heat_colour(), 3)


func _draw_hud() -> void:
	if not active:
		# The station is flying, or the ship is parked.
		if docking.phase != Docking.Phase.PARKED:
			var landing := "LANDING AT %s" % Economy.PORT_NAMES[docking.port] if StarSystem.outpost(docking.port) else "LANDING ON PAD %02d" % (docking.pad + 1)
			var doing := "LIFTING OFF" if docking.phase == Docking.Phase.LIFTING else landing
			_say(Vector2(180, word_row() + 110), doing, 1, Holo.CREAM)
		return
	if jumping > 0.0:
		_say(Vector2(180, word_row() + 110), combat.message, 1, Holo.CREAM)
		return
	_draw_cruise()
	if not combat.fighting() and (not cruise.active() or jump_shown()):
		if jump_ly > 0.0 and course_text != "":
			_say(Vector2(180, word_row() + 174), course_text, 1, Holo.CYAN)
		if economy.wild or jump_ly > 0.0:
			draw_rect(Rect2(144, word_row() + 179, 72, 13), Color(Holo.INK, 0.75))
			_say(Vector2(180, word_row() + 186), "FUEL %d/%d" % [floori(fuel), roundi(Economy.TANK)], 1, Holo.ORANGE)
	if jump_shown():
		if charging > 0.0:
			# Under the cruise lines, when the drive is running.
			var low := 22.0 if cruise.active() else 0.0
			_say(Vector2(180, word_row() + 132 + low), "JUMP DRIVE CHARGING %d" % ceili(charging), 1, Holo.GREEN)
			draw_rect(Rect2(120, word_row() + 139 + low, 120, 5), Color(Holo.GREEN, 0.18))
			draw_rect(Rect2(120, word_row() + 139 + low, roundf(120.0 * (1.0 - charging / Main.CHARGE_TIME)), 5), Holo.GREEN)
			_button(jump_hit(), "STOP DRIVE", Holo.ORANGE)
		else:
			if jump_blocked() == "LINE UP WITH THE STAR":
				_say(Vector2(180, word_row() + 162), "LINE UP WITH THE STAR", 1, Holo.CYAN)
			var text := "SLING %d LY" % ceili(sling_ly) if slinging() else "JUMP %d LY" % ceili(jump_ly)
			_button(jump_hit(), text, Holo.DIM if jump_blocked() != "" else Holo.ORANGE if slinging() else Holo.CYAN)
	var h := economy.trade.mayday()
	if h != null and docking.system.marked and combat.convoy == null:
		_say(Vector2(180, word_row() + 158), "MAYDAY: %s  %dS" % [h.name, ceili(h.wait)], 1, Holo.RED)
	if combat.message != "":
		_say(Vector2(180, word_row() + 110), combat.message, 2 if combat.message.length() < 18 else 1, Holo.CREAM)
	if armed or combat.fighting() or combat.shield < 100.0 or combat.hull < 100.0:
		_bar(Vector2(96, 470), "SHD", combat.shield / 100.0, Holo.CYAN)
		_bar(Vector2(188, 470), "HUL", combat.hull / 100.0, Holo.GREEN if combat.hull > 35.0 else Holo.RED)
	if cruise.active():
		pass
	elif docking.can_hail(flight) and not tuning_open:
		_button(Cockpit.DOCK_HIT, "REQUEST DOCK", Holo.CYAN)
	elif docking.cleared and not docking.inside:
		var slow := flight.velocity.length() <= Docking.DOCK_SPEED
		if not slow:
			Pixel.centred(self, Vector2(180, 390), "SLOW TO %d" % roundi(Docking.DOCK_SPEED), 1, Holo.ORANGE)
	if system_scan_shown() and not tuning_open:
		_button(Cockpit.SYSTEM_SCAN_HIT, "SCAN SYSTEM", Holo.GREEN)
	if mine_shown():
		var m := space.mining
		# One SCAN at a time: the system's comes first.
		if m.can_scan() and not tuning_open and not system_scan_shown():
			_button(Cockpit.SCAN_HIT, "SCAN", Holo.GREEN)
		if m.can_cut() and (m.cutting or m.heat > 0.0):
			_bar(Vector2(144, 470), "HEAT", m.heat, _heat_colour())
			# Past the line it cuts faster.
			draw_rect(Rect2(144 + 18 + roundf(60.0 * Mining.HOT), 469, 1, 8), Holo.CREAM)
	var set_to := speed_text(flight.throttle * flight.top_speed)
	if cruise.cruising():
		set_to = "HOLD"
		if flight.throttle > Cruise.HOLD_HIGH:
			set_to = "ACC"
		elif flight.throttle < Cruise.HOLD_LOW:
			set_to = "BRK"
	var least := 42.0 if Cockpit.dressed else 50.0
	var readouts := [[88.0, "M/S", speed_text(flight.velocity.length())]]
	if cruise.cruising():
		readouts.append([222.0, "SET", set_to])
	elif space.landfall.active():
		readouts.append([222.0, "ALT", far(maxf(space.landfall.above_ground(), 0.0))])
	for r in readouts:
		var box := Rect2(r[0], Cockpit.AIM.y - 7, maxf(least, Pixel.width(r[1], 1) + Pixel.width(r[2], 1) + 10.0), 13)
		if Cockpit.dressed:
			# Close by the crosshair, which leaves room for the arrows at the edge of a narrow window.
			box.position.x = 224.0 if box.position.x > 180.0 else 136.0 - box.size.x
		Pixel.plate(self, box, Color(Holo.GLASS, 0.85), Holo.BLUE, Holo.DIM)
		Pixel.text(self, box.position + Vector2(3, 3), r[1], 1, Holo.BLUE)
		var value: String = r[2]
		Pixel.text(self, Vector2(box.end.x - 3 - Pixel.width(value, 1), box.position.y + 3), value, 1, Holo.LIGHT)
	if _stick_finger >= 0:
		var reach: float = tuning.values["thumb_range"] / art_scale()
		var origin := to_art(_stick_origin) - sway.offset
		draw_arc(origin, reach, 0, TAU, 48, Color(Holo.BLUE, 0.7), 1)
		Pixel.disc(self, origin + (to_art(_stick_at) - sway.offset - origin).limit_length(reach), 18, Color(Holo.CYAN, 0.55))


func _draw_cruise() -> void:
	if tuning_open or not cruise_shown():
		return
	if hopping.is_valid() and hopping.call():
		_button(Cockpit.CRUISE_HIT, "CANCEL", Holo.ORANGE)
		return
	if hop_open():
		_button(Cockpit.CRUISE_HIT, "HOP", Holo.GREEN)
		_say(Vector2(180, word_row() + 128), "HOP TO %s" % StarSystem.NAMES[hop_to.call()], 1, Holo.GREEN)
		return
	if cruise.active():
		_button(Cockpit.CRUISE_HIT, "DROP OUT" if cruise.cruising() else "CANCEL", Holo.ORANGE)
		_button(Cockpit.DOCK_HIT, "AUTOPILOT ON" if cruise.autopilot else "AUTOPILOT", Holo.GREEN if cruise.autopilot else Holo.CYAN)
		var title := "CRUISE TO %s" % StarSystem.NAMES[cruise.target] if cruise.cruising() else "CRUISE IN %d" % ceili(cruise.charge)
		_say(Vector2(180, word_row() + 128), title, 1, Holo.CYAN)
		if cruise.cruising():
			var doing := "SLOWING FOR WHAT'S AHEAD" if cruise.doing == "SLOWING" else cruise.doing
			if cruise.threading:
				doing = "AUTOPILOT THROUGH THE GATE"
			var colour := Holo.LIGHT
			# The seven second marker: where to be, and when you are coming in too hot.
			if cruise.overshoots(cruise.target) and cruise.passing == "" and not cruise.autopilot:
				var seconds := cruise.seconds_to_go(flight.position)
				var nose := flight.forward().angle_to(cruise.centre(cruise.target) - flight.position)
				if nose < 0.2 and seconds < 9.0 and cruise.speed > Cruise.DROP_MAX:
					if seconds < 5.5:
						doing = "TOO FAST: %dS" % ceili(seconds)
						colour = Holo.RED
					elif flight.throttle > Cruise.SWEET + 0.05:
						doing = "%dS: THROTTLE TO THE MARK" % roundi(seconds)
						colour = Holo.ORANGE
					else:
						doing = "%dS: ON THE MARK" % roundi(seconds)
						colour = Holo.GREEN
			_say(Vector2(180, word_row() + 140), doing, 1, colour)
	else:
		var free := cruise_blocked() == ""
		_button(Cockpit.CRUISE_HIT, "CRUISE", Holo.CYAN if free else Holo.DIM)


static func far(distance: float) -> String:
	if distance < 1000.0:
		return "%dM" % roundi(distance)
	if distance < 100000.0:
		return "%.1fKM" % (distance / 1000.0)
	if distance < 0.1 * StarSystem.LS:
		return "%dKM" % roundi(distance / 1000.0)
	if distance < 10.0 * StarSystem.LS:
		return "%.1fLS" % (distance / StarSystem.LS)
	return "%dLS" % roundi(distance / StarSystem.LS)


## Metres a second, shortened once the number gets long.
static func speed_text(speed: float) -> String:
	if speed < 10000.0:
		return "%d" % roundi(speed)
	if speed < 1.0e6:
		return "%dK" % roundi(speed / 1000.0)
	# Past this it is easier read against the speed of light.
	if speed < 0.1 * StarSystem.LS:
		return "%dMM" % roundi(speed / 1.0e6)
	return ("%.1fC" if speed < 10.0 * StarSystem.LS else "%.0fC") % (speed / StarSystem.LS)


func _place_at(place: String) -> Vector3:
	return docking.system.local(place) + Docking.MOUTH_AT if StarSystem.hangar(place) else docking.system.local(place)


## How close you get before the mark steps aside. A pod is small: keep it marked.
func _mark_range(place: String) -> float:
	if WarZone.war_site(place):
		return 1500.0
	return 40.0 if docking.system.sites.has(place) else Docking.HAIL_RANGE


## The star the drive is to jump to: a point of light in brackets, or an arrow to it.
func _draw_star_mark() -> void:
	var color := Holo.GREEN if off_star() <= (HOLD if charging > 0.0 else LINE_UP) else Holo.CYAN
	var far := flight.position + jump_aim * 10000.0
	var seen: Variant = _project(far)
	if seen == null or not in_sight(seen):
		_pointer(far, color)
		return
	_art_space()
	var p := (to_art(seen) - sway.offset).round()
	# The star itself brightens as the drive winds up.
	var glow := 0.0 if charging <= 0.0 else 1.0 - charging / Main.CHARGE_TIME
	draw_circle(p, 2.5 + glow * 5.0, Color(1.0, 0.97, 0.88, 0.35))
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(1.0, 0.98, 0.92))
	for ray in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(p + ray * 2, p + ray * (6.0 + glow * 14.0), Color(1.0, 0.95, 0.85, 0.7), 1)
	var out := 13.0 - glow * 4.0
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		draw_line(p + corner * out, p + corner * out - Vector2(corner.x * 5, 0), color, 1)
		draw_line(p + corner * out, p + corner * out - Vector2(0, corner.y * 5), color, 1)
	Pixel.centred(self, p + Vector2(0, out + 8), jump_name, 1, color)


func _heat_colour() -> Color:
	var m := space.mining
	return Holo.RED if m.overheated or m.heat > 0.85 else Holo.ORANGE if m.heat > Mining.HOT else Holo.GREEN


## Brackets round the worlds still to be scanned up close.
func _draw_study() -> void:
	if not to_study.is_valid() or cruise.cruising():
		return
	var s := art_scale()
	for name: String in to_study.call():
		var seen: Variant = _project(cruise.centre(name))
		if seen == null or not in_sight(seen):
			continue
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				var corner: Vector2 = seen + Vector2(x, y) * 22 * s
				draw_line(corner, corner - Vector2(x * 9 * s, 0), Holo.CYAN, 2 * s)
				draw_line(corner, corner - Vector2(0, y * 9 * s), Holo.CYAN, 2 * s)


## Rich rocks, the spot on the near ones to hold the laser on, and loose pieces.
func _draw_mining() -> void:
	if not mine_shown():
		return
	var m := space.mining
	var s := art_scale()
	var shown := false
	var nearest: Mining.Rock
	for rock in m.rich():
		if nearest == null or rock.at.distance_squared_to(flight.position) < nearest.at.distance_squared_to(flight.position):
			nearest = rock
		var gap := flight.position.distance_to(rock.at)
		var colour := Mining.colour(rock.good)
		var spot := m.vein_at(rock)
		var seen: Variant = _project(spot if gap < m.reach else rock.at)
		if seen == null or not in_sight(seen):
			continue
		shown = true
		if gap < m.reach and rock.vein.dot((flight.position - spot).normalized()) > 0.15:
			# In reach: the ring to keep the crosshair in.
			draw_arc(seen, 16 * s, 0, TAU, 24, colour, 2 * s)
		else:
			for x in [-1.0, 1.0]:
				var tip: Vector2 = seen + Vector2(x * 14 * s, 0)
				draw_polyline(PackedVector2Array([tip + Vector2(-x * 5 * s, -9 * s), tip, tip + Vector2(-x * 5 * s, 9 * s)]), colour, 2 * s)
		# Only the rock the nose is on says what it holds.
		if flight.forward().angle_to(rock.at - flight.position) < 0.22:
			Pixel.centred(self, seen + Vector2(0, 32 * s), "%s %s" % [Economy.GOODS[rock.good][0], far(gap)], int(maxf(s, 1.0)), colour)
	for piece in m.pieces:
		var seen: Variant = _project(piece.at)
		if seen != null:
			draw_rect(Rect2(seen - Vector2(5, 5) * s, Vector2(10, 10) * s), Mining.colour(piece.good), false, 2 * s)
	# A way to the nearest, when none is on the glass: loose pieces first.
	if not m.pieces.is_empty():
		_pointer(m.pieces[0].at, Mining.colour(m.pieces[0].good))
	elif not shown and nearest != null:
		_pointer(nearest.at, Mining.colour(nearest.good))


## A diamond on the place you are heading for, since it is too far to see.
func _draw_course_mark(place: String, color := Holo.ORANGE) -> void:
	var at := _place_at(place)
	# A site on the ground round the curve of a world is not in sight.
	if docking.system.sites.get(place, {}).has("ground") and _hidden(at - space.eye, space.eye):
		var over: Vector3 = (at - docking.system.local(docking.system.sites[place].by)).normalized()
		if (space.eye - at).normalized().dot(over) < -0.02:
			_pointer(at, color)
			return
	var distance := flight.position.distance_to(at)
	distance -= docking.system.radius(place)
	var seen: Variant = _project(at)
	if distance < _mark_range(place) or seen == null or not in_sight(seen):
		return
	_art_space()
	var p := (to_art(seen) - sway.offset).round()
	draw_polyline(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7),
		p + Vector2(-7, 0), p + Vector2(0, -7)]), color, 1)
	# The cry for help often lies on the way to a station, so its name goes underneath.
	var cry := place == "distress"
	Pixel.centred(self, p + Vector2(0, 16 if cry else -24), "%s %s" % [StarSystem.NAMES[place], far(distance)], 1, Holo.RED if cry else Holo.CREAM)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Rings rushing out of the middle while the gate carries you.
func _draw_tunnel(c: Vector2) -> void:
	var s := art_scale()
	var clock := Time.get_ticks_msec() / 1000.0
	draw_rect(Rect2(Vector2.ZERO, size), Color("#050a1e"))
	for i in 14:
		var run := fposmod(clock * 0.9 + i / 14.0, 1.0)
		draw_arc(c, (12.0 + run * run * 420.0) * s, 0, TAU, 40, Color(Holo.CYAN if i % 3 else Holo.BLUE, 0.15 + 0.7 * run), (1.0 + 7.0 * run) * s)
	for i in 36:
		var dir := Vector2.from_angle(i * 2.39996 + clock * 0.4)
		var run := fposmod(clock * (0.8 + 0.06 * (i % 5)) + i * 0.137, 1.0)
		var from := (20.0 + run * run * 340.0) * s
		draw_line(c + dir * from, c + dir * (from + 70.0 * run * s), Color(0.9, 0.95, 1.0, run), s * 2.0)


## Light streaming past the glass while the drive is running.
func _draw_streaks(c: Vector2) -> void:
	var s := art_scale()
	var strength := clampf(cruise.speed / 6000.0, 0.0, 1.0)
	var clock := Time.get_ticks_msec() / 1000.0
	for i in 28:
		var dir := Vector2.from_angle(i * 2.39996)
		var run := fposmod(clock * (0.6 + 0.05 * (i % 7)) + i * 0.137, 1.0)
		var from := (50.0 + run * run * 260.0) * s
		draw_line(c + dir * from, c + dir * (from + (10.0 + 60.0 * run) * strength * s),
			Color(Holo.CYAN, 0.5 * strength * run), s)


func _bar(at: Vector2, text: String, amount: float, color: Color) -> void:
	Pixel.plate(self, Rect2(at, Vector2(76, 13)), Color(Holo.GLASS, 0.85), color, Holo.DIM)
	Pixel.text(self, at + Vector2(3, 3), text, 1, color)
	draw_rect(Rect2(at + Vector2(25, 4), Vector2(48, 5)), Color(color, 0.18))
	draw_rect(Rect2(at + Vector2(25, 4), Vector2(roundf(48.0 * amount), 5)), color)


## Boxes round the pirates, and a diamond where to shoot the chosen one.
func _draw_pirates() -> void:
	var s := art_scale()
	var marked: Array[Combat.Pirate] = combat.pirates.duplicate()
	if combat.target != null and combat.target.civil != null:
		marked.append(combat.target)
	# The other fighters round a war fleet get a small mark: green for your own.
	for p: Combat.Pirate in combat.allies + combat.neutrals:
		var seen: Variant = _project(p.position)
		if seen != null:
			var tint := Holo.GREEN if combat.joined != 0 else (Holo.ORANGE if p.side == 1 else Holo.CYAN)
			var dot: float = 2.0 + 2.0 * p.size + (1.0 if p.gunship else 0.0)
			draw_rect(Rect2(seen - Vector2(dot, dot) * s, Vector2(dot, dot) * 2.0 * s), Color(tint, 0.8), p.size == 0)
	# Wrecks with something left to strip.
	for w: Dictionary in combat.wrecks:
		var seen: Variant = _project(w.position)
		if w.loads > 0 and seen != null and flight.position.distance_to(w.position) < 2000.0:
			var d := 5.0 * s
			draw_polyline(PackedVector2Array([seen + Vector2(0, -d), seen + Vector2(d, 0), seen + Vector2(0, d),
				seen + Vector2(-d, 0), seen + Vector2(0, -d)]), Color("#b8bccb"), s)
	for p in marked:
		var at: Variant = _project(p.position)
		if at == null:
			continue
		var chosen := p == combat.target
		# Unchosen ships past gun range only get a dot, or a big battle fills the glass.
		if not chosen and p.side != 0 and p.size == 0 and flight.position.distance_to(p.position) > 500.0:
			draw_rect(Rect2(at - Vector2(2, 2) * s, Vector2(4, 4) * s), Color(Holo.RED, 0.8))
			continue
		var distance := flight.position.distance_to(p.position)
		var half := clampf(2600.0 / distance, 9.0, 40.0) * s
		var color := Holo.RED if chosen else Color(Holo.RED, 0.55)
		if p.civil != null:
			color = Holo.CYAN
		elif p.patrol and combat.hold_fire:
			color = Holo.ORANGE
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				var corner: Vector2 = at + Vector2(x, y) * half
				draw_line(corner, corner - Vector2(x * half * 0.45, 0), color, s * (2.0 if chosen else 1.0))
				draw_line(corner, corner - Vector2(0, y * half * 0.45), color, s * (2.0 if chosen else 1.0))
		if chosen and (p.patrol or p.civil != null or p.band >= 0):
			var who := p.name if p.civil == null else "%s %s" % [Law.SHORT[p.faction], p.name]
			Pixel.centred(self, at + Vector2(0, -half - 7 * s), who, int(maxf(s, 1.0)), color)
		if chosen:
			var width := half * 2.0
			draw_rect(Rect2(at + Vector2(-half, half + 3 * s), Vector2(width * p.health("HULL"), 3 * s)), Holo.GREEN)
			draw_rect(Rect2(at + Vector2(-half, half + 7 * s), Vector2(width * p.shield / p.full_shield, 2 * s)), Holo.CYAN)
			var spot := combat.aim_point(p, flight.position)
			# Every turret, engine or hangar of the kind aimed for.
			var kind := Combat.BIG_PARTS.find(combat.part_name()) - 1
			for m: Battle.Mount in p.mounts:
				var seen: Variant = _project(Battle.mount_at(p, m))
				if m.kind == kind and m.hp > 0.0 and seen != null:
					draw_rect(Rect2(seen - Vector2(3, 3) * s, Vector2(6, 6) * s), Holo.ORANGE, false, s)
			if armed and spot.distance_to(flight.position) < 450.0:
				var lead: Variant = _project(Combat.lead(flight.position, spot, p.velocity, Combat.SHOT_SPEED))
				if lead != null:
					var d := 6.0 * s
					draw_polyline(PackedVector2Array([lead + Vector2(0, -d), lead + Vector2(d, 0), lead + Vector2(0, d),
						lead + Vector2(-d, 0), lead + Vector2(0, -d)]), Holo.ORANGE, 2 * s)
	if combat.target != null and combat.target.civil == null:
		_pointer(combat.target.position, Holo.RED)


func _project(at: Vector3) -> Variant:
	var world := space.to_scene(at)
	if space.camera.is_position_behind(world):
		return null
	var vp := space.camera.get_viewport().get_visible_rect().size
	var view := view_rect()
	return view.position + space.camera.unproject_position(world) / vp * view.size


## The part of the screen that looks out through the front window.
func sight_rect() -> Rect2:
	var top := to_canvas(Vector2(80, maxf(top_row() + 110, 110)))
	return Rect2(top, to_canvas(Vector2(280, 470)) - top)


## Whether a point of the screen is in the front window. A faction's own has its own shape.
func in_sight(at: Vector2) -> bool:
	if not Cockpit.dressed:
		return sight_rect().has_point(at)
	var off := to_art(at) - Cockpit.AIM
	return off.length() < _sight(off)


## How far a faction's own window goes that way, as far as it is on the screen.
func _sight(way: Vector2) -> float:
	var up := -way.normalized().y
	return minf(Cockpit.sight(way), (Cockpit.AIM.y - top_row()) / up) if up > 0.01 else Cockpit.sight(way)


## Arrow at the edge of the window pointing to something that is out of view.
func _pointer(world: Vector3, color: Color) -> void:
	var w := sight_rect()
	var at: Variant = _project(world)
	if at != null and in_sight(at):
		return
	var local := space.camera.global_transform.affine_inverse() * space.to_scene(world)
	var dir := Vector2(local.x, -local.y).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var from := to_canvas(Cockpit.AIM)
	var reach := INF
	for axis in 2:
		if absf(dir[axis]) > 0.001:
			var edge: float = w.end[axis] if dir[axis] > 0 else w.position[axis]
			reach = minf(reach, (edge - from[axis]) / dir[axis])
	if Cockpit.dressed:
		reach = (_sight(dir) - 12.0) * art_scale()
	var tip := from + dir * reach
	var side := dir.orthogonal() * 26
	draw_colored_polygon(PackedVector2Array([tip + dir * 30, tip - dir * 20 + side, tip - dir * 20 - side]), color)


## The gate when the course goes through it, else the usual place.
func _usual_course() -> String:
	return economy.usual_course()


## Where you are headed: the drive's target, or the place you did not last leave.
func course_point() -> Vector3:
	return _place_at(cruise.target if cruise.active() else _usual_course())


## Marks on the glass, drawn under the cockpit picture so its frame covers them.
func _draw_window_marks() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if not active:
		_art_space()
		return
	var c := to_canvas(Cockpit.AIM)
	# Where the nose points: a crosshair, or a gunsight once the weapons are armed.
	var mark := Holo.LIGHT
	var ring := Color(Holo.BLUE, 0.6)
	if Cockpit.dressed:
		mark = Color(Holo.TINTS[hull_faction][1])
		ring = Color(Color(Holo.TINTS[hull_faction][0]), 0.75)
	if armed:
		mark = Holo.RED
		ring = Color(Holo.RED, 0.85)
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + dir * 18, c + dir * 46, mark, 6)
	for quarter in 4:
		draw_arc(c, 110, PI / 2.0 * quarter + 0.35, PI / 2.0 * quarter + 1.2, 10, ring, 6)
	# Where the ship is really going. It separates from the crosshair when drifting.
	if flight.velocity.length() > 2.0:
		var ahead := flight.position + flight.velocity.normalized() * 100.0
		var going: Variant = _project(ahead)
		if going != null and in_sight(going):
			draw_arc(going, 24, 0, TAU, 20, Holo.GREEN, 6)
		else:
			_pointer(ahead, Color(Holo.GREEN, 0.7))
	# Cleared to dock, the arrow leads to the front of the entrance, then into it.
	# Leaving, it leads back out. The course to the other place steps aside for both, and for a fight.
	var off := flight.position - docking.mouth()
	if jumping > 0.0:
		_draw_tunnel(c)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		_art_space()
		return
	if cruise.cruising():
		_draw_streaks(c)
	if docking.leaving:
		_pointer(docking.mouth() + Vector3(0, 0, 60 if off.z > 100.0 else -200), Holo.GREEN)
	elif docking.cleared and StarSystem.outpost(docking.cleared_for):
		_pointer(docking.picket(), Holo.GREEN)
	elif docking.cleared:
		var straight := off.z > -10.0 or (off.z < 0.0 and Vector2(off.x, off.y).length() < maxf(40.0, -off.z * 0.3))
		var goal := Vector3(0, 0, Docking.TAKEOVER + 40.0) if straight else Vector3(0, 0, -180)
		_pointer(docking.mouth() + goal, Holo.GREEN)
	elif not combat.fighting():
		# The course to the other place.
		var course := course_point()
		if flight.position.distance_to(course) > _mark_range(cruise.target if cruise.active() else _usual_course()):
			_pointer(course, Holo.ORANGE)
		if docking.system.marked and not cruise.active():
			var cry := docking.system.local("distress")
			if flight.position.distance_to(cry) > Docking.HAIL_RANGE:
				_pointer(cry, Holo.RED)
	if not docking.leaving and not docking.cleared:
		var heading: String = cruise.target if cruise.active() else _usual_course()
		if combat.convoy == null:
			_draw_course_mark(heading)
		# The other sites you know of on the world below, to tap at.
		var land := docking.land
		if land != null and land.active():
			for name: String in docking.system.sites:
				if name != heading and docking.system.sites[name].has("ground") and docking.system.sites[name].by == land.body:
					_draw_course_mark(name, Holo.CYAN)
		if docking.system.marked and heading != "distress":
			_draw_course_mark("distress", Holo.RED)
	if jump_shown() and not docking.leaving and not docking.cleared and not combat.fighting():
		_draw_star_mark()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_art_space()
	damage.draw_glass(self, combat, firing)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_mining()
	_draw_study()
	_draw_pirates()
	damage.draw_hits(self, c, space.camera, art_scale())
	# A pulsar's beam sweeping over floods the cockpit with its light.
	if space.pulse > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.8, 1.0, space.pulse * 0.28))
	if damage.blackout > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.95, 0.9, minf(damage.blackout, 1.0)))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.2, 0.15, flash * 0.5))


func _draw_tuning() -> void:
	draw_rect(Rect2(10, 432, 340, 320), Color(Holo.GLASS, 0.96))
	Pixel.text(self, Vector2(22, 440), "TUNING (STILL FLYING)", 1, Holo.ORANGE)
	for i in Tuning.ITEMS.size():
		var item: Array = Tuning.ITEMS[i]
		var r := row_rect(i)
		Pixel.text(self, Vector2(r.position.x + 2, r.get_center().y - 4), item[1], 1, Holo.CREAM)
		_button(minus_rect(i), "-", Holo.BLUE)
		_button(plus_rect(i), "+", Holo.BLUE)
		Pixel.centred(self, Vector2(266, r.get_center().y), tuning.text(item[0]), 1, Holo.ORANGE)
	_button(reset_rect(), "RESET", Holo.BLUE)
