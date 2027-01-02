## The jobs you have taken, to be looked at from anywhere: tap SET GPS to be led to one.
class_name JobList
extends Control

signal opened
signal closed
signal picked(job: Economy.Job)

const CARD := 150.0
const DRAG := 8.0              ## a finger that moves further than this is scrolling
const FOOT := 696.0            ## the list ends here, above the note and CLOSE

var scroll := 0.0
var _down: Variant = null      ## where a finger came down on the list
var _from := 0.0
var _dragged := false

var game: Main
var shown := false
var note := ""
var top_row: Callable


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func _top() -> float:
	return top_row.call() if top_row.is_valid() else 0.0


## Under MAP, in the top right corner.
func button_rect() -> Rect2:
	return Rect2(316, _top() + 66, 40, 17)


func card_rect(i: int) -> Rect2:
	return Rect2(10, _top() + 52 + i * CARD - scroll, 340, CARD - 8.0)


func longest_scroll() -> float:
	return maxf(game.economy.jobs.size() * CARD - 8.0 - (FOOT - _top() - 52.0), 0.0)


func gps_rect(i: int) -> Rect2:
	var r := card_rect(i)
	return Rect2(r.end.x - 120, r.end.y - 36, 112, 28)


func close_rect() -> Rect2:
	return Rect2(110, 722, 140, 36)


## The button keeps out of the way while another screen is up.
func _button_shown() -> bool:
	return not (game.star_map.shown or game.system_map.shown or game.place_list.shown or game.company_list.shown
		or game.controls.tuning_open or (game.debug != null and game.debug.shown))


func open() -> void:
	shown = true
	note = ""
	scroll = 0.0
	_down = null
	opened.emit()
	queue_redraw()


func close() -> void:
	if not shown:
		return
	shown = false
	closed.emit()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var at: Vector2 = (make_input_local(event).position - art_origin()) / art_scale()
		if event.pressed:
			if shown:
				drag_start(at)
			elif _button_shown() and button_rect().grow(4).has_point(at):
				press(at)
			else:
				return
			get_viewport().set_input_as_handled()
		elif shown:
			drag_end(at)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and shown:
		drag_to((make_input_local(event).position - art_origin()) / art_scale())
		get_viewport().set_input_as_handled()


## A finger on the list either scrolls it or, lifted where it landed, presses what is there.
func drag_start(art: Vector2) -> void:
	_down = art
	_from = scroll
	_dragged = false


func drag_to(art: Vector2) -> void:
	if _down == null:
		return
	_dragged = _dragged or art.distance_to(_down) > DRAG
	if _dragged:
		scroll = clampf(_from + (_down as Vector2).y - art.y, 0.0, longest_scroll())
		queue_redraw()


func drag_end(art: Vector2) -> void:
	if _down != null and not _dragged:
		press(art)
	_down = null


func press(art: Vector2) -> void:
	if not shown:
		game.sound.play("click")
		open()
		return
	if close_rect().grow(6).has_point(art):
		game.sound.play("click")
		close()
		return
	var jobs := game.economy.jobs
	for i in jobs.size():
		if art.y < FOOT and art.y > _top() + 46.0 and gps_rect(i).grow(4).has_point(art) and not hand_in_here(jobs[i]):
			picked.emit(jobs[i])
			note = "GPS SET." if game.economy.gps_on(jobs[i]) else "OUT OF REACH FROM HERE."
			queue_redraw()
			return


## Parked where this one is handed in: there is nowhere to lead you.
func hand_in_here(job: Economy.Job) -> bool:
	var e := game.economy
	return game.docked and job.where() == e.system and e.heading(job) == e.port and (job.done or job.courier())


## Where the job wants you next, in words.
func where(job: Economy.Job) -> String:
	if not job.done:
		match job.kind:
			"MINE":
				return "A BELT OR RING"
			"CHART":
				return "%s, ITS SUN" % job.place
			"SCAN":
				return job.target_name
			"FETCH":
				return "POD OVER %s" % job.target_name
			"WAR", "CONVOY", "STATION", "SHIPS":
				return "THE WAR FLEETS"
	var to := game.economy.heading(job)
	for p: Dictionary in game.atlas.ports(job.where()):
		if p.id == to:
			return p.name
	return job.place


