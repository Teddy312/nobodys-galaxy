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
var fitting := -1            ## the system whose station's modules are up
var cell := Vector2i(99, 99) ## and the empty cell chosen on it
var placing := -1            ## the system a station is being put in
var spot: Array = []         ## [what it circles, how far out, where round it]
const LAY_OFF := -3           ## not an order: the ship comes back to YOUR SHIPS
const PLACE := -2            ## waiting for the system to build in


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
	return Rect2(10, y, 340, 652.0 - y)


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
		out.append({"name": port.name, "doing": station_doing(system), "system": system, "place": port.id, "ship": -1,
			"station": true})
	return out


func _star(system: int) -> String:
	return game.atlas.star(system).name.to_upper()


## Whether the GPS is leading to this one.
func led(thing: Dictionary) -> bool:
	if thing.ship >= 0:
		return game.economy.follow == thing.ship
	return game.economy.goal_system == thing.system and game.economy.goal_place == thing.place


## Opens straight on a ship's orders.
func show_orders(ship: int) -> void:
	if not shown:
		open()
	telling = ship
	_choosing_escort = false
	note = ""


## -- building ---------------------------------------------------------------------

func build_rect() -> Rect2:
	return Rect2(80, 662, 200, 30)


## Opens straight on the map of a system, to choose the spot.
func start_placing(system: int) -> void:
	var no := game.economy.cannot_build(system)
	if not shown:
		open()
	if no != "":
		note = no
		game.sound.play("deny")
		return
	placing = system
	spot = []
	note = ""


## Opens straight on a station's modules.
func show_modules(system: int) -> void:
	if not shown:
		open()
	fitting = system
	cell = Vector2i(99, 99)
	note = ""


func site_centre() -> Vector2:
	return Vector2(180, _top() + 290)


## The worlds round the sun, and how the flat map draws their distances.
func _worlds() -> Array:
	return game.atlas.layout(placing).filter(func(p: Dictionary) -> bool: return p.parent == "sun" and p.radius > 0.0 and p.kind != "star")


func _span() -> Vector2:
	var inner := INF
	var outer := 0.0
	for p: Dictionary in _worlds():
		inner = minf(inner, p.distance)
		outer = maxf(outer, p.distance)
	if outer <= 0.0:
		inner = StarSystem.AU * 0.5
		outer = StarSystem.AU * 2.0
	return Vector2(inner * 0.4, outer * 1.5)


func map_point(distance: float, angle: float) -> Vector2:
	var span := _span()
	var r := 24.0 + 136.0 * clampf(log(distance / span.x) / log(span.y / span.x), 0.0, 1.0)
	return site_centre() + Vector2(cos(angle), sin(angle)) * r


## A spot tapped: beside a world if it is on one, else out on its own round the sun.
func spot_at(art: Vector2) -> Array:
	for p: Dictionary in _worlds():
		var at := map_point(p.distance, p.angle)
		if at.distance_to(art) < 16.0:
			var round := (art - at).angle() if art.distance_to(at) > 2.0 else 0.0
			return [p.name, p.radius * 4.0, round]
	var off := art - site_centre()
	var span := _span()
	var along := clampf((off.length() - 24.0) / 136.0, 0.0, 1.0)
	return ["sun", span.x * pow(span.y / span.x, along), off.angle()]


func confirm_rect() -> Rect2:
	return Rect2(60, _top() + 470, 240, 34)


func cell_rect(at: Vector2i) -> Rect2:
	return Rect2(180 - 32 + at.x * 66, _top() + 112 + at.y * 46, 62, 42)


func module_rect(i: int) -> Rect2:
	return Rect2(20 + (i % 2) * 164, _top() + 222 + floorf(i / 2.0) * 34, 156, 28)


## What can go on the chosen cell: [type, works, words, price].
func module_list() -> Array:
	var out: Array = []
	for type in [Industry.Module.HANGAR, Industry.Module.HABITAT, Industry.Module.DEFENCE]:
		out.append([type, -1, Industry.MODULES[type].name, Industry.MODULES[type].price])
	for n in Industry.WORKS.size():
		out.append([Industry.Module.FACTORY, n, Industry.WORKS[n].name, Industry.MODULES[Industry.Module.FACTORY].price])
	return out


