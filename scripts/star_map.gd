## The whole galaxy as a tilted hologram over the cockpit. Drag to turn it, pinch to
## come closer, tap a star and set a course for it. The ship flies on meanwhile.
class_name StarMap
extends Control

signal opened
signal closed
signal course_set(system: int)   ## -1 clears it
signal rescue_called
signal teleport_asked(system: int)   ## debug menu
signal system_asked(system: int)   ## show what is in it
signal star_picked(system: int)    ## while picking a star for somebody

const COLOURS := [Color("#ffb340"), Color("#58b8ff"), Color("#6eeb5a"), Color("#ff5a5c"), Color("#b58aff")]
const DARK := Color("#6a7296")
const ZOOM_MIN := 1.4
const ZOOM_MAX := 16.0
const TAP_SLOP := 8.0
const WILD_REACH := 20.0     ## light years round the middle that unnamed stars are shown
const WILD_MOST := 250       ## and no more of them than this

var atlas: Atlas
var history: History
var here := 0
var pick_anywhere := false       ## the star being chosen need not be settled
var picking := ""          ## the words on the button while a star is being chosen
var course := -1
var fuel := 0.0
var stranded := false           ## no fuel to be had here: a tug can be called
var shown := false              ## the map is open
var teleporting := false        ## opened from the debug menu
var selected := -1
var yaw := 0.3
var pitch := 0.85               ## 0 is edge on, a right angle is straight down
var zoom := 3.2                 ## art pixels per light year
var focus := Vector3.ZERO
var top_row: Callable           ## highest art row clear of the notch
var gps: Callable               ## the system the GPS leads to, or -1

var _fingers := {}              ## index -> where it is, in art pixels
var _start := Vector2.ZERO
var _moved := 0.0
var _wild: Array = []          ## the Milky Way's stars round the middle of the view
var _wild_at := Vector3.INF
var _wild_of: Atlas


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func to_canvas(art: Vector2) -> Vector2:
	return art_origin() + art * art_scale()


func _top() -> float:
	return top_row.call() if top_row.is_valid() else 0.0


func button_rect() -> Rect2:
	return Rect2(316, _top() + 44, 40, 17)


func view_rect() -> Rect2:
	return Rect2(6, _top() + 40, 348, 590 - _top() - 40)


func info_rect() -> Rect2:
	return Rect2(14, 598, 332, 108)


func course_rect() -> Rect2:
	return Rect2(22, 668, 156, 32)


func close_rect() -> Rect2:
	return Rect2(110, 722, 140, 36)


func rescue_rect() -> Rect2:
	return Rect2(182, 668, 156, 32)


func system_rect() -> Rect2:
	return Rect2(234, 603, 106, 24)


func zoom_in_rect() -> Rect2:
	return Rect2(316, 556, 30, 30)


func zoom_out_rect() -> Rect2:
	return Rect2(14, 556, 30, 30)


func open(at: int, set_to: int) -> void:
	here = at
	course = set_to
	selected = set_to if set_to >= 0 else at
	focus = atlas.at(selected)
	shown = true
	teleporting = false
	_fingers.clear()
	opened.emit()
	queue_redraw()


## Opens the map to have a system chosen for `what`.
func choose(at: int, what: String, anywhere := false) -> void:
	open(at, -1)
	picking = what
	pick_anywhere = anywhere


func close() -> void:
	picking = ""
	shown = false
	_fingers.clear()
	closed.emit()
	queue_redraw()


## Turns the map to a system and picks it.
func show_star(id: int) -> void:
	selected = id
	focus = atlas.at(id)
	queue_redraw()


## Who you believe holds a star: what you have heard, not what is so.
func holder(id: int) -> int:
	return history.known[id] if id < history.known.size() else -1


## The stars near the middle of the view that the simulation does not know.
func wild() -> Array:
	if atlas != _wild_of or focus.distance_to(_wild_at) > 2.0:
		_wild_of = atlas
		_wild_at = focus
		_wild = atlas.galaxy.near(focus, WILD_REACH)
		if _wild.size() > WILD_MOST:
			_wild.sort_custom(func(a: int, b: int) -> bool:
				return atlas.at(a).distance_squared_to(focus) < atlas.at(b).distance_squared_to(focus))
			_wild.resize(WILD_MOST)
	return _wild


