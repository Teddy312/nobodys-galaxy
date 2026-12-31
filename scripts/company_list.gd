## Everything you own, from anywhere: tap MAP to see where it is, SET GPS to be led to it.
class_name CompanyList
extends Control

signal opened
signal closed
signal map_asked(system: int)
signal gps_asked(thing: Dictionary)

const CARD := 76.0
const RISKS := ["SAFE", "NORMAL", "ANY"]
const WING := ["ATTACK", "DEFEND", "HOLD"]
const GOOD_SHORT := ["FOOD", "ORE", "MACHINES", "MEDICINE", "CRYSTALS", "STIMS", "GAS", "METAL", "FUEL CELLS",
	"ELECTRONICS", "HULL PARTS", "WEAPONS"]

var game: Main
var shown := false
var note := ""
var top_row: Callable
var scroll := 0.0
var _finger := Vector2.ZERO
var _dragged := 0.0
var telling := -1            ## the ship whose orders are up
var _choosing_escort := false
var _buy_at := -1            ## the first end of a route, while the second is picked
var _picking := 0            ## the order waiting for a star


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
	var y := _top() + (68 if _has_wing() else 40)
	return Rect2(10, y, 340, 692.0 - y)


func wing_rect(i: int) -> Rect2:
	return Rect2(80 + i * 90, _top() + 36, 84, 24)


func card_rect(i: int) -> Rect2:
	return Rect2(10, view_rect().position.y + i * CARD - scroll, 340, CARD - 5.0)


func orders_rect(i: int) -> Rect2:
	var r := card_rect(i)
	return Rect2(r.position.x + 8, r.end.y - 28, 90, 23)


func map_rect(i: int) -> Rect2:
	var r := card_rect(i)
	return Rect2(r.end.x - 164, r.end.y - 28, 70, 23)


func gps_rect(i: int) -> Rect2:
	var r := card_rect(i)
	return Rect2(r.end.x - 88, r.end.y - 28, 80, 23)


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
	for b: Market.Build in market.own_builds():
		out.append({"name": "NEW %s, %s" % ["MINER" if b.job == Market.Job.MINER else "TRADER", b.captain],
			"doing": market.building(b), "system": b.yard, "place": b.port, "ship": -1})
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


func _has_wing() -> bool:
	return game.economy.market.own_ships().any(func(s: Market.Ship) -> bool: return s.order == Market.Order.FOLLOW)


## -- orders ---------------------------------------------------------------------

func ship_told() -> Market.Ship:
	return game.economy.market.ships.get(telling)


## The orders this ship can be given: [order, words].
func order_list() -> Array:
	var ship := ship_told()
	var out: Array = [[Market.Order.FREE, "WORK FREELY"], [Market.Order.GOTO, "GO TO..."]]
	if ship.job == Market.Job.MINER:
		out.append([Market.Order.MINE, "MINE AT..."])
	else:
		out.append_array([[Market.Order.ROUTE, "RUN A ROUTE..."], [Market.Order.AREA, "TRADE AN AREA..."]])
	out.append_array([[Market.Order.FOLLOW, "FOLLOW ME"], [Market.Order.ESCORT, "ESCORT..."], [Market.Order.HOLD, "HOLD HERE"]])
	return out


func order_rect(i: int) -> Rect2:
	return Rect2(20 + (i % 2) * 164, _top() + 70 + floorf(i / 2.0) * 34, 156, 28)


func reach_rect(i: int) -> Rect2:
	return Rect2(96 + i * 62, _top() + 236, 56, 26)


func risk_rect(i: int) -> Rect2:
	return Rect2(96 + i * 83, _top() + 274, 77, 26)


func goods_list() -> Array:
	if ship_told().job == Market.Job.MINER:
		return [Industry.ORE, Industry.GAS, Industry.CRYSTALS]
	return range(Industry.COUNT)


func good_rect(i: int) -> Rect2:
	return Rect2(20 + (i % 3) * 109, _top() + 330 + floorf(i / 3.0) * 32, 102, 26)


func escort_rect(i: int) -> Rect2:
	return Rect2(20, _top() + 70 + i * 34, 320, 28)