func _press_placing(art: Vector2) -> void:
	if close_rect().grow(6).has_point(art):
		game.sound.play("click")
		placing = -1
		return
	if not spot.is_empty() and confirm_rect().grow(4).has_point(art):
		var no := game.economy.found_station(placing, spot)
		game.sound.play("deny" if no != "" else "repair")
		if no != "":
			note = no
			return
		game.atlas.extra = game.economy.outposts.duplicate(true)
		note = "BUILDING SITE LAID OUT."
		placing = -1
		game.save()
		return
	if art.distance_to(site_centre()) < 170.0:
		spot = spot_at(art)
		game.sound.play("click")


func _press_modules(art: Vector2) -> void:
	if close_rect().grow(6).has_point(art):
		game.sound.play("click")
		if cell.x != 99:
			cell = Vector2i(99, 99)
		else:
			fitting = -1
		note = ""
		return
	for x in range(-Industry.GRID.x / 2, Industry.GRID.x / 2 + 1):
		for y in range(-Industry.GRID.y / 2, Industry.GRID.y / 2 + 1):
			if cell_rect(Vector2i(x, y)).has_point(art):
				cell = Vector2i(x, y)
				note = ""
				game.sound.play("click")
				return
	if cell.x == 99:
		return
	var list := module_list()
	for i in list.size():
		if module_rect(i).grow(2).has_point(art):
			var no := game.economy.add_module(fitting, cell, list[i][0], list[i][1])
			game.sound.play("deny" if no != "" else "repair")
			note = no
			if no == "":
				cell = Vector2i(99, 99)
				game.save()
			return


## What a station is doing, in a line.
func station_doing(system: int) -> String:
	var market := game.economy.market
	var at := market.place(system, "picket9")
	if at == null:
		return "STATION AT %s" % _star(system)
	if at.raid_told:
		var left := ceili(maxf(at.raid_at - market.clock, 0.0))
		return "%s: RAIDERS IN %d:%02d" % [_star(system), left / 60, left % 60]
	if not at.sites.is_empty():
		var what: Dictionary = at.sites[0]
		for good: int in what.need:
			if what.need[good] > 0.5 and what.waited < Industry.WAIT_FOR_GOODS:
				return "%s: WAITS FOR %d %s" % [_star(system), ceili(what.need[good]), Economy.GOODS[good][0]]
		return "%s: BUILDING, %d MIN" % [_star(system), ceili(what.left / 60.0)]
	if at.damage > 0.0:
		return "%s: WRECKED" % _star(system)
	return "STATION AT %s" % _star(system)


func _has_wing() -> bool:
	return game.economy.market.own_ships().any(func(s: Market.Ship) -> bool: return s.order == Market.Order.FOLLOW)


## -- orders ---------------------------------------------------------------------

func ship_told() -> Market.Ship:
	return game.economy.market.ships.get(telling)


## The orders this ship can be given: [order, words].
func order_list() -> Array:
	var ship := ship_told()
	var out: Array = [[Market.Order.FREE, "WORK FREELY"], [Market.Order.GOTO, "GO TO..."]]
	if not ship.hull.is_empty():
		out.append_array([[Market.Order.MINE, "MINE AT..."], [Market.Order.ROUTE, "RUN A ROUTE..."],
			[Market.Order.AREA, "TRADE AN AREA..."]])
	elif ship.job == Market.Job.MINER:
		out.append([Market.Order.MINE, "MINE AT..."])
	else:
		out.append_array([[Market.Order.ROUTE, "RUN A ROUTE..."], [Market.Order.AREA, "TRADE AN AREA..."]])
	out.append_array([[Market.Order.FOLLOW, "FOLLOW ME"], [Market.Order.ESCORT, "ESCORT..."], [Market.Order.HOLD, "HOLD HERE"]])
	if not ship.hull.is_empty():
		out.append([LAY_OFF, "PAY OFF CAPTAIN"])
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
		LAY_OFF:
			var no := game.economy.yard.lay_off(game.economy, ship)
			note = no
			if no != "":
				game.sound.play("deny")
				return
			telling = -1
			game.save()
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


func _ask_star(what: String, anywhere := false) -> void:
	var at := game.economy.system if anywhere else market_whereabouts()
	_hide()
	game.star_map.choose(game.economy.system, what, anywhere)
	game.star_map.show_star(at)


func market_whereabouts() -> int:
	return game.economy.market.whereabouts(ship_told())


