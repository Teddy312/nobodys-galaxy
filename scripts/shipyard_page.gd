## The shipyard and YOUR SHIPS pages of the station menu: drawing and taps.
class_name ShipyardPage
extends RefCounted

const FIT_PANEL := Rect2(14, 184, 332, 534)
const SLIPS_PANEL := Rect2(14, 262, 332, 456)
const BUILD_HIT := Rect2(20, 622, 320, 40)
const MORE_HIT := Rect2(20, 590, 320, 30)     ## back to the hulls from the slips
const HULL_ROW := 53.0
const SHIP_ROW := 54.0
const CREW_ROW := 28.0                        ## a miner or trader with a captain
const OPEN_ROW := 168.0                       ## a ship of yours, tapped

var menu: StationMenu
var view := "list"               ## of the shipyard: list, fit, slot or slips
var hull := 0
var fit: Dictionary = Shipyard.STANDARD.duplicate()
var slot := "gun1"
var picked := -1                 ## the ship tapped on YOUR SHIPS
var _pictures := {}


func _init(of: StationMenu) -> void:
	menu = of


static func preset_rect(i: int) -> Rect2:
	return Rect2(20 + i * 108, 362, 104, 28)


static func slot_rect(i: int) -> Rect2:
	return Rect2(20, 397 + i * 27, 320, 24)


static func part_rect(i: int) -> Rect2:
	return Rect2(20, 414 + i * 40, 320, 36)


func faction() -> int:
	return Law.OWNERS.get(menu.here(), Law.LAWGIVER)


func standing() -> float:
	return menu.economy.law.standing[faction()]


func yard() -> Shipyard:
	return menu.economy.yard


func open() -> void:
	view = "list"
	picked = -1


## One step back within the shipyard. False when the next step leaves it.
func back() -> bool:
	if menu.page != "SHIPYARD" or view == "list":
		return false
	view = "fit" if view == "slot" else "list"
	return true


func panel() -> Rect2:
	if menu.page == "SHIPYARD" and (view == "fit" or view == "slot"):
		return FIT_PANEL
	if menu.page == "SHIPYARD" and view == "slips":
		return SLIPS_PANEL
	return StationMenu.TALL


func scrolls() -> bool:
	return menu.page == "YOUR SHIPS" or menu.page == "SHIPYARD" and view == "list"


func _here_slips() -> Array:
	return yard().slips.filter(func(b: Dictionary) -> bool:
		return b.system == menu.economy.system and b.port == menu.here())


# --- the lists ---

func rows() -> Array:
	var out: Array = []
	if menu.page == "YOUR SHIPS":
		out.append({"ship": yard().own, "flying": true})
		for ship: Dictionary in yard().fleet:
			out.append({"ship": ship, "flying": false})
		for build: Dictionary in yard().slips:
			out.append({"build": build})
		return out
	var waiting := _here_slips()
	if not waiting.is_empty():
		out.append({"slips": waiting.size()})
	var e := menu.economy
	out.append({"heading": "WITH A CAPTAIN  %d/%d" % [e.market.own_ships().size() + e.market.own_builds().size(), e.ships_most()]})
	out.append({"crew": Market.Job.MINER, "text": "MINER AND CAPTAIN", "price": Industry.MINER_PRICE})
	out.append({"crew": Market.Job.FREIGHTER, "text": "TRADER AND CAPTAIN", "price": Industry.TRADER_PRICE})
	var size := -1
	for i in Shipyard.HULLS.size():
		if Shipyard.HULLS[i].size != size:
			size = Shipyard.HULLS[i].size
			out.append({"heading": Shipyard.SIZE_NAMES[size]})
		out.append({"hull": i})
	return out


func height(row: Dictionary) -> float:
	if row.has("hull"):
		return HULL_ROW
	if row.has("crew"):
		return CREW_ROW
	if row.has("slips"):
		return 34.0
	if row.has("heading"):
		return StationMenu.HEADING
	if row.has("ship") and not row.flying and row.ship.id == picked:
		return OPEN_ROW
	return SHIP_ROW


func _box(on: CanvasItem, r: Rect2, edge: Color) -> void:
	Pixel.plate(on, r, Holo.GLASS, edge, Holo.INK)


func _say(on: CanvasItem, x: float, y: float, text: String, color: Color, k := 1) -> void:
	Pixel.text(on, Vector2(x, y), text, k, color)


func _right(on: CanvasItem, x: float, y: float, text: String, color: Color) -> void:
	Pixel.text(on, Vector2(x - Pixel.width(text, 1), y), text, 1, color)


