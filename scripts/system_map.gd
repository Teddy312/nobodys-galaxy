## One system drawn as a line: the sun on the left, the planets in a row going out,
## their moons hanging below, stations beside whatever they circle and the gates at
## the far end. Tap anything and the GPS leads there. Drag to look along it.
class_name SystemMap
extends Control

signal opened
signal closed_all                      ## back to the cockpit, past the star map
signal chosen(system: int, place: String)

const TAP_SLOP := 8.0
const TAP_REACH := 22.0
const NARROW := 66.0                   ## a column with nothing beside its bodies
const WIDE := 124.0                    ## and one with stations beside them

var atlas: Atlas
var history: History
var economy: Economy
var system: StarSystem                 ## the one you are in
var flight: Flight
var cruise: Cruise
var shown := false
var viewing := -1                      ## the system on the glass
var scroll := Vector2.ZERO
var top_row: Callable
var nodes := {}                        ## name -> {"at", "size", "kind", "label", "full"}

var _lines: Array = []                 ## [from, to]
var _content := Vector2.ZERO
var _finger := -1
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _moved := 0.0
var _look := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func _top() -> float:
	return top_row.call() if top_row.is_valid() else 0.0


func view_rect() -> Rect2:
	return Rect2(0, _top() + 46, 360, 640 - _top() - 46)


func info_rect() -> Rect2:
	return Rect2(14, 648, 332, 62)


func back_rect() -> Rect2:
	return Rect2(22, 722, 150, 36)


func close_rect() -> Rect2:
	return Rect2(188, 722, 150, 36)


func open(id: int) -> void:
	viewing = id
	_look = atlas.look(id)
	_arrange()
	shown = true
	_finger = -1
	# Start on where you are, else on where the GPS leads, else at the sun.
	scroll = Vector2.ZERO
	var on := gps() if economy.goal_system == id and gps() != "" else here() if here() != "" else gps()
	if nodes.has(on):
		var view := view_rect()
		var at: Vector2 = nodes[on].at
		scroll = Vector2(view.size.x / 2.0 - at.x, view.size.y * 0.7 - at.y)
	_hold_scroll()
	opened.emit()
	queue_redraw()


func close() -> void:
	shown = false
	_finger = -1
	queue_redraw()


## A name without the system's own name in front of it: the title already says it.
func _short(label: String) -> String:
	var prefix: String = atlas.star(viewing).name.to_upper() + " "
	return label.trim_prefix(prefix)


func _arrange() -> void:
	nodes.clear()
	_lines.clear()
	var all := atlas.layout(viewing)
	# A den is on no chart until someone has told you of it.
	if not economy.dens.has(viewing):
		all = all.filter(func(p: Dictionary) -> bool: return not p.get("hidden", false))
	if not atlas.settled(viewing):
		all = all.filter(func(p: Dictionary) -> bool: return p.radius > 0.0 or p.kind == "gate")
	var round_of := {}              ## parent -> what circles it, nearest first
	for p: Dictionary in all:
		if not round_of.has(p.parent):
			round_of[p.parent] = []
		round_of[p.parent].append(p)
	for list: Array in round_of.values():
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	var line := 74.0
	var bottom := line + 60.0
	var sun: Dictionary = round_of[""][0]
	_node(sun, Vector2(34, line))
	var x := 92.0
	var last := Vector2(34, line)
	var gates: Array = []
	for p: Dictionary in round_of.get("sun", []):
		if p.kind == "gate":
			gates.append(p)
			continue
		var kids: Array = round_of.get(p.name, [])
		var beside: bool = kids.any(func(k: Dictionary) -> bool:
			return k.kind != "moon" or round_of.has(k.name))
		var at := Vector2(x + 30.0, line)
		_node(p, at)
		_lines.append([last, at])
		last = at
		var above := at
		var y := line + 58.0
		# Its stations come first, each on a short arm; the moons below them.
		for k: Dictionary in kids:
			if k.radius > 0.0:
				continue
			var spot := Vector2(at.x + 48.0, y)
			_node(k, spot)
			_lines.append([above, Vector2(at.x, y)])
			_lines.append([Vector2(at.x, y), spot])
			above = Vector2(at.x, y)
			y += 40.0
		for moon: Dictionary in kids:
			if moon.kind != "moon":
				continue
			var spot := Vector2(at.x, y)
			_node(moon, spot)
			_lines.append([above, spot])
			above = spot
			y = maxf(y + 40.0, _stations(round_of, moon, spot) + 26.0)
		bottom = maxf(bottom, y)
		x += WIDE if beside else NARROW
	if not gates.is_empty():
		var y := line
		var above := last
		for gate: Dictionary in gates:
			var at := Vector2(x + 48.0, y)
			_node(gate, at)
			_lines.append([above, at])
			above = at
			y += 44.0
		bottom = maxf(bottom, y)
		x += 110.0
	_content = Vector2(x + 6.0, bottom + 10.0)


