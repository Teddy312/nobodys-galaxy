## The whole Milky Way as a tilted hologram over the cockpit, from the entire galaxy
## down to single stars. Drag to turn it, pinch to come closer, drag with two fingers to
## move across it, tap a star and set a course for it. Search and bookmarks find places
## far off. The ship flies on meanwhile.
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
const ZOOM_MIN := 360.0 / 110000.0   ## art pixels per light year: the whole galaxy
const ZOOM_MAX := 16.0
const ZOOM_STEP := 2.4
## The steps of the ladder at the side: a name and how many light years fill the screen.
const LEVELS := [["GALAXY", 101000.0], ["REGION", 15000.0], ["BUBBLE", 330.0], ["STARS", 55.0]]
const DUST := [40000.0, 12000.0, 4000.0, 1300.0, 450.0, 150.0]   ## sizes of the cells of faint stars
const DUST_MOST := 70        ## in each cell
const ROWS := 7              ## search results shown
const KEEP := 8              ## bookmarks you may keep
const KEYS := ["1234567890", "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM<"]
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
var economy: Economy            ## where the bookmarks are kept
var yaw := -PI / 2.0            ## the galaxy's centre up the screen
var pitch := 0.95               ## 0 is edge on, a right angle is straight down
var zoom := 3.2                 ## art pixels per light year
var focus := Vector3.ZERO
var top_row: Callable           ## highest art row clear of the notch
var gps: Callable               ## the system the GPS leads to, or -1

var _fingers := {}              ## index -> where it is, in art pixels
var _start := Vector2.ZERO
var _moved := 0.0
var mark := ""                  ## the landmark picked, the star being the one nearest it
var page := ""                  ## "", "SEARCH" or "MARKS"
var query := ""
var found: Array = []           ## [system, landmark or "", name]
var _pan := Vector3.ZERO        ## how far two fingers have moved the view off what is picked
var _dust := {}                 ## [size, x, z] -> [places, colours]
var _index: Array = []
var _index_of: Atlas
var _art: Texture2D
var _sky := Control.new()       ## behind the map: the dark and the painted galaxy, smoothed
var _wild: Array = []          ## the Milky Way's stars round the middle of the view
var _wild_at := Vector3.INF
var _wild_of: Atlas
var _chart := Control.new()    ## the stars and places: drawn anew only when the view moves
var _on: CanvasItem            ## what the stars are being drawn on
var _charted: Array = []       ## the view the chart was last drawn for


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.show_behind_parent = true
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chart.show_behind_parent = true
	_chart.draw.connect(_draw_chart)
	add_child(_chart)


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
	mark = ""
	page = ""
	_pan = Vector3.ZERO
	focus = _aim()
	shown = true
	teleporting = false
	_fingers.clear()
	opened.emit()
	queue_redraw()


func search_rect() -> Rect2:
	return Rect2(12, _top() + 36, 32, 28)


func marks_rect() -> Rect2:
	return Rect2(316, _top() + 36, 32, 28)


## On the card: keep this place.
func keep_rect() -> Rect2:
	return Rect2(204, 603, 24, 24)


func level_rect(i: int) -> Rect2:
	return Rect2(284, 484 + i * 17, 64, 16)


func query_rect() -> Rect2:
	return Rect2(14, _top() + 30, 332, 32)


func row_rect(i: int) -> Rect2:
	return Rect2(14, _top() + 68 + i * 49, 332, 44)


func mark_rect(i: int) -> Rect2:
	return Rect2(14, _top() + 40 + i * 50, 332, 44)


func drop_rect(i: int) -> Rect2:
	return Rect2(mark_rect(i).end.x - 34, mark_rect(i).position.y + 10, 26, 24)


func key_rect(row: int, i: int) -> Rect2:
	var keys: String = KEYS[row]
	return Rect2((360.0 - keys.length() * 34.0) / 2.0 + i * 34 + 1, 506 + row * 42, 32, 38)


func space_rect() -> Rect2:
	return Rect2(60, 678, 190, 30)


func dash_rect() -> Rect2:
	return Rect2(256, 678, 44, 30)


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
	mark = ""
	page = ""
	_pan = Vector3.ZERO
	# Close enough to see it.
	zoom = maxf(zoom, 3.2)
	focus = _aim()
	queue_redraw()


## Who you believe holds a star: what you have heard, not what is so.
func holder(id: int) -> int:
	return history.known[id] if id < history.known.size() else -1


## You have heard that nothing of ours is left there.
func _theirs(id: int) -> bool:
	return history.tharn.ruined(id) and holder(id) < 0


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


## Where a place in space lands on the glass. Seen from above the galaxy: with the
## centre up the screen, longitude 90 is to the left.
func project(at: Vector3) -> Vector2:
	var p := at - focus
	var x := p.x * cos(yaw) + p.z * sin(yaw)
	var z := p.x * sin(yaw) - p.z * cos(yaw)
	return view_rect().get_center() + Vector2(x, z * sin(pitch) - p.y * cos(pitch)) * zoom