## Every star the map is showing, wherever on the glass it falls.
func _listed() -> Array:
	var out: Array = range(atlas.stars.size())
	out.append_array(wild())
	for id: int in [selected, here, course, target()]:
		if id >= atlas.stars.size() and not out.has(id):
			out.append(id)
	return out


## Where a place in space lands on the glass.
func project(at: Vector3) -> Vector2:
	var p := at - focus
	var x := p.x * cos(yaw) - p.z * sin(yaw)
	var z := p.x * sin(yaw) + p.z * cos(yaw)
	return view_rect().get_center() + Vector2(x, z * sin(pitch) - p.y * cos(pitch)) * zoom


func pick(art: Vector2) -> int:
	var best := -1
	var near := 16.0
	for id: int in _listed():
		var d := project(atlas.at(id)).distance_to(art)
		# A settled system wins over a dim one beside it.
		if not atlas.settled(id):
			d += 3.0
		if d < near:
			near = d
			best = id
	return best


func _input(event: InputEvent) -> void:
	if atlas == null:
		return
	if event is InputEventScreenTouch:
		var art: Vector2 = (make_input_local(event).position - art_origin()) / art_scale()
		if event.pressed:
			touch(event.index, art)
		else:
			lift(event.index)
		if shown:
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and shown:
		slide(event.index, (make_input_local(event).position - art_origin()) / art_scale())
		get_viewport().set_input_as_handled()


func touch(finger: int, art: Vector2) -> void:
	if not shown:
		if button_rect().grow(5).has_point(art):
			open(here, course)
			get_viewport().set_input_as_handled()
		return
	if close_rect().grow(6).has_point(art):
		close()
	elif zoom_in_rect().grow(5).has_point(art):
		zoom = clampf(zoom * 1.4, ZOOM_MIN, ZOOM_MAX)
	elif zoom_out_rect().grow(5).has_point(art):
		zoom = clampf(zoom / 1.4, ZOOM_MIN, ZOOM_MAX)
	elif info_rect().has_point(art):
		if picking != "":
			if course_rect().grow(4).has_point(art) and selected >= 0 and (pick_anywhere or atlas.settled(selected)):
				var id := selected
				close()
				star_picked.emit(id)
			return
		if selected >= 0 and system_rect().grow(4).has_point(art):
			system_asked.emit(selected)
		elif teleporting:
			if course_rect().grow(4).has_point(art):
				teleport_asked.emit(selected)
		elif course_rect().grow(4).has_point(art) and can_set():
			course = -1 if selected == course else selected
			course_set.emit(course)
		elif stranded and rescue_rect().grow(4).has_point(art):
			close()
			rescue_called.emit()
	elif view_rect().has_point(art):
		_fingers[finger] = art
		_start = art
		_moved = 0.0 if _fingers.size() == 1 else 100.0
	queue_redraw()


func slide(finger: int, art: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var was: Vector2 = _fingers[finger]
	if _fingers.size() == 1:
		yaw += (art.x - was.x) * 0.008
		pitch = clampf(pitch + (art.y - was.y) * 0.006, 0.2, 1.55)
		_moved = maxf(_moved, art.distance_to(_start))
	else:
		for other in _fingers:
			if other != finger:
				var before: float = was.distance_to(_fingers[other])
				if before > 4.0:
					zoom = clampf(zoom * art.distance_to(_fingers[other]) / before, ZOOM_MIN, ZOOM_MAX)
				break
	_fingers[finger] = art
	queue_redraw()


func lift(finger: int) -> void:
	if not _fingers.has(finger):
		return
	if _fingers.size() == 1 and _moved < TAP_SLOP:
		var star := pick(_fingers[finger])
		if star >= 0:
			selected = star
	_fingers.erase(finger)
	queue_redraw()


func can_set() -> bool:
	return selected >= 0 and selected != here and (selected == course or not atlas.plot(here, selected).is_empty())


func _process(delta: float) -> void:
	if shown:
		if selected >= 0 and _fingers.is_empty():
			focus = focus.lerp(atlas.at(selected), 1.0 - exp(-4.0 * delta))
		queue_redraw()


## Which names are written first: what you picked, real stars, then the settled.
func _rank(id: int) -> int:
	if id == selected:
		return 0
	if id == here or id == course or id == target():
		return 1
	if Atlas.REAL_SUNS.has((atlas.star(id) as GalaxyMap.Star).name):
		return 3
	if id >= MilkyWay.REAL:
		return 4
	return 4 if atlas.settled(id) else 5


## The system the GPS leads to, or -1.
func target() -> int:
	return gps.call() if gps.is_valid() else -1


## A pulsing orange diamond, tagged, round the system the GPS leads to.
func _draw_target(p: Vector2) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
	var r := 13.0 + roundf(beat * 4.0)
	Pixel.disc(self, p, r, Color(Holo.ORANGE, 0.10 + 0.12 * beat))
	draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r),
		p + Vector2(-r, 0), p + Vector2(0, -r)]), Holo.ORANGE, 2)
	draw_rect(Rect2(p + Vector2(-9, 19), Vector2(18, 10)), Color(0.015, 0.025, 0.07, 1.0))
	Pixel.centred(self, p + Vector2(0, 24), "GPS", 1, Holo.ORANGE)


