## The whole galaxy as a tilted hologram over the cockpit. Drag to turn it, pinch to
## come closer, tap a star and set a course for it. The ship flies on meanwhile.
class_name StarMap
extends Control

signal opened
signal closed
signal course_set(system: int)   ## -1 clears it

const COLOURS := [Color("#ffb340"), Color("#58b8ff"), Color("#6eeb5a"), Color("#ff5a5c"), Color("#b58aff")]
const DARK := Color("#6a7296")
const ZOOM_MIN := 1.4
const ZOOM_MAX := 16.0
const TAP_SLOP := 8.0

var atlas: Atlas
var here := 0
var course := -1
var shown := false              ## the map is open
var selected := -1
var yaw := 0.3
var pitch := 0.85               ## 0 is edge on, a right angle is straight down
var zoom := 3.2                 ## art pixels per light year
var focus := Vector3.ZERO
var top_row: Callable           ## highest art row clear of the notch

var _fingers := {}              ## index -> where it is, in art pixels
var _start := Vector2.ZERO
var _moved := 0.0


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
	_fingers.clear()
	opened.emit()
	queue_redraw()


func close() -> void:
	shown = false
	_fingers.clear()
	closed.emit()
	queue_redraw()


## Where a place in space lands on the glass.
func project(at: Vector3) -> Vector2:
	var p := at - focus
	var x := p.x * cos(yaw) - p.z * sin(yaw)
	var z := p.x * sin(yaw) + p.z * cos(yaw)
	return view_rect().get_center() + Vector2(x, z * sin(pitch) - p.y * cos(pitch)) * zoom


func pick(art: Vector2) -> int:
	var best := -1
	var near := 16.0
	for s in atlas.stars:
		var d := project(atlas.at(s.id)).distance_to(art)
		# A settled system wins over a dim one beside it.
		if not atlas.settled(s.id):
			d += 3.0
		if d < near:
			near = d
			best = s.id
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
		if course_rect().grow(4).has_point(art) and can_set():
			course = -1 if selected == course else selected
			course_set.emit(course)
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
	return selected >= 0 and selected != here and (selected == course or not atlas.route(here, selected).is_empty())


func _process(delta: float) -> void:
	if shown:
		if selected >= 0 and _fingers.is_empty():
			focus = focus.lerp(atlas.at(selected), 1.0 - exp(-4.0 * delta))
		queue_redraw()


## Which names are written first: what you picked, real stars, then the settled.
func _rank(id: int) -> int:
	if id == selected:
		return 0
	if id == here or id == course:
		return 1
	if Atlas.REAL_SUNS.has((atlas.stars[id] as GalaxyMap.Star).name):
		return 3
	return 4 if atlas.settled(id) else 5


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
	for star in atlas.stars:
		var p := project(atlas.at(star.id))
		if view.has_point(p):
			places[star.id] = p
	# The gates, and the way you have set.
	for id: int in places:
		for other: int in atlas.gates(id):
			if other > id and places.has(other):
				draw_line(places[id], places[other], Color(0.35, 0.55, 0.9, 0.22), 1)
	if course >= 0:
		var from := here
		for to: int in atlas.route(here, course):
			draw_line(project(atlas.at(from)), project(atlas.at(to)), Holo.CYAN, 2)
			from = to
	for id: int in places:
		var p: Vector2 = places[id]
		var at := atlas.at(id)
		var colour: Color = COLOURS[atlas.owner(id)] if atlas.settled(id) else DARK
		# A stem down to the plane shows how high or low it sits.
		var foot := project(Vector3(at.x, 0, at.z))
		if view.has_point(foot):
			draw_line(p, foot, Color(colour, 0.3), 1)
			draw_rect(Rect2(foot - Vector2(1, 0), Vector2(3, 1)), Color(colour, 0.45))
		var big := 4.0 if atlas.settled(id) else 2.0
		draw_rect(Rect2((p - Vector2.ONE * big / 2.0).round(), Vector2.ONE * big), colour)
	# Names, the ones that matter first; one that would cover another is left off.
	var names: Array = places.keys()
	names.sort_custom(func(x: int, y: int) -> bool: return _rank(x) < _rank(y))
	var taken: Array[Rect2] = []
	for id: int in names:
		var star: GalaxyMap.Star = atlas.stars[id]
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
		var colour: Color = Holo.CREAM if id == selected else (COLOURS[atlas.owner(id)] if atlas.settled(id) else DARK)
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

	Pixel.centred(self, Vector2(180, _top() + 20), "STAR MAP", 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 36), "DRAG TO TURN. PINCH TO ZOOM.", 1, Holo.BLUE)
	_button(zoom_out_rect(), "-", true, 2)
	_button(zoom_in_rect(), "+", true, 2)
	_draw_info()
	_button(close_rect(), "CLOSE", true, 2)


func _draw_info() -> void:
	var r := info_rect()
	Pixel.plate(self, r, Color(Holo.INK, 0.95), Holo.BLUE, Holo.DIM)
	if selected < 0:
		return
	var star: GalaxyMap.Star = atlas.stars[selected]
	var look := atlas.look(selected)
	Pixel.text(self, r.position + Vector2(8, 8), star.name.to_upper(), 2, Holo.CREAM)
	var owner := "UNEXPLORED. NO GATE HERE."
	var colour := DARK
	if atlas.settled(selected):
		owner = Faction.NAMES[atlas.owner(selected)].to_upper()
		colour = COLOURS[atlas.owner(selected)]
	Pixel.text(self, r.position + Vector2(8, 28), owner, 1, colour)
	Pixel.text(self, r.position + Vector2(8, 42), "%s SUN  %d LY FROM SOL" % [look["class"], roundi(atlas.at(selected).length())], 1, Holo.BLUE)
	var jumps := atlas.route(here, selected).size()
	var line := "YOU ARE HERE." if selected == here else ("%d GATE JUMP%s AWAY" % [jumps, "" if jumps == 1 else "S"] if jumps > 0 else "OUT OF REACH FOR NOW.")
	Pixel.text(self, r.position + Vector2(8, 56), line, 1, Holo.ORANGE)
	if selected != here:
		_button(course_rect(), "CLEAR COURSE" if selected == course else "SET COURSE", can_set())