## The place in the galaxy's plane under a point of the glass.
func unproject(art: Vector2) -> Vector3:
	var d := (art - view_rect().get_center()) / zoom
	var z := (d.y - focus.y * cos(pitch)) / sin(pitch)
	return Vector3(focus.x + d.x * cos(yaw) + z * sin(yaw), 0.0, focus.z + d.x * sin(yaw) - z * cos(yaw))


## Light years across the screen.
func across() -> float:
	return 360.0 / zoom


## Which step of the ladder the view is at.
func level() -> int:
	var w := across()
	return 0 if w > 40000.0 else 1 if w > 2000.0 else 2 if w > 90.0 else 3


## What the view is centred on: what is picked, drawing towards the middle of the
## galaxy as all of it comes into sight.
func _aim() -> Vector3:
	var at := atlas.at(selected) if selected >= 0 else atlas.at(here)
	return (at + _pan).lerp(MilkyWay.CENTRE, _ramp(across(), 20000.0, 90000.0))


## 0 at a, 1 at b, smooth on a log scale.
static func _ramp(v: float, a: float, b: float) -> float:
	var t := clampf((log(v) - log(a)) / (log(b) - log(a)), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func pick(art: Vector2) -> int:
	var best := -1
	var near := 16.0
	for id: int in _listed():
		if across() > 2000.0 and id != here and id != course and id != selected:
			continue
		var d := project(atlas.at(id)).distance_to(art)
		# A settled system wins over a dim one beside it.
		if not atlas.settled(id):
			d += 3.0
		if d < near:
			near = d
			best = id
	return best


## The landmark under a point of the glass, or "".
func pick_mark(art: Vector2) -> String:
	if across() < 500.0 or across() > 50000.0:
		return ""
	var best := ""
	var near := 14.0
	for r: Array in Landmarks.ROWS:
		if r[1] == "SPIRAL ARM":
			continue
		var d := project(Landmarks.at(r[0])).distance_to(art)
		if d < near:
			near = d
			best = r[0]
	return best


## A tap on the map: a landmark, a star, or far out whichever star is there.
func _tap(art: Vector2) -> void:
	var landmark := pick_mark(art)
	var star := atlas.nearest(Landmarks.at(landmark)) if landmark != "" else pick(art)
	if star < 0 and across() > 2000.0:
		star = atlas.nearest(unproject(art))
	if star < 0:
		return
	selected = star
	mark = landmark
	_pan = Vector3.ZERO


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)


## Takes the view to a place found by name or kept.
func go(id: int, landmark := "") -> void:
	page = ""
	selected = id
	mark = landmark
	_pan = Vector3.ZERO
	if landmark != "":
		var kind := Landmarks.kind(landmark)
		zoom = 360.0 / (101000.0 if landmark == "THE CENTRE" else maxf(Landmarks.at(landmark).distance_to(atlas.at(here)) * 2.5, 3000.0))
		zoom = clampf(zoom, ZOOM_MIN, ZOOM_MAX)
	else:
		zoom = 360.0 / 110.0
	focus = _aim()


# --- search ---

## Everything with a name: [name in capitals, system, landmark].
func _names() -> Array:
	if _index_of != atlas:
		_index_of = atlas
		_index = []
		for s in atlas.stars:
			_index.append([s.name.to_upper(), s.id, ""])
		for i in StarCatalogue.STARS.size():
			_index.append([(StarCatalogue.STARS[i][0] as String).to_upper(), MilkyWay.REAL + i, ""])
		for r: Array in Landmarks.ROWS:
			_index.append([r[0], -1, r[0]])
	return _index


func _where(entry_id: int, landmark: String) -> float:
	var at := Landmarks.at(landmark) if landmark != "" else atlas.at(entry_id)
	return at.distance_to(atlas.at(here))


func search(text: String) -> void:
	query = text
	found = []
	if text == "":
		return
	# Settlers' names come and go with the game, so are not in the index.
	var known: Array = _names() + atlas.colonies.keys().map(func(id: int) -> Array:
		return [atlas.star(id).title().to_upper(), id, ""])
	var hits: Array = known.filter(func(e: Array) -> bool: return (e[0] as String).contains(text))
	var order := func(e: Array) -> float:
		return _where(e[1], e[2]) + (0.0 if (e[0] as String).begins_with(text) else 1.0e7)
	var ranked: Array = hits.map(func(e: Array) -> Array: return [order.call(e), e])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var listed := {}
	for row: Array in ranked:
		var e: Array = row[1]
		if found.size() >= ROWS:
			break
		# A settled system can match by either of its names: once is enough.
		if e[2] == "":
			if listed.has(e[1]):
				continue
			listed[e[1]] = true
			found.append([e[1], "", atlas.star(e[1]).title().to_upper() if e[1] < atlas.stars.size() else e[0]])
		else:
			found.append([atlas.nearest(Landmarks.at(e[2])), e[2], e[0]])
	# A catalogue number says where its star is.
	var number := atlas.galaxy.find(text)
	if number >= 0:
		found.push_front([number, "", atlas.star(number).title().to_upper()])