## Which system that is in, and how far off.
func far(job: Economy.Job) -> String:
	var e := game.economy
	if job.where() == e.system:
		return "IN THIS SYSTEM"
	var star: String = game.atlas.star(job.where()).title().to_upper()
	var path := game.atlas.plot(e.system, job.where())
	if path.is_empty():
		return "IN %s, OUT OF REACH" % star
	return "IN %s, %d SYSTEM%s AWAY" % [star, path.size(), "" if path.size() == 1 else "S"]


## How it stands.
func state(job: Economy.Job) -> String:
	if job.done and not job.courier():
		return "DONE: HAND IT IN"
	match job.kind:
		"HUNT":
			return "%d PIRATES TO GO" % job.size
		"RUSH":
			return "TIME LEFT: %dS" % ceili(job.left)
		"SCAN":
			return "SCANNED %d%%" % floori(job.progress * 100.0)
		"FETCH":
			return "POD NOT PICKED UP"
		"MINE":
			return "%d OF %d DUG" % [mini(game.economy.mined[job.good], game.economy.cargo[job.good]), job.size]
		"CHART":
			return "NOT CHARTED YET"
		"WAR":
			return "FIGHT NOT WON"
		"SHIPS":
			return "%d SHIPS TO GO" % job.size
		"CONVOY", "STATION":
			return "%d FIGHTS TO GO" % job.size
	return "%d CRATES ABOARD" % job.size


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if game == null or game.economy == null:
		return
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	if not shown:
		if _button_shown():
			Pixel.plate(self, button_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
			Pixel.centred(self, button_rect().get_center(), "JOBS", 1, Holo.LIGHT)
		return
	var top := -art_origin().y / s
	draw_rect(Rect2(0, minf(top, 0.0), 360, 780 - minf(top, 0.0)), Color(0.015, 0.025, 0.07, 0.98))
	var jobs := game.economy.jobs
	scroll = clampf(scroll, 0.0, longest_scroll())
	if jobs.is_empty():
		Pixel.centred(self, Vector2(180, _top() + 90), "NO JOBS YET.", 2, Holo.CREAM)
	for i in jobs.size():
		var job := jobs[i]
		var r := card_rect(i)
		var led := game.economy.gps_on(job)
		Pixel.plate(self, r, Holo.GLASS, Holo.ORANGE if led else Holo.DIM, Holo.INK)
		var x := r.position.x + 8
		var y := r.position.y + 8
		var title := job.title()
		var big := 2 if Pixel.width(title, 2) <= r.size.x - 16 else 1
		Pixel.text(self, Vector2(x, y), title, big, Holo.LIGHT)
		Pixel.text(self, Vector2(x, y + 24), "GO TO", 1, Holo.BLUE)
		Pixel.text(self, Vector2(x + 44, y + 24), where(job), 1, Holo.CREAM)
		Pixel.text(self, Vector2(x + 44, y + 38), far(job), 1, Holo.CREAM)
		Pixel.text(self, Vector2(x, y + 58), state(job), 1, Holo.ORANGE)
		var pay := "PAYS %d CR" % job.pay
		Pixel.text(self, Vector2(x, y + 76), pay, 1, Holo.GREEN)
		if job.bonus != "":
			Pixel.text(self, Vector2(x, y + 90), "+ " + job.extra(), 1, Holo.ORANGE)
		var button := gps_rect(i)
		var here := hand_in_here(job)
		Pixel.plate(self, button, Holo.GLASS, Holo.ORANGE if led else Holo.DIM if here else Holo.BLUE, Holo.INK)
		Pixel.centred(self, button.get_center(), "HAND IN HERE" if here else "GPS SET" if led else "SET GPS", 1,
			Holo.ORANGE if led else Holo.DIM if here else Holo.LIGHT)
	var behind := Color(0.015, 0.025, 0.07)
	draw_rect(Rect2(0, minf(top, 0.0), 360, _top() + 48.0 - minf(top, 0.0)), behind)
	draw_rect(Rect2(0, FOOT, 360, 780.0 - FOOT), behind)
	Pixel.centred(self, Vector2(180, _top() + 20), "YOUR JOBS", 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 38), "%d TAKEN" % jobs.size(), 1, Holo.BLUE)
	var longest := longest_scroll()
	if longest > 0.0:
		var room := FOOT - _top() - 52.0
		var bar := room * room / (room + longest)
		draw_rect(Rect2(354, _top() + 52.0 + (room - bar) * scroll / longest, 3, bar), Holo.BLUE)
	Pixel.centred(self, Vector2(180, 704), note, 1, Holo.CYAN)
	Pixel.plate(self, close_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, close_rect().get_center(), "CLOSE", 2, Holo.LIGHT)
