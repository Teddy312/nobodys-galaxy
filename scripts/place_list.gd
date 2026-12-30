## Everywhere you can fly to in this system. Tap one and it becomes your course.
class_name PlaceList
extends Control

signal opened
signal closed
signal picked(place: String)
signal teleport_asked(place: String)  ## debug menu

var system: StarSystem
var flight: Flight
var course := ""                 ## where the nose would go now
var shown := false
var teleporting := false          ## opened from the debug menu: a tap goes there at once
var top_row: Callable
var _rows: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(now: String) -> void:
	course = now
	teleporting = false
	shown = true
	_rows = system.calls() + system.bodies() + system.sites.keys()
	_rows.sort_custom(func(a: String, b: String) -> bool: return distance(a) < distance(b))
	opened.emit()
	queue_redraw()


func close() -> void:
	shown = false
	closed.emit()
	queue_redraw()


func distance(place: String) -> float:
	return maxf(flight.position.distance_to(system.local(place)) - system.radius(place), 0.0)


func _top() -> float:
	return top_row.call() if top_row.is_valid() else 0.0


func row_rect(i: int) -> Rect2:
	var step := minf(30.0, (690.0 - _top() - 48.0) / maxf(_rows.size(), 1.0))
	return Rect2(10, _top() + 48 + i * step, 340, step - 2.0)


func close_rect() -> Rect2:
	return Rect2(110, 722, 140, 36)


func _input(event: InputEvent) -> void:
	if not shown or not event is InputEventScreenTouch:
		return
	get_viewport().set_input_as_handled()
	if event.pressed:
		var scale := size.x / Cockpit.ART.x
		press((make_input_local(event).position - Vector2(0, size.y - Cockpit.ART.y * scale)) / scale)


func press(art: Vector2) -> void:
	if close_rect().grow(6).has_point(art):
		close()
		return
	for i in _rows.size():
		if row_rect(i).has_point(art):
			var jump := teleporting
			close()
			(teleport_asked if jump else picked).emit(_rows[i])
			return


func _process(_delta: float) -> void:
	if shown:
		queue_redraw()


func _draw() -> void:
	if not shown:
		return
	var s := size.x / Cockpit.ART.x
	var origin := Vector2(0, size.y - Cockpit.ART.y * s)
	draw_set_transform(origin, 0.0, Vector2(s, s))
	var top := -origin.y / s
	draw_rect(Rect2(0, minf(top, 0.0), 360, 780 - minf(top, 0.0)), Color(0.015, 0.025, 0.07, 0.97))
	Pixel.centred(self, Vector2(180, _top() + 20), "TELEPORT" if teleporting else "THIS SYSTEM", 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 36), "TAP A PLACE TO GO THERE AT ONCE" if teleporting else "TAP A PLACE TO SET YOUR COURSE", 1, Holo.BLUE)
	for i in _rows.size():
		var place: String = _rows[i]
		var r := row_rect(i)
		Pixel.plate(self, r, Holo.GLASS, Holo.CYAN if place == course else Holo.DIM, Holo.INK)
		var y := r.get_center().y - 4.0
		var colour := Holo.CYAN if system.is_station(place) else Holo.CREAM
		Pixel.text(self, Vector2(r.position.x + 8, y), StarSystem.NAMES[place], 1, colour)
		var far := distance(place)
		Pixel.text(self, Vector2(202, y), Controls.far(far), 1, Holo.ORANGE)
		var seconds := roundi(Cruise.time_for(far, Cruise.SLOW))
		var eta := "%dS" % seconds if seconds < 90 else "%dMIN" % roundi(seconds / 60.0)
		Pixel.text(self, Vector2(290, y), eta, 1, Holo.BLUE)
	Pixel.plate(self, close_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, close_rect().get_center(), "CLOSE", 2, Holo.LIGHT)