func _press_key(key: String) -> void:
	if key == "<":
		search(query.left(-1))
	elif query.length() < 24:
		search(query + key)


# --- bookmarks ---

## The places always listed, then the ones you have kept: [system, landmark, title].
func bookmarks() -> Array:
	var out: Array = [[atlas.home(), "", "HOME"], [atlas.nearest(Vector3.ZERO), "", "SOL"],
		[atlas.nearest(MilkyWay.CENTRE), "THE CENTRE", "THE CENTRE"]]
	for row: Array in economy.bookmarks:
		out.append([row[0], row[1], row[1] if row[1] != "" else atlas.star(row[0]).title().to_upper()])
	return out


func kept() -> int:
	for i in economy.bookmarks.size():
		var row: Array = economy.bookmarks[i]
		if (mark != "" and row[1] == mark) or (mark == "" and row[1] == "" and row[0] == selected):
			return i
	return -1


## Keeps the picked place, or forgets it.
func toggle_keep() -> void:
	var at := kept()
	if at >= 0:
		economy.bookmarks.remove_at(at)
	elif economy.bookmarks.size() < KEEP:
		economy.bookmarks.append([selected, mark])


# --- touching ---

func _press_page(art: Vector2) -> void:
	if close_rect().grow(6).has_point(art):
		page = ""
		return
	if page == "SEARCH":
		for row in KEYS.size():
			for i in (KEYS[row] as String).length():
				if key_rect(row, i).grow(1).has_point(art):
					_press_key((KEYS[row] as String)[i])
					return
		if space_rect().grow(4).has_point(art):
			_press_key(" ")
		elif dash_rect().grow(4).has_point(art):
			_press_key("-")
		else:
			for i in found.size():
				if row_rect(i).has_point(art):
					go(found[i][0], found[i][1])
					return
		return
	var list := bookmarks()
	for i in list.size():
		if i >= 3 and drop_rect(i).grow(4).has_point(art):
			economy.bookmarks.remove_at(i - 3)
			return
		if mark_rect(i).has_point(art):
			go(list[i][0], list[i][1])
			return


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
	if page != "":
		_press_page(art)
		queue_redraw()
		return
	var step := -1
	for i in LEVELS.size():
		if level_rect(i).has_point(art):
			step = i
	if close_rect().grow(6).has_point(art):
		close()
	elif search_rect().grow(5).has_point(art):
		page = "SEARCH"
		search("")
	elif marks_rect().grow(5).has_point(art) and economy != null:
		page = "MARKS"
	elif zoom_in_rect().grow(5).has_point(art):
		zoom_by(ZOOM_STEP)
	elif zoom_out_rect().grow(5).has_point(art):
		zoom_by(1.0 / ZOOM_STEP)
	elif step >= 0:
		zoom = clampf(360.0 / float(LEVELS[step][1]), ZOOM_MIN, ZOOM_MAX)
	elif info_rect().has_point(art):
		if picking != "":
			if course_rect().grow(4).has_point(art) and selected >= 0 and (pick_anywhere or atlas.settled(selected)):
				var id := selected
				close()
				star_picked.emit(id)
			return
		if selected >= 0 and economy != null and keep_rect().grow(3).has_point(art):
			toggle_keep()
		elif selected >= 0 and system_rect().grow(4).has_point(art):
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
					zoom_by(art.distance_to(_fingers[other]) / before)
				# Both fingers going the same way move across the galaxy.
				var moved := (art - was) / 2.0
				_pan += unproject(view_rect().get_center() - moved) - unproject(view_rect().get_center())
				break
	_fingers[finger] = art
	queue_redraw()


func lift(finger: int) -> void:
	if not _fingers.has(finger):
		return
	if _fingers.size() == 1 and _moved < TAP_SLOP:
		_tap(_fingers[finger])
	_fingers.erase(finger)
	queue_redraw()


func can_set() -> bool:
	return selected >= 0 and selected != here and (selected == course or not atlas.plot(here, selected).is_empty())