func _button(on: CanvasItem, r: Rect2, text: String, edge := Holo.BLUE, ink := Holo.LIGHT) -> void:
	_box(on, r, edge)
	Pixel.centred(on, r.get_center(), text, 1, ink)


static func time_left(seconds: float) -> String:
	var s := ceili(maxf(seconds, 0.0))
	if s >= 3600:
		@warning_ignore("integer_division")
		return "%dH %02dM" % [s / 3600, s % 3600 / 60]
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]


static func minutes(seconds: float) -> String:
	var m := roundi(seconds / 60.0)
	@warning_ignore("integer_division")
	return "%d MIN" % m if m < 120 else "%d HOURS" % roundi(m / 60.0)


## Where a ship of yours is, in words.
func where(ship: Dictionary) -> String:
	var e := menu.economy
	if ship.ferry > 0.0:
		return "ON ITS WAY, %s" % time_left(ship.ferry)
	if yard().here(e, ship):
		return "PARKED HERE"
	if ship.system == e.system:
		return "AT %s" % Economy.place_name(ship.port)
	return "IN THE %s SYSTEM" % menu.atlas.star(ship.system).name.to_upper()


func _gates(ship: Dictionary) -> int:
	return 0 if ship.system == menu.economy.system else menu.history.hops(menu.economy.system, ship.system)


## Where the buttons of an opened ship row are, from the row's top left.
static func fly_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(8, 122), Vector2(298, 30))


static func captain_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(8, 101), Vector2(298, 28))


static func gps_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(8, 133), Vector2(298, 26))


func draw_row(on: CanvasItem, row: Dictionary, r: Rect2) -> void:
	var box := Rect2(r.position, Vector2(r.size.x - 6, r.size.y - 4))
	if row.has("heading"):
		_say(on, r.position.x + 2, r.position.y + 7, row.heading, Holo.ORANGE)
		on.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x - 6, 1), Holo.DIM)
	elif row.has("slips"):
		_button(on, box, "ON THE SLIPS HERE: %d" % row.slips, Holo.ORANGE, Holo.ORANGE)
	elif row.has("crew"):
		var can: bool = menu.economy.credits >= row.price
		_box(on, box, Holo.BLUE if can else Holo.DIM)
		_say(on, box.position.x + 8, box.position.y + 9, row.text, Holo.LIGHT if can else Holo.DIM)
		_right(on, box.end.x - 8, box.position.y + 9, "%d CR" % row.price, Holo.GREEN if can else Holo.RED)
	elif row.has("hull"):
		var n: int = row.hull
		var data: Dictionary = Shipyard.HULLS[n]
		var locked := not Shipyard.open_to(n, standing())
		_box(on, box, Holo.DIM if locked else Holo.BLUE)
		_picture(on, faction(), n, Rect2(box.position + Vector2(4, 3), Vector2(96, 43)),
			Color(0.32, 0.36, 0.5) if locked else Color.WHITE)
		var x := box.position.x + 108
		_say(on, x, box.position.y + 7, Shipyard.NAMES[faction()][n], Holo.DIM if locked else Holo.LIGHT)
		_say(on, x, box.position.y + 20, data.role, Holo.DIM if locked else Holo.BLUE)
		if locked:
			_say(on, x, box.position.y + 34, Shipyard.LOCKED[data.size] % Law.SHORT[faction()], Holo.RED)
		else:
			_say(on, x, box.position.y + 34, "FROM %d CR" % data.price, Holo.GREEN)
			_right(on, box.end.x - 8, box.position.y + 34, minutes(data.time), Holo.CREAM)
			_right(on, box.end.x - 8, box.position.y + 7, ">", Holo.BLUE)
	elif row.has("build"):
		var build: Dictionary = row.build
		_box(on, box, Holo.DIM)
		_picture(on, build.faction, build.hull, Rect2(box.position + Vector2(4, 3), Vector2(96, 44)))
		_say(on, box.position.x + 108, box.position.y + 12, Shipyard.name_of(build), Holo.LIGHT)
		_say(on, box.position.x + 108, box.position.y + 30, "BEING BUILT", Holo.ORANGE)
	else:
		_draw_ship_row(on, row, box)