func _others() -> Array:
	return game.economy.market.own_ships().filter(func(s: Market.Ship) -> bool:
		return s.id != telling and s.order != Market.Order.ESCORT)


func _give(order: int, at := -1, at2 := -1, charge := -1) -> void:
	var ship := ship_told()
	if ship == null:
		return
	game.economy.market.give(ship, order, at, at2, charge)
	game.save()


func _order_pressed(order: int) -> void:
	note = ""
	var market := game.economy.market
	var ship := ship_told()
	match order:
		Market.Order.FREE:
			_give(order)
		Market.Order.HOLD:
			_give(order)
		Market.Order.FOLLOW:
			var wing := market.own_ships().filter(func(s: Market.Ship) -> bool:
				return s.order == Market.Order.FOLLOW and s != ship)
			if wing.size() >= Market.WING_MOST:
				note = "%d SHIPS IS THE MOST IN YOUR WING." % Market.WING_MOST
				game.sound.play("deny")
				return
			_give(order)
		Market.Order.ESCORT:
			if _others().is_empty():
				note = "NO OTHER SHIP TO ESCORT."
				game.sound.play("deny")
				return
			_choosing_escort = true
		_:
			_picking = order
			_buy_at = -1
			_ask_star("BUY HERE" if order == Market.Order.ROUTE else "SEND HERE")
	game.sound.play("click")


func _ask_star(what: String) -> void:
	var at := market_whereabouts()
	_hide()
	game.star_map.choose(game.economy.system, what)
	game.star_map.show_star(at)


func market_whereabouts() -> int:
	return game.economy.market.whereabouts(ship_told())


## A star chosen on the map.
func star_chosen(system: int) -> void:
	if _picking == Market.Order.ROUTE and _buy_at < 0:
		_buy_at = system
		_ask_star("SELL HERE")
		return
	if _picking == Market.Order.ROUTE:
		_give(_picking, _buy_at, system)
	elif ship_told() != null:
		_give(_picking, system)
	reshow()


## Back to the orders after the map.
func reshow() -> void:
	if _picking == 0 or shown or game.star_map.shown:
		return
	_picking = 0
	shown = true
	opened.emit()
	queue_redraw()


func _hide() -> void:
	shown = false
	closed.emit()
	queue_redraw()


func open() -> void:
	telling = -1
	_choosing_escort = false
	_picking = 0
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
	if telling >= 0:
		_press_orders(art)
		queue_redraw()
		return
	if close_rect().grow(6).has_point(art):
		game.sound.play("click")
		close()
		return
	if _has_wing():
		for i in WING.size():
			if wing_rect(i).grow(3).has_point(art):
				game.sound.play("click")
				game.economy.wing_order = i
				game.save()
				queue_redraw()
				return
	if not view_rect().has_point(art):
		return
	var list := things()
	for i in list.size():
		if list[i].ship >= 0 and orders_rect(i).grow(3).has_point(art):
			game.sound.play("click")
			telling = list[i].ship
			_choosing_escort = false
			note = ""
			queue_redraw()
			return
		if map_rect(i).grow(3).has_point(art):
			game.sound.play("click")
			close()
			map_asked.emit(list[i].system)
			return
		if gps_rect(i).grow(3).has_point(art):
			gps_asked.emit(list[i])
			queue_redraw()
			return