func _process(delta: float) -> void:
	if shown:
		if _fingers.is_empty():
			var aim := _aim()
			focus = focus.lerp(aim, 1.0 - exp(-4.0 * delta))
			# Come to rest once it is a fraction of a dot off, so the stars stay drawn.
			if focus.distance_to(aim) * zoom < 0.25:
				focus = aim
		else:
			focus = _aim()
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
	_sky.queue_redraw()
	# A new view, or something on it that changes by itself: looked at once a second.
	var view := [shown, page, yaw, pitch, zoom, focus, selected, here, course, target(), size,
		_top(), atlas, history, Time.get_ticks_msec() / 1000]
	if view != _charted:
		_charted = view
		_chart.queue_redraw()
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	if not shown:
		_button(button_rect(), "MAP", true)
		return
	if page == "SEARCH":
		_draw_search()
		return
	if page == "MARKS":
		_draw_marks()
		return
	var w := across()
	_draw_ends(w)

	Pixel.centred(self, Vector2(180, _top() + 18), _title(), 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 46), "FUEL %d/%d LY" % [floori(fuel), roundi(Economy.TANK)], 1, Holo.ORANGE)
	Pixel.centred(self, Vector2(180, _top() + 58), "%d LY FROM SOL" % roundi(focus.length()), 1, DARK)
	_icon_search(search_rect())
	_icon_marks(marks_rect())
	for i in LEVELS.size():
		var y := 486.0 + i * 17
		var on := i == level()
		draw_rect(Rect2(339, y, 5, 5), Holo.ORANGE if on else DARK)
		if i < LEVELS.size() - 1:
			draw_line(Vector2(341.5, y + 6), Vector2(341.5, y + 16), DARK, 1)
		if on:
			Pixel.text(self, Vector2(334 - Pixel.width(LEVELS[i][0], 1), y - 1), LEVELS[i][0], 1, Holo.ORANGE)
	_button(zoom_out_rect(), "-", true, 2)
	_button(zoom_in_rect(), "+", true, 2)
	_draw_info()
	_button(close_rect(), "CLOSE", true, 2)


func _title() -> String:
	if teleporting:
		return "TELEPORT"
	match level():
		0:
			return "MILKY WAY"
		1:
			var arm := MilkyWay.arm_name(focus)
			return arm if arm != "" else "BETWEEN ARMS"
		2:
			return "THE BUBBLE" if focus.length() < 300.0 else "DEEP SPACE"
	if focus.length() < 100.0:
		return "NEAR SOL"
	return "STAR MAP" if focus.length() < 300.0 else "DEEP SPACE"


## The stars themselves: thousands of small things, too slow to draw afresh every frame.
func _draw_chart() -> void:
	if not shown or page != "" or atlas == null:
		return
	_on = _chart
	var s := art_scale()
	_chart.draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	var w := across()
	_draw_dust(w)
	_draw_stars(w)
	_draw_landmarks(w)


## The dark behind the map and, on it, the painted galaxy lying in its plane.
func _draw_sky() -> void:
	if not shown or atlas == null:
		return
	var s := art_scale()
	_sky.draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	var top := -art_origin().y / s
	_sky.draw_rect(Rect2(0, minf(top, 0.0), 360, 780 - minf(top, 0.0)), Color(0.015, 0.025, 0.07, 0.98))
	var w := across()
	# Only a faint glow once inside it, where the stars themselves take over.
	var shade := _ramp(w, 1500.0, 6000.0) * lerpf(0.3, 1.0, _ramp(w, 12000.0, 60000.0))
	if page != "" or shade <= 0.01:
		return
	if _art == null:
		_art = load("res://art/map/galaxy.png")
	var across_x := Vector2(cos(yaw), sin(yaw) * sin(pitch)) * zoom
	var down_z := Vector2(sin(yaw), -cos(yaw) * sin(pitch)) * zoom
	var origin := view_rect().get_center() + Vector2(0, focus.y * cos(pitch) * zoom) - across_x * focus.x - down_z * focus.z
	_sky.draw_set_transform_matrix(Transform2D(0.0, Vector2(s, s), 0.0, art_origin()) * Transform2D(across_x, down_z, origin))
	_sky.draw_texture_rect(_art, Rect2(MilkyWay.CENTRE.x - 55000.0, -55000.0, 110000.0, 110000.0), false, Color(1, 1, 1, shade))


func _dust_cell(size: float, x: int, z: int) -> Array:
	var key := [size, x, z]
	if not _dust.has(key):
		if _dust.size() > 300:
			_dust.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("dust %d %d %d" % [size, x, z])
		var places := PackedVector3Array()
		var colours := PackedInt32Array()
		var middle := Vector3((x + 0.5) * size, 0, (z + 0.5) * size)
		# Fewer where there are fewer stars.
		var thick := clampf(sqrt(MilkyWay.density(middle) / MilkyWay.AT_SOL), 0.0, 1.0)
		for i in roundi(DUST_MOST * 2 * thick):
			var at := Vector3((x + rng.randf()) * size, rng.randfn(0.0, minf(size * 0.12, 400.0)), (z + rng.randf()) * size)
			# Fainter stars crowd into the arms, so those still show from inside.
			var arm := MilkyWay.arm(at) if size >= 1000.0 else 0.5
			if rng.randf() > 0.3 + 0.7 * arm:
				continue
			places.append(at)
			# The arms shine with young blue stars.
			colours.append(4 if arm > 0.6 and rng.randf() < 0.4 else rng.randi() % Atlas.SUNS.size())
		_dust[key] = [places, colours]
	return _dust[key]