## Hangs what has no size beside its body, to the right, one under the other.
## Returns how far down they reach.
func _stations(round_of: Dictionary, body: Dictionary, at: Vector2) -> float:
	var y := at.y
	var low := at.y
	for k: Dictionary in round_of.get(body.name, []):
		if k.radius > 0.0:
			continue
		var spot := Vector2(at.x + maxf(_size(body) + 20.0, 48.0), y)
		_node(k, spot)
		_lines.append([at, spot])
		low = y + 14.0
		y += 30.0
	return low


## How big a body is drawn, in art pixels: by its real size, but never too small to tap.
func _size(p: Dictionary) -> float:
	match p.kind:
		"star":
			return 30.0 if p.name == "sun" else 20.0
		"giant":
			return roundf(clampf(remap(log(p.radius) / log(10.0), 7.3, 7.9, 15.0, 24.0), 15.0, 24.0))
		"planet":
			return roundf(clampf(remap(p.radius, 2.0e6, 8.0e6, 7.0, 12.0), 7.0, 13.0))
		"moon":
			return roundf(clampf(remap(p.radius, 2.0e5, 2.6e6, 4.0, 8.0), 4.0, 8.0))
	return 7.0


func _node(p: Dictionary, at: Vector2) -> void:
	nodes[p.name] = {"at": at, "size": _size(p), "kind": p.kind, "label": _short(p.label), "full": p.label}


## The place nearest you, if this is the system you are in.
func here() -> String:
	if viewing != economy.system or flight == null:
		return ""
	var best := ""
	var near := INF
	for name: String in nodes:
		if not system.places.has(name):
			continue
		var d := flight.position.distance_to(system.local(name)) - system.radius(name)
		if d < near:
			near = d
			best = name
	return best


## The body or station the GPS leads to in the system on the glass, or "". A cargo
## pod or a war fleet shows as the world it hangs over.
func gps() -> String:
	var to := _gps_place()
	if nodes.has(to):
		return to
	var world := _world_of(to)
	return world if nodes.has(world) else ""


func _gps_place() -> String:
	if viewing == economy.system:
		return cruise.target if cruise != null and cruise.active() else economy.gps_here()
	return economy.goal_place if economy.goal_system == viewing else ""


## The world something adrift hangs over, or "".
func _world_of(place: String) -> String:
	if viewing == economy.system:
		return system.sites[place].by if system.sites.has(place) else ""
	for job in economy.jobs:
		if job.where() != viewing or economy.heading(job) != place:
			continue
		if job.kind == "FETCH":
			return job.target
		if Economy.war_job(job) and job.target == "front":
			# The same choice of world as when the fleets are placed there.
			var worlds := atlas.layout(viewing).filter(func(p: Dictionary) -> bool: return p.radius > 0.0 and p.kind != "star")
			return worlds[job.serial % worlds.size()].name if not worlds.is_empty() else ""
	return ""


## "CARGO POD OVER ", "WAR FLEETS AT " and so on, when the GPS is after something adrift.
func _adrift() -> String:
	var to := _gps_place()
	if nodes.has(to) or _world_of(to) == "":
		return ""
	if to == "belt":
		return "ASTEROID BELT, BY "
	if to.begins_with("ring:"):
		return "THE RINGS OF "
	if to.begins_with("wild:"):
		return "A SITE ON "
	if WarZone.war_site(to):
		return "FIGHTING BY " if viewing == economy.system else "WAR FLEETS AT "
	return "CARGO POD OVER "