func _press_orders(art: Vector2) -> void:
	var ship := ship_told()
	if ship == null or close_rect().grow(6).has_point(art):
		game.sound.play("click")
		if _choosing_escort and ship != null:
			_choosing_escort = false
		else:
			telling = -1
		note = ""
		return
	if _choosing_escort:
		var others := _others()
		for i in others.size():
			if escort_rect(i).grow(2).has_point(art):
				game.sound.play("click")
				_give(Market.Order.ESCORT, -1, -1, others[i].id)
				_choosing_escort = false
		return
	var orders := order_list()
	for i in orders.size():
		if order_rect(i).grow(2).has_point(art):
			_order_pressed(orders[i][0])
			return
	for i in 4:
		if reach_rect(i).grow(2).has_point(art):
			ship.reach = i
			game.sound.play("click")
			game.save()
			return
	for i in RISKS.size():
		if risk_rect(i).grow(2).has_point(art):
			ship.risk = i
			game.sound.play("click")
			game.save()
			return
	var goods := goods_list()
	for i in goods.size():
		if good_rect(i).grow(2).has_point(art):
			ship.goods ^= 1 << goods[i]
			game.sound.play("click")
			game.save()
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
	if telling >= 0 and ship_told() != null:
		_draw_orders()
		return
	telling = -1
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
		if thing.ship >= 0:
			_chip(orders_rect(i), "ORDERS", false)
		Pixel.plate(self, map_rect(i), Holo.GLASS, Holo.BLUE, Holo.INK)
		Pixel.centred(self, map_rect(i).get_center(), "MAP", 1, Holo.LIGHT)
		Pixel.plate(self, gps_rect(i), Holo.GLASS, Holo.ORANGE if on else Holo.BLUE, Holo.INK)
		Pixel.centred(self, gps_rect(i).get_center(), "GPS SET" if on else "SET GPS", 1, Holo.ORANGE if on else Holo.LIGHT)
	# Cards scrolled out of the window are covered again.
	draw_rect(Rect2(0, top, 360, view.position.y - top), back)
	draw_rect(Rect2(0, view.end.y, 360, 780 - view.end.y), back)
	Pixel.centred(self, Vector2(180, _top() + 20), "YOUR COMPANY", 2, Holo.LIGHT)
	if _has_wing():
		Pixel.text(self, Vector2(16, _top() + 45), "WING", 1, Holo.BLUE)
		for i in WING.size():
			_chip(wing_rect(i), WING[i], game.economy.wing_order == i)
	if list.is_empty():
		Pixel.centred(self, Vector2(180, _top() + 90), "NO SHIPS OR STATIONS.", 2, Holo.CREAM)
	Pixel.centred(self, Vector2(180, 704), note, 1, Holo.ORANGE)
	Pixel.plate(self, close_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, close_rect().get_center(), "CLOSE", 2, Holo.LIGHT)


func _chip(r: Rect2, text: String, on: bool) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.ORANGE if on else Holo.BLUE, Holo.INK)
	Pixel.centred(self, r.get_center(), text, 1, Holo.ORANGE if on else Holo.LIGHT)


func _draw_orders() -> void:
	var ship := ship_told()
	Pixel.centred(self, Vector2(180, _top() + 20), ship.name, 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 40), "CAPTAIN %s, %s" % [ship.captain, Market.rank(ship)], 1, Holo.BLUE)
	Pixel.centred(self, Vector2(180, _top() + 54), game.economy.market.doing(ship), 1, Holo.CYAN)
	if _choosing_escort:
		var others := _others()
		for i in others.size():
			_chip(escort_rect(i), "%s, %s" % [others[i].name, others[i].captain], ship.charge == others[i].id)
	else:
		var orders := order_list()
		for i in orders.size():
			_chip(order_rect(i), orders[i][1], ship.order == orders[i][0])
		Pixel.text(self, Vector2(20, reach_rect(0).position.y + 9), "GATES", 1, Holo.BLUE)
		for i in 4:
			_chip(reach_rect(i), str(i), ship.reach == i)
		Pixel.text(self, Vector2(20, risk_rect(0).position.y + 9), "RISK", 1, Holo.BLUE)
		for i in RISKS.size():
			_chip(risk_rect(i), RISKS[i], ship.risk == i)
		var goods := goods_list()
		Pixel.text(self, Vector2(20, good_rect(0).position.y - 12), "GOODS: ANY" if ship.goods == 0 else "GOODS: ONLY THESE", 1, Holo.BLUE)
		for i in goods.size():
			_chip(good_rect(i), GOOD_SHORT[goods[i]], ship.goods & (1 << goods[i]) != 0)
	Pixel.centred(self, Vector2(180, 704), note, 1, Holo.ORANGE)
	Pixel.plate(self, close_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, close_rect().get_center(), "BACK", 2, Holo.LIGHT)
