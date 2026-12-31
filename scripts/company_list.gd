## Everything you own, from anywhere: tap MAP to see where it is, SET GPS to be led to it.
class_name CompanyList
extends Control

signal opened
signal closed
signal map_asked(system: int)
signal gps_asked(thing: Dictionary)

const CARD := 50.0

var game: Main
var shown := false
var note := ""
var top_row: Callable
var scroll := 0.0
var _finger := Vector2.ZERO
var _dragged := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func _top() -> float:
	return top_row.call() if top_row.is_valid() else 0.0


## Under JOBS, in the top right corner.
func button_rect() -> Rect2:
	return Rect2(306, _top() + 89, 50, 17)


func view_rect() -> Rect2:
	var y := _top() + 40
	return Rect2(10, y, 340, 692.0 - y)


func card_rect(i: int) -> Rect2:
	return Rect2(10, view_rect().position.y + i * CARD - scroll, 340, CARD - 5.0)


func map_rect(i: int) -> Rect2:
	var r := card_rect(i)
	return Rect2(r.end.x - 108, r.position.y + 9, 36, 27)


func gps_rect(i: int) -> Rect2:
	var r := card_rect(i)
	return Rect2(r.end.x - 68, r.position.y + 9, 62, 27)


func close_rect() -> Rect2:
	return Rect2(110, 722, 140, 36)


func _button_shown() -> bool:
	return not (game.star_map.shown or game.system_map.shown or game.place_list.shown or game.job_list.shown
		or game.controls.tuning_open or (game.debug != null and game.debug.shown))


## Your ships, then your stations: {"name", "doing", "system", "place", "ship"}.
func things() -> Array:
	var out: Array = []
	var e := game.economy
	var market := e.market
	for ship: Market.Ship in market.own_ships():
		var at := market.whereabouts(ship)
		var place := ""
		if at == ship.dest and ship.state != Trade.State.PORT:
			place = ship.port
		elif at == ship.sys:
			place = ship.source
		var doing := market.doing(ship)
		out.append({"name": "%s, %s" % [ship.name, ship.captain], "doing": doing, "system": at, "place": place, "ship": ship.id})
	for system: int in e.outposts:
		var port: Dictionary = e.outposts[system][0]
		out.append({"name": port.name, "doing": "STATION AT %s" % _star(system), "system": system, "place": port.id, "ship": -1})
	return out


func _star(system: int) -> String:
	return game.atlas.stars[system].name.to_upper()


## Whether the GPS is leading to this one.
func led(thing: Dictionary) -> bool:
	if thing.ship >= 0:
		return game.economy.follow == thing.ship
	return game.economy.goal_system == thing.system and game.economy.goal_place == thing.place


func open() -> void:
	shown = true
	note = ""
	scroll = 0.0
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
		if not shown:
			if event.pressed and _button_shown() and button_rect().grow(4).has_point(at):
				game.sound.play("click")
				open()
				get_viewport().set_input_as_handled()
			return
		# A card is pressed on the way up, so that dragging the list presses nothing.
		if event.pressed:
			_finger = at
			_dragged = 0.0
		elif _dragged < 8.0:
			press(at)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and shown:
		var by: float = event.relative.y / art_scale()
		_dragged += absf(by)
		var most := maxf(things().size() * CARD - view_rect().size.y, 0.0)
		scroll = clampf(scroll - by, 0.0, most)
		get_viewport().set_input_as_handled()


func press(art: Vector2) -> void:
	if close_rect().grow(6).has_point(art):
		game.sound.play("click")
		close()
		return
	if not view_rect().has_point(art):
		return
	var list := things()
	for i in list.size():
		if map_rect(i).grow(3).has_point(art):
			game.sound.play("click")
			close()
			map_asked.emit(list[i].system)
			return
		if gps_rect(i).grow(3).has_point(art):
			gps_asked.emit(list[i])
			queue_redraw()
			return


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
			Pixel.centred(self, button_rect().get_center(), "COMPANY", 1, Holo.LIGHT)
		return
	var top := minf(-art_origin().y / s, 0.0)
	var back := Color(0.015, 0.025, 0.07, 0.98)
	draw_rect(Rect2(0, top, 360, 780 - top), back)
	var list := things()
	var view := view_rect()
	for i in list.size():
		var r := card_rect(i)
		if r.end.y < view.position.y or r.position.y > view.end.y:
			continue
		var thing: Dictionary = list[i]
		var on := led(thing)
		Pixel.plate(self, r, Holo.GLASS, Holo.ORANGE if on else Holo.DIM, Holo.INK)
		var x := r.position.x + 8
		Pixel.text(self, Vector2(x, r.position.y + 10), thing.name, 1, Holo.LIGHT)
		Pixel.text(self, Vector2(x, r.position.y + 27), thing.doing, 1, Holo.CYAN)
		Pixel.plate(self, map_rect(i), Holo.GLASS, Holo.BLUE, Holo.INK)
		Pixel.centred(self, map_rect(i).get_center(), "MAP", 1, Holo.LIGHT)
		Pixel.plate(self, gps_rect(i), Holo.GLASS, Holo.ORANGE if on else Holo.BLUE, Holo.INK)
		Pixel.centred(self, gps_rect(i).get_center(), "GPS SET" if on else "SET GPS", 1, Holo.ORANGE if on else Holo.LIGHT)
	# Cards scrolled out of the window are covered again.
	draw_rect(Rect2(0, top, 360, view.position.y - top), back)
	draw_rect(Rect2(0, view.end.y, 360, 780 - view.end.y), back)
	Pixel.centred(self, Vector2(180, _top() + 20), "YOUR COMPANY", 2, Holo.LIGHT)
	if list.is_empty():
		Pixel.centred(self, Vector2(180, _top() + 90), "NO SHIPS OR STATIONS.", 2, Holo.CREAM)
	Pixel.centred(self, Vector2(180, 704), note, 1, Holo.ORANGE)
	Pixel.plate(self, close_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, close_rect().get_center(), "CLOSE", 2, Holo.LIGHT)