## Faint stars that come into sight as you come closer, so that there is never nothing.
func _draw_dust(w: float) -> void:
	# The same sum as project(), worked out once for thousands of specks.
	var centre := view_rect().get_center()
	var across_x := Vector2(cos(yaw), sin(yaw) * sin(pitch)) * zoom
	var down_z := Vector2(sin(yaw), -cos(yaw) * sin(pitch)) * zoom
	var rise := Vector2(0, -cos(pitch)) * zoom
	var start := centre - across_x * focus.x - down_z * focus.z - rise * focus.y
	var top := _top()
	for size: float in DUST:
		var shade := _ramp(w, size * 0.12, size * 0.6) * (1.0 - _ramp(w, size * 1.2, size * 3.0))
		if shade <= 0.03:
			continue
		var at := Vector2i(floori(focus.x / size), floori(focus.z / size))
		for x in range(at.x - 1, at.x + 2):
			for z in range(at.y - 1, at.y + 2):
				var cell := _dust_cell(size, x, z)
				var places: PackedVector3Array = cell[0]
				for i in places.size():
					var at_ := places[i]
					var p := start + across_x * at_.x + down_z * at_.z + rise * at_.y
					if p.x >= 0 and p.x < 360 and p.y > top and p.y < 700:
						_on.draw_rect(Rect2(p.floor(), Vector2.ONE), Color(Atlas.SUNS[cell[1][i]][1], 0.55 * shade))


## Whether someone has been there, you or one of the powers: only then is it known what
## kind of star it is.
func travelled(id: int) -> bool:
	return atlas.settled(id) or (economy != null and economy.visited.has(id))


## The mark of a star someone has been to: its shape says what kind it is.
func _mark(at: Vector2, what: Dictionary, colour: Color) -> void:
	var p := at.round()
	var kind: String = what.kind
	var faint := Color(colour, colour.a * 0.55)
	var square := func(c: Vector2, size: int, tint: Color) -> void:
		_on.draw_rect(Rect2(c - Vector2.ONE * floorf(size / 2.0), Vector2.ONE * size), tint)
	var box := func(half: int, tint: Color) -> void:
		_on.draw_rect(Rect2(p - Vector2.ONE * half, Vector2.ONE * (half * 2 + 1)), tint, false, 1.0)
	if what.close:
		square.call(p + Vector2(-2, 1), 4, colour)
		square.call(p + Vector2(2, -1), 3, Color(StarKinds.colour("B"), colour.a))
	else:
		match kind:
			"O":
				square.call(p, 4, colour)
				box.call(4, faint)
			"B":
				square.call(p, 5, colour)
			"A", "F", "G":
				square.call(p, 4, colour)
			"K":
				square.call(p, 3, colour)
			"M":
				square.call(p, 2, colour)
			"RED_GIANT":
				square.call(p, 4, colour)
				box.call(4, faint)
			"RED_SUPERGIANT", "BLUE_SUPERGIANT":
				square.call(p, 5, colour)
				box.call(5, faint)
				for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					_on.draw_line(p + way * 6, p + way * 9, colour, 1.0)
			"WHITE_DWARF":
				square.call(p, 1, colour)
				box.call(3, faint)
			"PULSAR":
				square.call(p, 2, colour)
				_on.draw_line(p + Vector2(-7, -4), p + Vector2(7, 4), faint, 1.0)
			"BROWN_DWARF":
				box.call(2, colour)
			"WOLF_RAYET":
				square.call(p, 3, colour)
				for corner: Vector2 in [Vector2(-5, -5), Vector2(3, -5), Vector2(-5, 3), Vector2(3, 3)]:
					_on.draw_rect(Rect2(p + corner, Vector2(2, 2)), faint)
			"CARBON":
				square.call(p, 5, colour)
				square.call(p + Vector2(1, -1), 2, Color(0.1, 0.0, 0.02, colour.a))
			"YOUNG":
				square.call(p, 3, colour)
				_on.draw_line(p + Vector2(-6, 0), p + Vector2(6, 0), faint, 1.0)
	if not what.partner.is_empty():
		square.call(p + Vector2(5, -4), 2, Color(StarKinds.colour(what.partner.kind), colour.a))