func on_glass(name: String) -> Vector2:
	return view_rect().position + scroll + nodes[name].at


func pick(art: Vector2) -> String:
	var best := ""
	var near := INF
	for name: String in nodes:
		# A big body can be tapped anywhere on it.
		var d := on_glass(name).distance_to(art) - maxf(nodes[name].size - TAP_REACH, 0.0)
		if d < near and d < TAP_REACH:
			near = d
			best = name
	return best


func _input(event: InputEvent) -> void:
	if not shown:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		var art: Vector2 = (make_input_local(event).position - art_origin()) / art_scale()
		if event is InputEventScreenDrag:
			slide(event.index, art)
		elif event.pressed:
			touch(event.index, art)
		else:
			lift(event.index)


func touch(finger: int, art: Vector2) -> void:
	if back_rect().grow(4).has_point(art):
		close()
	elif close_rect().grow(4).has_point(art):
		close()
		closed_all.emit()
	elif view_rect().has_point(art) and _finger < 0:
		_finger = finger
		_start = art
		_last = art
		_moved = 0.0


func slide(finger: int, art: Vector2) -> void:
	if finger != _finger:
		return
	_moved = maxf(_moved, art.distance_to(_start))
	if _moved >= TAP_SLOP:
		scroll += art - _last
		_hold_scroll()
	_last = art
	queue_redraw()


func lift(finger: int) -> void:
	if finger != _finger:
		return
	_finger = -1
	if _moved < TAP_SLOP:
		var name := pick(_last)
		if name != "":
			chosen.emit(viewing, name)
	queue_redraw()


func _hold_scroll() -> void:
	var view := view_rect().size
	scroll.x = clampf(scroll.x, minf(view.x - _content.x, 0.0), 0.0)
	# A small system sits in the middle of the glass.
	var spare := view.y - _content.y
	scroll.y = floorf(spare * 0.4) if spare > 0.0 else clampf(scroll.y, spare, 0.0)


func _process(_delta: float) -> void:
	if shown:
		queue_redraw()


## A world's colour, turned the same way the sky turns it, so it matches the window.
func _colour(name: String, kind: String) -> Color:
	var moon := kind == "moon"
	var base := Color(0.66, 0.60, 0.52) if moon else Color(0.62, 0.45, 0.62)
	var turn: float = _look.moon_hue if moon else _look.hue
	if name != ("moon" if moon else "planet"):
		turn += (hash(name) % 100) / 100.0
	base.h = fposmod(base.h + turn, 1.0)
	return base


## A ball in art pixels, lit from the sun's side; giants are banded.
func _ball(c: Vector2, r: float, colour: Color, banded := false) -> void:
	var y := -r
	while y < r:
		var mid := y + 1.0
		var half := roundf(sqrt(maxf(r * r - mid * mid, 0.0)) / 2.0) * 2.0
		var row := colour
		if banded and posmod(floori((y + r) / 6.0), 2) == 1:
			row = colour.darkened(0.18)
		draw_rect(Rect2(c.x - half, c.y + y, half * 2.0, 2), row)
		# The night side falls away to the right.
		var dusk := roundf(half * 0.45 / 2.0) * 2.0
		draw_rect(Rect2(c.x + dusk, c.y + y, half - dusk, 2), row.darkened(0.45))
		var glint := roundf(half * 0.7 / 2.0) * 2.0
		if y < -r * 0.2:
			draw_rect(Rect2(c.x - glint, c.y + y, glint * 0.6, 2), row.lightened(0.18))
		y += 2.0


## The kind of the second sun of a pair on the glass.
func system_colour(name: String) -> String:
	for p: Dictionary in atlas.layout(viewing):
		if p.name == name:
			return p.get("star_kind", "G")
	return "G"


func _sun(c: Vector2, r: float, colour: Color) -> void:
	if BlackHoles.is_hole(viewing):
		Pixel.disc(self, c, r + 4.0, Color(colour, 0.6))
		Pixel.disc(self, c, r, Color.BLACK)
		return
	for i in [3, 2, 1]:
		Pixel.disc(self, c, r + i * 4.0, Color(colour, 0.09))
	Pixel.disc(self, c, r, colour * Color(1.0, 0.82, 0.55))
	Pixel.disc(self, c + Vector2(-4, -4), r * 0.72, colour * Color(1.0, 0.93, 0.75))
	Pixel.disc(self, c + Vector2(-8, -8), r * 0.3, colour)