## A star chosen on the map.
func star_chosen(system: int) -> void:
	if _picking == PLACE:
		reshow()
		start_placing(system)
		return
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
	fitting = -1
	placing = -1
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
	if placing >= 0:
		_press_placing(art)
		queue_redraw()
		return
	if fitting >= 0:
		_press_modules(art)
		queue_redraw()
		return
	if telling >= 0:
		_press_orders(art)
		queue_redraw()
		return
	if close_rect().grow(6).has_point(art):
		game.sound.play("click")
		close()
		return
	if build_rect().grow(3).has_point(art):
		_picking = PLACE
		_ask_star("BUILD HERE", true)
		game.sound.play("click")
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
		if list[i].has("station") and orders_rect(i).grow(3).has_point(art):
			game.sound.play("click")
			show_modules(list[i].system)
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
	if placing >= 0:
		_draw_placing()
		return
	if fitting >= 0:
		_draw_modules()
		return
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
		elif thing.has("station"):
			_chip(orders_rect(i), "MODULES", false)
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
	_chip(build_rect(), "BUILD A STATION", false)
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


func _footer(words: String) -> void:
	Pixel.centred(self, Vector2(180, 704), note, 1, Holo.ORANGE)
	Pixel.plate(self, close_rect(), Holo.GLASS, Holo.BLUE, Holo.INK)
	Pixel.centred(self, close_rect().get_center(), words, 2, Holo.LIGHT)


func _draw_placing() -> void:
	Pixel.centred(self, Vector2(180, _top() + 20), "BUILD AT %s" % _star(placing), 2, Holo.LIGHT)
	var middle := site_centre()
	for p: Dictionary in _worlds():
		var at := map_point(p.distance, p.angle)
		draw_arc(middle, middle.distance_to(at), 0, TAU, 64, Holo.DIM, 1)
		Pixel.disc(self, at, 6.0 if p.kind == "giant" else 4.0, Holo.BLUE)
	Pixel.disc(self, middle, 9.0, Color("#ffd060"))
	if not spot.is_empty():
		var at := middle
		if spot[0] == "sun":
			at = map_point(spot[1], spot[2])
		else:
			for p: Dictionary in _worlds():
				if p.name == spot[0]:
					at = map_point(p.distance, p.angle) + Vector2.from_angle(spot[2]) * 10.0
		draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Holo.ORANGE)
		_chip(confirm_rect(), "BUILD HERE  %d CR" % Industry.OUTPOST_PRICE, false)
	_footer("BACK")


func _draw_modules() -> void:
	var market := game.economy.market
	var at := market.place(fitting, "picket9")
	if at == null:
		fitting = -1
		return
	var port: Dictionary = game.economy.outposts[fitting][0]
	Pixel.centred(self, Vector2(180, _top() + 20), port.name, 2, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, _top() + 40), station_doing(fitting), 1, Holo.CYAN)
	var coming := {}
	for what: Dictionary in at.sites:
		if what.has("cell"):
			coming[what.cell] = what
	for x in range(-Industry.GRID.x / 2, Industry.GRID.x / 2 + 1):
		for y in range(-Industry.GRID.y / 2, Industry.GRID.y / 2 + 1):
			var c := Vector2i(x, y)
			var r := cell_rect(c)
			var words := ""
			var colour := Holo.DIM
			if c == Vector2i.ZERO:
				words = "CORE"
				colour = Holo.ORANGE
			elif at.modules.has(c):
				words = Industry.MODULES[at.modules[c]].name
				colour = Holo.BLUE
			elif coming.has(c):
				words = "BUILDING"
				colour = Holo.CYAN
			Pixel.plate(self, r, Holo.GLASS, Holo.ORANGE if c == cell else colour, Holo.INK)
			Pixel.centred(self, r.get_center(), words, 1, Holo.LIGHT)
	var works := ", ".join(Industry.names(at.works))
	Pixel.centred(self, Vector2(180, _top() + 196), works, 1, Holo.BLUE)
	if cell.x != 99 and cell != Vector2i.ZERO and not at.modules.has(cell) and not coming.has(cell):
		var list := module_list()
		for i in list.size():
			var r := module_rect(i)
			Pixel.plate(self, r, Holo.GLASS, Holo.BLUE, Holo.INK)
			Pixel.centred(self, r.get_center() - Vector2(0, 5), list[i][2], 1, Holo.LIGHT)
			Pixel.centred(self, r.get_center() + Vector2(0, 7), "%d CR" % list[i][3], 1, Holo.GREEN)
	_footer("BACK")