## The systems, gates and stars, once near enough to tell them apart.
func _draw_stars(w: float) -> void:
	var shade := 1.0 - _ramp(w, 900.0, 4000.0)
	if shade <= 0.03:
		# From this far the whole bubble is one small ring.
		if w < 40000.0:
			var ring := PackedVector2Array()
			for i in 25:
				ring.append(project(Vector3(cos(TAU * i / 24.0), 0, sin(TAU * i / 24.0)) * GalaxyMap.RADIUS))
			_on.draw_polyline(ring, Holo.BLUE, 1)
		return
	var view := Rect2(0, _top() + 30, 360, 560 - _top())
	var places := {}
	for id: int in _listed():
		if id >= atlas.stars.size() and w > 150.0 and id != selected and id != here and id != course and not travelled(id):
			continue
		var p := project(atlas.at(id))
		if view.has_point(p):
			places[id] = p
	# The gates.
	for id: int in places:
		for other: int in atlas.gates(id):
			if other > id and places.has(other):
				_on.draw_line(places[id], places[other], Color(0.35, 0.55, 0.9, 0.22 * shade), 1)
	for id: int in places:
		var p: Vector2 = places[id]
		var at := atlas.at(id)
		# The Milky Way's own are a faint dust of their suns' colours.
		if BlackHoles.is_hole(id):
			_on.draw_circle(p, 3.0, Color.BLACK)
			_on.draw_arc(p, 4.0, 0, TAU, 12, Holo.ORANGE, 1)
			continue
		if id >= atlas.stars.size():
			if travelled(id):
				var what := atlas.kind(id)
				_mark(p, what, StarKinds.colour(what.kind))
			else:
				var sun: int = atlas.star(id).sun
				_on.draw_rect(Rect2((p - Vector2.ONE).round(), Vector2.ONE * 2), Color(Atlas.SUNS[sun][1], 0.55))
			continue
		var colour: Color = history.colour(holder(id)) if atlas.settled(id) else DARK
		if _theirs(id):
			colour = TharnModels.GREEN
		colour.a = shade
		# Theirs are marked by shape too: one power's colour is green as well.
		if _theirs(id):
			var tip := PackedVector2Array([p + Vector2(0, -8), p + Vector2(7, 5), p + Vector2(-7, 5), p + Vector2(0, -8)])
			_on.draw_polyline(tip, colour, 1.0)
		# A square in the old holder's colour marks a system that changed hands lately.
		var was := history.lately(id)
		if not was.is_empty() and w < 620.0:
			_on.draw_rect(Rect2((p - Vector2.ONE * 4.0).round(), Vector2.ONE * 8), history.colour(was.from), false, 1.0)
		# A stem down to the plane shows how high or low it sits.
		if w < 620.0:
			var foot := project(Vector3(at.x, 0, at.z))
			if view.has_point(foot):
				_on.draw_line(p, foot, Color(colour, 0.3 * shade), 1)
				_on.draw_rect(Rect2(foot - Vector2(1, 0), Vector2(3, 1)), Color(colour, 0.45 * shade))
		var big := (4.0 if atlas.settled(id) else 2.0) if w < 200.0 else (2.0 if w < 620.0 else 1.0)
		if w < 200.0 and travelled(id):
			_mark(p, atlas.kind(id), colour)
		else:
			_on.draw_rect(Rect2((p - Vector2.ONE * big / 2.0).round(), Vector2.ONE * big), colour)
	if w > 620.0:
		return
	# Names, the ones that matter first; one that would cover another is left off.
	var ranks: Array = [[], [], [], [], [], []]
	for id: int in places:
		var of := _rank(id)
		if of < 3 or (of == 3 and zoom > 2.6) or (of == 4 and zoom > 6.0):
			ranks[of].append(id)
	var names: Array = []
	for group: Array in ranks:
		names.append_array(group)
	var taken: Array[Rect2] = []
	for id: int in names:
		var star: GalaxyMap.Star = atlas.star(id)
		var rank := _rank(id)
		var text := star.title().to_upper()
		# A system its settlers renamed has the star's real name under theirs.
		var under := star.name.to_upper() if star.given != "" else ""
		var wide := maxf(Pixel.width(text, 1), Pixel.width(under, 1))
		var at: Vector2 = places[id] + Vector2(0, -14 if rank < 3 else -9)
		if under != "":
			at.y -= 9
		var box := Rect2(at - Vector2(wide / 2.0 + 1, 5), Vector2(wide + 2, 10 if under == "" else 19))
		if taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			continue
		taken.append(box)
		var colour: Color = Holo.CREAM if id == selected else (history.colour(holder(id)) if atlas.settled(id) else DARK)
		if id != selected and _theirs(id):
			colour = TharnModels.GREEN
		Pixel.centred(_on, at, text, 1, colour)
		if under != "":
			Pixel.centred(_on, at + Vector2(0, 9), under, 1, DARK)