func _station(c: Vector2, colour: Color, outpost: bool) -> void:
	if outpost:
		# A rock with a deck and a lamp on it.
		Pixel.disc(self, c + Vector2(0, 3), 6, Color("#8a6a55"))
		draw_rect(Rect2(c.x - 7, c.y - 3, 14, 3), Holo.LIGHT)
		draw_rect(Rect2(c.x + 2, c.y - 8, 2, 5), Holo.LIGHT)
		draw_rect(Rect2(c.x + 2, c.y - 10, 2, 2), colour)
		return
	# A hub with its ring.
	draw_rect(Rect2(c.x - 9, c.y - 2, 18, 4), Color("#8c93a8"))
	draw_rect(Rect2(c.x - 4, c.y - 7, 8, 14), Holo.LIGHT)
	draw_rect(Rect2(c.x - 11, c.y - 5, 3, 10), colour)
	draw_rect(Rect2(c.x + 8, c.y - 5, 3, 10), colour)
	draw_rect(Rect2(c.x - 2, c.y - 2, 4, 4), Holo.INK)


func _gate(c: Vector2) -> void:
	draw_arc(c, 8, 0, TAU, 12, Color("#8c93a8"), 3)
	draw_arc(c, 5, 0, TAU, 12, Holo.CYAN, 1)
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_rect(Rect2(c + dir * 9 - Vector2(2, 2), Vector2(4, 4)), Holo.LIGHT)


func _brackets(c: Vector2, r: float, colour: Color) -> void:
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var corner := c + Vector2(x * r, y * r)
			draw_line(corner, corner - Vector2(x * 6, 0), colour, 2)
			draw_line(corner, corner - Vector2(0, y * 6), colour, 2)


## The GPS target: a pulsing glow and brackets, tagged so it stands out.
func _target(c: Vector2, r: float, under_you: bool) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
	var out := r + 5.0 + roundf(beat * 3.0)
	Pixel.disc(self, c, out + 2.0, Color(Holo.ORANGE, 0.10 + 0.12 * beat))
	_brackets(c, out, Holo.ORANGE)
	# Above it, or to the left where YOU already stands above.
	var at := c + (Vector2(-out - 12.0, 0) if under_you else Vector2(0, -r - 17.0))
	draw_rect(Rect2(at - Vector2(9, 5), Vector2(18, 10)), Holo.ORANGE)
	Pixel.centred(self, at, "GPS", 1, Holo.INK)


func _button(r: Rect2, text: String) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, r.get_center(), text, 2, Holo.LIGHT)