func _draw_ship_row(on: CanvasItem, row: Dictionary, box: Rect2) -> void:
	var ship: Dictionary = row.ship
	var at := box.position
	var open_row: bool = not row.flying and ship.id == picked
	var here: bool = not row.flying and yard().here(menu.economy, ship)
	var colour := Holo.CYAN if row.flying else Holo.GREEN if here else Holo.ORANGE
	_box(on, box, colour)
	var text: String = "YOU ARE FLYING IT" if row.flying else where(ship)
	if not open_row:
		_picture(on, ship.faction, ship.hull, Rect2(at + Vector2(4, 3), Vector2(96, 44)))
		_say(on, at.x + 108, at.y + 12, Shipyard.name_of(ship), Holo.LIGHT)
		_say(on, at.x + 108, at.y + 30, text, colour)
		return
	_picture(on, ship.faction, ship.hull, Rect2(at + Vector2(6, 3), Vector2(302, 52)))
	_say(on, at.x + 10, at.y + 58, Shipyard.name_of(ship), Holo.LIGHT, 2)
	_say(on, at.x + 10, at.y + 80, text, colour)
	var r := Rect2(at, box.size)
	if here and not Shipyard.flyable(ship):
		_say(on, at.x + 10, at.y + 101, "HER CAPTAIN FLIES HER UNTIL HER", Holo.CREAM)
		_say(on, at.x + 10, at.y + 114, "COCKPIT IS DRAWN.", Holo.CREAM)
	elif here:
		_button(on, fly_rect(r), "FLY THIS ONE", Holo.CYAN, Holo.CREAM)
	elif ship.ferry <= 0.0:
		var gates := _gates(ship)
		_say(on, at.x + 10, at.y + 91, "A CAPTAIN: %d CR, %s" % [yard().ferry_price(gates), minutes(yard().ferry_time(gates))], Holo.GREEN)
		_button(on, captain_rect(r), "ORDER A CAPTAIN TO FLY IT HERE", Holo.CYAN, Holo.CREAM)
		_button(on, gps_rect(r), "I'LL GO TO IT  -  SET GPS")


## A tap on a list row. `art` is where, `r` is the row's place.
func tap_row(row: Dictionary, r: Rect2, art: Vector2) -> void:
	var e := menu.economy
	if row.has("slips"):
		menu.sound.play("click")
		view = "slips"
		menu.note = ""
	elif row.has("crew"):
		var no := e.buy_ship(row.crew)
		menu.note = no if no != "" else "ORDERED."
		menu.sound.play("deny" if no != "" else "repair")
		if no == "":
			menu.changed.emit()
	elif row.has("hull"):
		if not Shipyard.open_to(row.hull, standing()):
			menu.sound.play("deny")
			return
		menu.sound.play("click")
		hull = row.hull
		fit = Shipyard.preset(1, standing())
		view = "fit"
		menu.note = ""
	elif row.has("ship") and not row.flying:
		var ship: Dictionary = row.ship
		var box := Rect2(r.position, Vector2(r.size.x - 6, r.size.y - 4))
		if ship.id != picked:
			menu.sound.play("click")
			picked = ship.id
		elif yard().here(e, ship) and Shipyard.flyable(ship) and fly_rect(box).has_point(art):
			var no: String = menu.board.call(ship.id)
			menu.note = no
			menu.sound.play("repair" if no == "" else "deny")
			picked = -1
		elif not yard().here(e, ship) and ship.ferry <= 0.0 and captain_rect(box).has_point(art):
			var no := yard().send_for(e, ship.id, _gates(ship))
			menu.note = no
			menu.sound.play("click" if no == "" else "deny")
			menu.changed.emit()
		elif not yard().here(e, ship) and ship.ferry <= 0.0 and gps_rect(box).has_point(art):
			menu.note = "GPS SET."
			menu.ship_gps_asked.emit(ship.system, ship.port)
		else:
			picked = -1


# --- the pages ---

func draw() -> void:
	if menu.page == "YOUR SHIPS":
		menu._write(22, 270, menu.note if menu.note != "" else "%d OF %d SHIPS" % [yard().count(), Shipyard.MOST], Holo.CYAN)
		return
	match view:
		"list":
			menu._write(22, 270, menu.note if menu.note != "" else "%s HULLS" % Faction.NAMES[faction()].to_upper(),
				Holo.CYAN if menu.note != "" else Holo.BLUE)
		"fit":
			_draw_fit(Shipyard.PRESET_NAMES.size())
		"slot":
			_draw_fit(-1)
		"slips":
			_draw_slips()