func _draw_landmarks(w: float) -> void:
	var shade := _ramp(w, 500.0, 2000.0) * (1.0 - _ramp(w, 24000.0, 50000.0))
	if shade <= 0.03:
		return
	var taken: Array[Rect2] = []
	for r: Array in Landmarks.ROWS:
		if r[1] == "SPIRAL ARM" or r[1] == "BLACK HOLE":
			continue
		var at := Landmarks.at(r[0])
		var p := project(at)
		if p.x < 8 or p.x > 352 or p.y < _top() + 70 or p.y > 560:
			continue
		var colour := Color(Landmarks.COLOURS[r[1]], shade)
		var foot := project(Vector3(at.x, 0, at.z))
		if absf(foot.y - p.y) > 3.0:
			_on.draw_line(p, foot.clamp(p - Vector2(0, 60), p + Vector2(0, 60)), Color(colour, 0.4 * shade), 1)
		_on.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(4, 0), p + Vector2(0, 4), p + Vector2(-4, 0)]), colour)
		var wide := Pixel.width(r[0], 1)
		var middle := Vector2(clampf(p.x, wide / 2.0 + 4, 356 - wide / 2.0), p.y + 10)
		var box := Rect2(middle - Vector2(wide / 2.0 + 1, 5), Vector2(wide + 2, 10))
		if shade > 0.5 and (mark == r[0] or not taken.any(func(o: Rect2) -> bool: return o.intersects(box))):
			taken.append(box)
			Pixel.centred(_on, middle, r[0], 1, Color(Holo.CREAM, shade))


## You, the centre, the way you have set and what you have picked.
func _draw_ends(w: float) -> void:
	var me := project(atlas.at(here))
	if course >= 0:
		var from := here
		for to: int in atlas.plot(here, course):
			draw_line(project(atlas.at(from)), project(atlas.at(to)), Holo.CYAN, 2)
			from = to
		# The rest of a long way is worked out as you go.
		if from != course:
			draw_dashed_line(project(atlas.at(from)), project(atlas.at(course)), Holo.ORANGE, 1.0, 4.0)
	if zoom > 1.0:
		_draw_reach()
	draw_arc(me, 7 if w < 700.0 else 5, 0, TAU, 16, Holo.GREEN, 1)
	if w > 700.0:
		Pixel.centred(self, me + Vector2(0, -13), "YOU", 1, Holo.GREEN)
	if w > 15000.0:
		var middle := project(MilkyWay.CENTRE)
		draw_circle(middle, 3, Color.BLACK)
		draw_arc(middle, 3, 0, TAU, 12, Color("#ffd68c"), 1)
		draw_rect(Rect2(middle + Vector2(-20, -16), Vector2(40, 10)), Color(0.015, 0.025, 0.07, 0.85))
		Pixel.centred(self, middle + Vector2(0, -11), "CENTRE", 1, Holo.CREAM)
	if course >= 0:
		draw_arc(project(atlas.at(course)), 9, 0, TAU, 16, Holo.CYAN, 1)
	if selected >= 0:
		var p := project(Landmarks.at(mark) if mark != "" and w > 500.0 else atlas.at(selected))
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				draw_line(p + Vector2(x * 9, y * 9), p + Vector2(x * 4, y * 9), Holo.CREAM, 1)
				draw_line(p + Vector2(x * 9, y * 9), p + Vector2(x * 9, y * 4), Holo.CREAM, 1)
	if target() >= 0:
		var p := project(atlas.at(target()))
		if view_rect().has_point(p):
			_draw_target(p)


func _icon_search(r: Rect2) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.BLUE, Holo.DIM)
	var c := r.position + Vector2(14, 12)
	draw_arc(c, 6, 0, TAU, 12, Holo.LIGHT, 2)
	draw_line(c + Vector2(4, 4), c + Vector2(10, 10), Holo.LIGHT, 2)


func _bookmark(at: Vector2, colour: Color, full: bool) -> void:
	var shape := PackedVector2Array([at, at + Vector2(12, 0), at + Vector2(12, 17), at + Vector2(6, 12), at + Vector2(0, 17)])
	if full:
		draw_colored_polygon(shape, colour)
	shape.append(at)
	draw_polyline(shape, colour, 1)


func _icon_marks(r: Rect2) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.BLUE, Holo.DIM)
	_bookmark(r.position + Vector2(10, 5), Holo.CREAM, false)


func _place_line(id: int, landmark: String) -> Array:
	if landmark != "":
		return [Landmarks.kind(landmark), Landmarks.COLOURS[Landmarks.kind(landmark)]]
	if _theirs(id):
		return ["THARN HIVE" if history.tharn.hives.has(id) else "DEAD SYSTEM", TharnModels.GREEN]
	if atlas.settled(id) and holder(id) >= 0:
		return [history.power_name(holder(id)).to_upper(), history.colour(holder(id))]
	return ["STAR  UNSETTLED", DARK]


func _draw_row(r: Rect2, title: String, id: int, landmark: String, room: float) -> void:
	Pixel.plate(self, r, Holo.INK, Holo.BLUE, Holo.DIM)
	var line := _place_line(id, landmark)
	if landmark == "" and id >= 0 and id < atlas.stars.size() and atlas.star(id).given != "":
		line = ["%s  %s" % [atlas.star(id).name.to_upper(), line[0]], line[1]]
	Pixel.text(self, r.position + Vector2(10, 9), title, 2 if Pixel.width(title, 2) < r.size.x - room else 1, Holo.CREAM)
	Pixel.text(self, r.position + Vector2(10, 30), line[0], 1, line[1])
	var far := "%d LY" % roundi(_where(id, landmark))
	Pixel.text(self, Vector2(r.end.x - room - Pixel.width(far, 1), r.position.y + 30), far, 1, Holo.ORANGE)