func _draw() -> void:
	if not shown:
		return
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	var top := -art_origin().y / s
	draw_rect(Rect2(0, minf(top, 0.0), 360, 780 - minf(top, 0.0)), Color(0.015, 0.025, 0.07, 1.0))
	var owner: Color = history.colour(history.known[viewing]) if atlas.settled(viewing) else StarMap.DARK
	var shift := view_rect().position + scroll
	for line: Array in _lines:
		draw_line(line[0] + shift, line[1] + shift, Color(Holo.BLUE, 0.45), 1)
	var picked := gps()
	var you := here()
	for name: String in nodes:
		var n: Dictionary = nodes[name]
		var p: Vector2 = shift + n.at
		var r: float = n.size
		match n.kind:
			"star":
				_sun(p, r, StarKinds.colour(system_colour(name)) if name != "sun" else _look.sun)
			"planet", "giant", "moon":
				_ball(p, r, _colour(name, n.kind), n.kind == "giant")
			"gate":
				_gate(p)
			_:
				_station(p, owner, StarSystem.outpost(name))
		var writing := Holo.CREAM
		if n.kind == "gate":
			writing = Holo.BLUE
		elif n.kind != "star" and n.kind != "planet" and n.kind != "giant" and n.kind != "moon":
			writing = Holo.CYAN
		if name == picked:
			writing = Holo.ORANGE
			_target(p, maxf(r, 9.0), name == you)
		if name == you:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -r - 14), p + Vector2(5, -r - 14), p + Vector2(0, -r - 7)]), Holo.GREEN)
			Pixel.centred(self, p + Vector2(0, -r - 21), "YOU", 1, Holo.GREEN)
		var text: String = n.label
		# Gate names are long: the word GATE is left to the picture.
		if n.kind == "gate":
			text = text.trim_suffix(" GATE")
		# A dark strip keeps the lines from running through the name.
		var under := p + Vector2(0, maxf(r, 8.0) + 7.0)
		var wide := Pixel.width(text, 1) + 4.0
		draw_rect(Rect2(under - Vector2(wide / 2.0, 5), Vector2(wide, 10)), Color(0.015, 0.025, 0.07, 1.0))
		Pixel.centred(self, under, text, 1, writing)
	# Where there is fighting just now.
	if viewing == economy.system:
		var blink := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 220.0)
		for site: String in system.sites:
			var by := _world_of(site)
			if WarZone.war_site(site) and nodes.has(by):
				var q: Vector2 = shift + nodes[by].at + Vector2(maxf(nodes[by].size, 8.0) + 5.0, -6)
				for way in [Vector2(3, 3), Vector2(3, -3)]:
					draw_line(q - way, q + way, Color(Holo.RED, blink), 2)
	if nodes.values().any(func(n: Dictionary) -> bool: return n.kind == "gate"):
		for name: String in nodes:
			if nodes[name].kind == "gate":
				Pixel.centred(self, shift + nodes[name].at + Vector2(0, -20), "GATES", 1, Holo.BLUE)
				break

	# The list scrolls under the title and the panel.
	var view := view_rect()
	draw_rect(Rect2(0, minf(top, 0.0), 360, view.position.y - minf(top, 0.0)), Color(0.015, 0.025, 0.07, 1.0))
	draw_rect(Rect2(0, view.end.y, 360, 780 - view.end.y), Color(0.015, 0.025, 0.07, 1.0))
	Pixel.centred(self, Vector2(180, _top() + 18), atlas.star(viewing).title().to_upper(), 2, Holo.LIGHT)
	if atlas.star(viewing).given != "":
		Pixel.centred(self, Vector2(180, _top() + 34), atlas.star(viewing).title().to_upper(), 1, StarMap.DARK)
	_draw_info(picked)
	_button(back_rect(), "STAR MAP")
	_button(close_rect(), "CLOSE")


func _draw_info(picked: String) -> void:
	var r := info_rect()
	Pixel.plate(self, r, Color(Holo.INK, 0.95), Holo.BLUE, Holo.DIM)
	var at := r.position + Vector2(8, 8)
	if picked == "" and viewing == economy.system and economy.gps_here() == "":
		Pixel.text(self, at, "GPS:", 1, Holo.ORANGE)
		Pixel.text(self, at + Vector2(0, 14), "%s SYSTEM" % atlas.star(economy.course).title().to_upper(), 2, Holo.CREAM)
		Pixel.text(self, at + Vector2(0, 38), "JUMP FROM THE COCKPIT.", 1, Holo.ORANGE)
		return
	if picked == "":
		Pixel.text(self, at, "GPS: NOTHING HERE YET", 1, Holo.BLUE)
		Pixel.text(self, at + Vector2(0, 16), _way(), 1, Holo.ORANGE)
		return
	var full: String = _adrift() + nodes[picked].full
	Pixel.text(self, at, "GPS:", 1, Holo.ORANGE)
	Pixel.text(self, at + Vector2(0, 14), full, 2 if Pixel.width(full, 2) <= r.size.x - 16 else 1, Holo.CREAM)
	Pixel.text(self, at + Vector2(0, 38), _way(picked), 1, Holo.ORANGE)


## How far it is from here, or how you get to this system.
func _way(picked := "") -> String:
	if viewing == economy.system:
		if picked == "" or not system.places.has(picked):
			return "YOU ARE IN THIS SYSTEM."
		var far := maxf(flight.position.distance_to(system.local(picked)) - system.radius(picked), 0.0)
		return "%s AWAY" % Controls.far(far)
	var path := atlas.plot(economy.system, viewing)
	if path.is_empty():
		return "OUT OF REACH FROM HERE."
	return "%d SYSTEM%s AWAY" % [path.size(), "" if path.size() == 1 else "S"]