func _button(r: Rect2, text: String, on: bool, scale := 1) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.BLUE if on else Holo.DIM, Holo.INK)
	Pixel.centred(self, r.get_center(), text, scale, Holo.LIGHT if on else Holo.DIM)


func _draw() -> void:
	if atlas == null:
		return
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	if not shown:
		_button(button_rect(), "MAP", true)
		return
	var top := -art_origin().y / s
	draw_rect(Rect2(0, minf(top, 0.0), 360, 780 - minf(top, 0.0)), Color(0.015, 0.025, 0.07, 0.97))
	var view := view_rect()
	var places := {}
	for id: int in _listed():
		var p := project(atlas.at(id))
		if view.has_point(p):
			places[id] = p
	# The gates, and the way you have set.
	for id: int in places:
		for other: int in atlas.gates(id):
			if other > id and places.has(other):
				draw_line(places[id], places[other], Color(0.35, 0.55, 0.9, 0.22), 1)
	if course >= 0:
		var from := here
		for to: int in atlas.plot(here, course):
			draw_line(project(atlas.at(from)), project(atlas.at(to)), Holo.CYAN, 2)
			from = to
	for id: int in places:
		var p: Vector2 = places[id]
		var at := atlas.at(id)
		# The Milky Way's own are a faint dust of their suns' colours.
		if id >= atlas.stars.size():
			var sun: int = atlas.star(id).sun
			draw_rect(Rect2((p - Vector2.ONE).round(), Vector2.ONE * 2), Color(Atlas.SUNS[sun][1], 0.5))
			continue
		var colour: Color = history.colour(holder(id)) if atlas.settled(id) else DARK
		# A square in the old holder's colour marks a system that changed hands lately.
		var was := history.lately(id)
		if not was.is_empty():
			draw_rect(Rect2((p - Vector2.ONE * 4.0).round(), Vector2.ONE * 8), history.colour(was.from), false, 1.0)
		# A stem down to the plane shows how high or low it sits.
		var foot := project(Vector3(at.x, 0, at.z))
		if view.has_point(foot):
			draw_line(p, foot, Color(colour, 0.3), 1)
			draw_rect(Rect2(foot - Vector2(1, 0), Vector2(3, 1)), Color(colour, 0.45))
		var big := 4.0 if atlas.settled(id) else 2.0
		draw_rect(Rect2((p - Vector2.ONE * big / 2.0).round(), Vector2.ONE * big), colour)
	_draw_reach()
	# Names, the ones that matter first; one that would cover another is left off.
	var names: Array = places.keys()
	names.sort_custom(func(x: int, y: int) -> bool: return _rank(x) < _rank(y))
	var taken: Array[Rect2] = []
	for id: int in names:
		var star: GalaxyMap.Star = atlas.star(id)
		var rank := _rank(id)
		if rank >= 3 and not (rank == 3 and zoom > 2.6) and not (rank == 4 and zoom > 6.0):
			continue
		var text := star.name.to_upper()
		var wide := Pixel.width(text, 1)
		var at: Vector2 = places[id] + Vector2(0, -14 if rank < 3 else -9)
		var box := Rect2(at - Vector2(wide / 2.0 + 1, 5), Vector2(wide + 2, 10))
		if taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			continue
		taken.append(box)
		var colour: Color = Holo.CREAM if id == selected else (history.colour(holder(id)) if atlas.settled(id) else DARK)
		Pixel.centred(self, at, text, 1, colour)
	if places.has(here):
		draw_arc(places[here], 7, 0, TAU, 16, Holo.GREEN, 1)
	if places.has(course):
		draw_arc(places[course], 9, 0, TAU, 16, Holo.CYAN, 1)
	if places.has(selected):
		var p: Vector2 = places[selected]
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				draw_line(p + Vector2(x * 9, y * 9), p + Vector2(x * 4, y * 9), Holo.CREAM, 1)
				draw_line(p + Vector2(x * 9, y * 9), p + Vector2(x * 9, y * 4), Holo.CREAM, 1)

	if places.has(target()):
		_draw_target(places[target()])

	Pixel.centred(self, Vector2(180, _top() + 20), "TELEPORT" if teleporting else "STAR MAP", 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 48), "FUEL %d/%d LY" % [floori(fuel), roundi(Economy.TANK)], 1, Holo.ORANGE)
	Pixel.centred(self, Vector2(180, _top() + 60), "%d LY FROM SOL" % roundi(focus.length()), 1, DARK)
	_button(zoom_out_rect(), "-", true, 2)
	_button(zoom_in_rect(), "+", true, 2)
	_draw_info()
	_button(close_rect(), "CLOSE", true, 2)