func _draw_fit(presets: int) -> void:
	var data: Dictionary = Shipyard.HULLS[hull]
	_say(menu, 22, 208, Shipyard.NAMES[faction()][hull], Holo.LIGHT, 2)
	_right(menu, 338, 212, "%s %s" % [Shipyard.SIZE_NAMES[data.size], data.role], Holo.BLUE)
	_box(menu, Rect2(20, 228, 320, 128), Holo.DIM)
	_picture(menu, faction(), hull, Rect2(24, 231, 312, 122))
	for i in 3:
		var r := preset_rect(i)
		if fit == Shipyard.preset(i, standing()):
			Pixel.plate(menu, r, Color("#12305c"), Holo.CYAN, Holo.INK)
			Pixel.centred(menu, r.get_center(), Shipyard.PRESET_NAMES[i], 1, Holo.CREAM)
		else:
			_button(menu, r, Shipyard.PRESET_NAMES[i], Holo.DIM)
	var bars := Shipyard.bars(hull, fit)
	if presets > 0:
		for i in Shipyard.SLOTS.size():
			var s: String = Shipyard.SLOTS[i]
			var r := slot_rect(i)
			_box(menu, r, Holo.DIM)
			_say(menu, 28, r.position.y + 9, Shipyard.SLOT_NAMES[s], Holo.BLUE)
			_say(menu, 96, r.position.y + 9, Shipyard.list(s)[fit[s]].name, Holo.CREAM)
			_right(menu, 332, r.position.y + 9, ">", Holo.BLUE)
		_meters(bars, 539)
		var cost := Shipyard.price(hull, fit)
		_say(menu, 22, 582, "PRICE", Holo.BLUE)
		_say(menu, 22, 595, "%d CR" % cost, Holo.GREEN if menu.economy.credits >= cost else Holo.RED, 2)
		_say(menu, 210, 582, "BUILD TIME", Holo.BLUE)
		_say(menu, 210, 595, minutes(data.time), Holo.CREAM, 2)
		_say(menu, 22, 612, menu.note, Holo.CYAN)
		Pixel.plate(menu, BUILD_HIT, Color("#b8551a"), Color("#ffb340"), Color("#5a2408"))
		Pixel.centred(menu, BUILD_HIT.get_center(), "BUILD IT", 3, Holo.CREAM)
		return
	_say(menu, 22, 400, Shipyard.SLOT_NAMES[slot], Holo.ORANGE)
	var parts := Shipyard.list(slot)
	for i in parts.size():
		var part: Dictionary = parts[i]
		var r := part_rect(i)
		var fitted: bool = fit[slot] == i
		var locked := Shipyard.locked_part(slot, i, standing())
		_box(menu, r, Holo.CYAN if fitted else Holo.DIM)
		_say(menu, 28, r.position.y + 7, part.name, Holo.DIM if locked else Holo.CREAM)
		var extra := Shipyard.part_price(hull, slot, i) - Shipyard.part_price(hull, slot, fit[slot])
		var tag := "LOCKED" if locked else "FITTED" if fitted else "%+d CR" % extra
		_right(menu, 332, r.position.y + 7, tag, Holo.RED if locked else Holo.CYAN if fitted else Holo.GREEN)
		_say(menu, 28, r.position.y + 21, "THE %s MUST TRUST YOU" % Law.SHORT[faction()] if locked else part.says,
			Holo.RED if locked else Holo.BLUE)
	_meters(bars, 583)


func _meters(bars: Array, y: float) -> void:
	var names := ["SPEED", "GUNS", "SHIELD", "CARGO"]
	for i in 4:
		var x := 22.0 + (i % 2) * 172
		var at := y + (i / 2) * 16.0
		_say(menu, x, at, names[i], Holo.BLUE)
		for n in 10:
			menu.draw_rect(Rect2(x + 48 + n * 9, at, 7, 7), Holo.CYAN if n < bars[i] else Holo.DIM)