func _draw_search() -> void:
	Pixel.centred(self, Vector2(180, _top() + 16), "SEARCH", 2, Holo.LIGHT)
	var box := query_rect()
	Pixel.plate(self, box, Holo.INK, Holo.BLUE, Holo.DIM)
	Pixel.text(self, box.position + Vector2(12, 9), query, 2, Holo.CREAM)
	draw_rect(Rect2(box.position.x + 14 + query.length() * 12, box.position.y + 8, 3, 16), Holo.ORANGE)
	if query != "" and found.is_empty():
		Pixel.centred(self, row_rect(0).get_center(), "NOTHING BY THAT NAME", 1, DARK)
	for i in found.size():
		_draw_row(row_rect(i), found[i][2], found[i][0], found[i][1], 10.0)
	for row in KEYS.size():
		for i in (KEYS[row] as String).length():
			_button(key_rect(row, i), (KEYS[row] as String)[i], true, 2)
	_button(space_rect(), "SPACE", true)
	_button(dash_rect(), "-", true, 2)
	_button(close_rect(), "BACK", true, 2)


func _draw_marks() -> void:
	Pixel.centred(self, Vector2(180, _top() + 18), "BOOKMARKS", 2, Holo.LIGHT)
	var list := bookmarks()
	for i in list.size():
		var r := mark_rect(i)
		_draw_row(r, list[i][2], list[i][0], list[i][1], 44.0)
		if i >= 3:
			_button(drop_rect(i), "X", true)
	_button(close_rect(), "BACK", true, 2)


func _draw_info() -> void:
	var r := info_rect()
	Pixel.plate(self, r, Color(Holo.INK, 0.95), Holo.BLUE, Holo.DIM)
	if selected < 0:
		return
	var title: String = mark if mark != "" else atlas.star(selected).title().to_upper()
	var scale := 2 if Pixel.width(title, 2) <= 176 else 1
	Pixel.text(self, r.position + Vector2(8, 8), title, scale, Holo.CREAM)
	# Under a settlers' name, the star's own; the lines below make room.
	var down := 0.0
	if mark == "" and atlas.star(selected).given != "":
		down = 7.0 if scale == 2 else 0.0
		Pixel.text(self, r.position + Vector2(8, 11 + 7 * scale), atlas.star(selected).name.to_upper(), 1, DARK)
	var owner := "UNSETTLED. SUN GIVES %s." % ("FUEL" if atlas.scoopable(selected) else "NO FUEL")
	if travelled(selected) and not BlackHoles.is_hole(selected):
		owner = "%s. %s." % [StarKinds.KINDS[atlas.kind(selected).kind].name, "FUEL" if atlas.scoopable(selected) else "NO FUEL"]
	if BlackHoles.is_hole(selected):
		owner = "BLACK HOLE, %s. NO FUEL." % ("FEEDING" if BlackHoles.glows(selected) else "QUIET")
	var colour := DARK
	if economy != null and mark == "" and economy.firsts.has(selected):
		owner = "FIRST CHARTED BY %s" % (economy.pilot if economy.pilot != "" else "YOU")
		colour = Holo.CYAN
	if mark != "":
		owner = Landmarks.kind(mark)
		colour = Landmarks.COLOURS[Landmarks.kind(mark)]
	elif atlas.settled(selected) and holder(selected) >= 0:
		var power := holder(selected)
		owner = history.power_name(power).to_upper()
		colour = history.colour(power)
		var was := history.lately(selected)
		if not was.is_empty():
			owner += " (WAS %s)" % history.power_name(was.from).to_upper()
		var foes := history.foes(power)
		if not foes.is_empty():
			var war := "AT WAR"
			Pixel.text(self, Vector2(r.end.x - 8 - Pixel.width(war, 1), r.position.y + 42 + down), war, 1, Holo.RED)
	Pixel.text(self, r.position + Vector2(8, 28 + down), owner, 1, colour)
	Pixel.text(self, r.position + Vector2(8, 42 + down), _way(), 1, Holo.ORANGE)
	if economy != null:
		_bookmark(keep_rect().position + Vector2(6, 3), Holo.CREAM, kept() >= 0)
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
	if atlas.long_way(here, selected):
		var far := atlas.distance(here, selected)
		return "%d LY. ABOUT %d JUMPS, %d REFUELS" % [roundi(far), atlas.jumps_about(here, selected), ceili(far / Economy.TANK)]
	var path := atlas.plot(here, selected)
	if path.is_empty():
		return "OUT OF REACH."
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