func _draw_info() -> void:
	var r := info_rect()
	Pixel.plate(self, r, Color(Holo.INK, 0.95), Holo.BLUE, Holo.DIM)
	if selected < 0:
		return
	var star: GalaxyMap.Star = atlas.star(selected)
	Pixel.text(self, r.position + Vector2(8, 8), star.name.to_upper(), 2, Holo.CREAM)
	var owner := "UNSETTLED. SUN GIVES %s." % ("FUEL" if atlas.scoopable(selected) else "NO FUEL")
	var colour := DARK
	if atlas.settled(selected) and holder(selected) >= 0:
		var power := holder(selected)
		owner = history.power_name(power).to_upper()
		colour = history.colour(power)
		var was := history.lately(selected)
		if not was.is_empty():
			owner += " (WAS %s)" % history.power_name(was.from).to_upper()
		var foes := history.foes(power)
		if not foes.is_empty():
			var war := "AT WAR"
			Pixel.text(self, Vector2(r.end.x - 8 - Pixel.width(war, 1), r.position.y + 42), war, 1, Holo.RED)
	Pixel.text(self, r.position + Vector2(8, 28), owner, 1, colour)
	Pixel.text(self, r.position + Vector2(8, 42), _way(), 1, Holo.ORANGE)
	if picking != "":
		_button(course_rect(), picking, pick_anywhere or atlas.settled(selected))
		return
	_button(system_rect(), "SYSTEM MAP", true)
	if teleporting:
		_button(course_rect(), "TELEPORT HERE", true)
		return
	if selected != here:
		_button(course_rect(), "CLEAR COURSE" if selected == course else "SET COURSE", can_set())
	if stranded:
		_button(rescue_rect(), "CALL A TUG %d CR" % Economy.RESCUE_PRICE, true)


## How the picked star is reached: gates cost nothing, jumps cost fuel.
func _way() -> String:
	if selected == here:
		return "YOU ARE HERE."
	var path := atlas.plot(here, selected)
	if path.is_empty():
		var far := atlas.distance(here, selected)
		return "%d LY. TOO FAR TO PLOT YET." % roundi(far) if far > Atlas.PLOT_FAR else "OUT OF REACH."
	var through := 0
	var jumps := 0
	var ly := 0.0
	var from := here
	for to: int in path:
		if atlas.gates(from).has(to):
			through += 1
		else:
			jumps += 1
			ly += atlas.distance(from, to)
		from = to
	var parts := PackedStringArray()
	if through > 0:
		parts.append("%d GATE%s" % [through, "" if through == 1 else "S"])
	if jumps > 0:
		parts.append("%d JUMP%s, %d LY OF FUEL" % [jumps, "" if jumps == 1 else "S", ceili(ly)])
	return " + ".join(parts)


## How far one jump can take you with what is in the tank.
func _draw_reach() -> void:
	var reach := minf(fuel, Atlas.JUMP_MAX)
	var middle := atlas.at(here)
	var ring := PackedVector2Array()
	for i in 49:
		var p := project(middle + Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0)) * reach)
		ring.append(p.clamp(view_rect().position, view_rect().end))
	draw_polyline(ring, Color(Holo.ORANGE, 0.45), 1)