func _draw_slips() -> void:
	var waiting := _here_slips()
	_say(menu, 22, 292, "ON THE SLIPS", Holo.ORANGE)
	menu.draw_rect(Rect2(20, 302, 320, 1), Holo.DIM)
	if waiting.is_empty():
		_say(menu, 22, 316, "NOTHING. SHE'S BUILT AND PARKED HERE.", Holo.CREAM)
	else:
		var build: Dictionary = waiting[0]
		_box(menu, Rect2(20, 309, 320, 176), Holo.BLUE)
		_picture(menu, build.faction, build.hull, Rect2(26, 312, 308, 106))
		_say(menu, 30, 424, Shipyard.name_of(build), Holo.LIGHT, 2)
		if build.started:
			_right(menu, 330, 428, "%s LEFT" % time_left(build.left), Holo.CREAM)
			menu.draw_rect(Rect2(30, 448, 300, 10), Holo.DIM)
			var done: float = 1.0 - build.left / Shipyard.HULLS[build.hull].time
			menu.draw_rect(Rect2(30, 448, roundf(300 * clampf(done, 0.0, 1.0)), 10), Holo.CYAN)
			_say(menu, 30, 467, "IT WAITS HERE FOR YOU WHEN DONE.", Holo.BLUE)
		else:
			_say(menu, 30, 448, "WAITING FOR %s" % Economy.GOODS[maxi(build.short, 0)][0], Holo.RED)
			_say(menu, 30, 467, "SELL SOME HERE AND IT STARTS SOONER.", Holo.BLUE)
	if waiting.size() > 1:
		_say(menu, 22, 500, "NEXT IN LINE", Holo.ORANGE)
		menu.draw_rect(Rect2(20, 510, 320, 1), Holo.DIM)
		_box(menu, Rect2(20, 517, 320, 62), Holo.DIM)
		_picture(menu, waiting[1].faction, waiting[1].hull, Rect2(24, 521, 96, 54))
		_say(menu, 128, 534, Shipyard.name_of(waiting[1]), Holo.LIGHT)
		_say(menu, 128, 552, "AND %d MORE" % (waiting.size() - 2) if waiting.size() > 2 else "STARTS AFTER THIS ONE", Holo.BLUE)
	_button(menu, MORE_HIT, "BUY ANOTHER SHIP")


## A tap on the fitting, swapping or slips page.
func press(art: Vector2) -> void:
	match view:
		"fit", "slot":
			for i in 3:
				if preset_rect(i).grow(2).has_point(art):
					menu.sound.play("click")
					fit = Shipyard.preset(i, standing())
					view = "fit"
					menu.note = ""
					return
			if view == "slot":
				for i in Shipyard.list(slot).size():
					if part_rect(i).grow(1).has_point(art):
						if Shipyard.locked_part(slot, i, standing()):
							menu.sound.play("deny")
						else:
							menu.sound.play("click")
							fit[slot] = i
				return
			for i in Shipyard.SLOTS.size():
				if slot_rect(i).grow(1).has_point(art):
					menu.sound.play("click")
					slot = Shipyard.SLOTS[i]
					view = "slot"
					menu.note = ""
			if BUILD_HIT.has_point(art):
				var no := yard().order(menu.economy, faction(), hull, fit)
				menu.note = no
				if no == "":
					menu.sound.play("repair")
					view = "slips"
					menu.changed.emit()
				else:
					menu.sound.play("deny")
		"slips":
			if MORE_HIT.has_point(art):
				menu.sound.play("click")
				view = "list"


# --- pictures of ships ---

## The ship, rendered once and kept. `n` below zero is the starting fighter.
func _picture(on: CanvasItem, side: int, n: int, r: Rect2, tint := Color.WHITE) -> void:
	var key := "%d/%d" % [side, n] if n >= 0 else "starter"
	if not _pictures.has(key):
		_pictures[key] = _render(side, n)
	var shot: SubViewport = _pictures[key]
	var size := Vector2(shot.size)
	var k := minf(r.size.x / size.x, r.size.y / size.y)
	on.draw_texture_rect(shot.get_texture(), Rect2(r.get_center() - size * k / 2.0, size * k), false, tint)


func _render(side: int, n: int) -> SubViewport:
	var shot := SubViewport.new()
	shot.size = Vector2i(900, 390)
	shot.own_world_3d = true
	shot.transparent_bg = true
	shot.msaa_3d = Viewport.MSAA_4X
	shot.render_target_update_mode = SubViewport.UPDATE_ONCE
	var model: Node3D = Designs.model(side, n) if n >= 0 else preload("res://scripts/models/starter_fighter.gd").new().build()
	shot.add_child(model)
	var points: Array = []
	for c in model.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh is ArrayMesh:
			for i in mi.mesh.get_surface_count():
				for p: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					points.append(mi.transform * p)
	var dir := Vector3(-0.82, 0.44, -0.55).normalized()
	var right := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(right).normalized()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p: Vector3 in points:
		var q := Vector3(p.dot(right), p.dot(up), p.dot(dir))
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) / 2.0
	var target := right * mid.x + up * mid.y + dir * mid.z
	var ty := tan(deg_to_rad(11.0))
	var tx := ty * shot.size.x / shot.size.y
	var far := 0.0
	for p: Vector3 in points:
		var q := p - target
		far = maxf(far, q.dot(dir) + maxf(absf(q.dot(right)) / tx, absf(q.dot(up)) / ty) * 1.04)
	var camera := Camera3D.new()
	camera.fov = 22.0
	camera.near = far * 0.02
	camera.far = far * 30.0
	shot.add_child(camera)
	menu.add_child(shot)
	camera.look_at_from_position(target + dir * far, target)
	return shot
