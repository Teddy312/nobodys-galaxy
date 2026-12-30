## The station menu, shown over the console while parked. You stay in the cockpit,
## and the hangar carries on outside the window.
class_name StationMenu
extends Control

signal launch_pressed
signal restart_pressed
signal changed                  ## something was bought, sold or taken: worth saving

## In the cockpit picture's own 360x780 pixels.
const PANEL := Rect2(14, 456, 332, 262)
const TALK := Rect2(20, 482, 320, 66)
const BUTTONS := ["MECHANIC", "DOCK CHIEF", "MARKET", "JOB BOARD", "BAR", "YOUR SHIP"]
const LAUNCH_HIT := Rect2(90, 668, 180, 42)     ## also BACK on the inner pages
const RESTART_HIT := Rect2(236, 640, 100, 20)

const MECHANIC := "RUE, MECHANIC"
const CHIEF := "OKORO, DOCK CHIEF"
const CHIEF_LINES := [
	["PIRATES WATCH THE RUN TO THE", "ROCK. THE FATTER YOUR HOLD, THE", "KEENER THEY ARE. ARM OR RUN."],
	["THE RINGS? OLD RACE COURSE.", "PILOTS STILL FLY IT FOR PRIDE."],
	["REQUEST DOCK BEFORE YOU COME", "IN, AND COME IN SLOW. I JUST", "PAINTED THAT DOOR."],
	["DON'T BRING STIMS IN HERE.", "WE DO SCAN. SOMETIMES."],
]
const PEOPLE := {
	"kestrel": {"mechanic": MECHANIC, "chief": CHIEF, "bar": "SAL, BARKEEP"},
	"picket": {"mechanic": "BO, MECHANIC", "chief": "IVO, FOREMAN", "bar": "THE CANTEEN"},
}
const PICKET_LINES := [
	["WE DIG ORE AND CRYSTALS AND WE", "EAT WHAT THE STATION SENDS.", "BRING FOOD AND YOU'LL DO WELL."],
	["CRYSTALS CRACK IF YOU TAKE", "HITS OR BUMP THINGS. FLY NICE."],
	["MEDICINE GOES OFF. DON'T SIGHT", "SEE WITH IT IN THE HOLD."],
]
const PART_NAMES := {"HOLD": "CARGO HOLD", "GUNS": "GUNS", "SHIELDS": "SHIELDS", "ENGINE": "ENGINE"}

var combat: Combat
var sound: Sound
var docking: Docking
var economy: Economy
var map_open := false          ## the star map is over the menu
var page := ""                  ## "", "MARKET", "JOB BOARD" or "YOUR SHIP"
var speaker := ""
var lines: Array = []
var note := ""                  ## one line at the foot of an inner page
var _chief_line := 0
var _sure := false              ## START OVER has been tapped once
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func button_rect(i: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(20 + (i % 2) * 164, 556 + (i / 2) * 36, 156, 30)


static func buy_rect(good: int) -> Rect2:
	return Rect2(218, 496 + good * 23, 56, 20)


static func sell_rect(good: int) -> Rect2:
	return Rect2(280, 496 + good * 23, 56, 20)


static func take_rect(slot: int) -> Rect2:
	return Rect2(268, 484 + slot * 38, 68, 32)


static func upgrade_rect(i: int) -> Rect2:
	return Rect2(236, 482 + i * 30, 100, 26)


func here() -> String:
	return economy.port


func open(news: Array = []) -> void:
	visible = true
	page = ""
	note = ""
	_time = 0.0
	var who: Dictionary = PEOPLE[Economy.kind(here())]
	var latest: Array = economy.trade.news
	if not news.is_empty():
		_say(who["chief"], news.slice(0, 3))
	elif combat.hull < 100.0 or combat.ammo < Combat.MISSILES:
		_say(who["mechanic"], ["YOU BROUGHT HER BACK WITH", "HOLES. TAP MECHANIC AND I'LL", "PATCH HER UP."])
	elif StarSystem.outpost(here()):
		_say(who["chief"], ["WELCOME TO %s." % Economy.PORT_NAMES[here()], "NOT MUCH, BUT THE ORE'S CHEAP."])
	elif not latest.is_empty():
		_say(who["chief"], ["NEWS FROM THE RUN:"] + _wrap(latest[-1]))
	else:
		_say(who["chief"], ["WELCOME TO %s." % Economy.PORT_NAMES[here()], "YOU'RE ON PAD %02d. LAUNCH" % (docking.pad + 1), "WHEN YOU'RE READY."])
	queue_redraw()


func close() -> void:
	visible = false


func tick(delta: float) -> void:
	_time += delta
	modulate.a = clampf(_time / 0.3, 0.0, 1.0)
	queue_redraw()


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func to_canvas(art: Vector2) -> Vector2:
	return art_origin() + art * art_scale()


## Breaks a line into pieces that fit the talk box.
static func _wrap(text: String, width := 30) -> Array:
	var out := [""]
	for word in text.split(" "):
		if out[-1] != "" and out[-1].length() + word.length() + 1 > width:
			out.append("")
		out[-1] += ("" if out[-1] == "" else " ") + word
	return out


func _say(who: String, what: Array) -> void:
	speaker = who
	lines = what


func press(at: Vector2) -> void:
	var art := (at - art_origin()) / art_scale()
	if LAUNCH_HIT.grow(6).has_point(art):
		Input.vibrate_handheld(60)
		if page == "":
			launch_pressed.emit()
		else:
			sound.play("click")
			page = ""
			note = ""
			queue_redraw()
		return
	match page:
		"":
			for i in BUTTONS.size():
				if button_rect(i).grow(2).has_point(art):
					_choose(BUTTONS[i])
		"MARKET":
			_press_market(art)
		"JOB BOARD":
			_press_jobs(art)
		"YOUR SHIP":
			_press_ship(art)
	queue_redraw()


func _press_market(art: Vector2) -> void:
	for i in Economy.GOODS.size():
		var moved := -1
		if buy_rect(i).grow(1).has_point(art):
			moved = economy.buy(i)
			if moved > 0:
				note = "BOUGHT %d %s" % [moved, Economy.GOODS[i][0]]
			else:
				note = "NO ROOM" if economy.used() >= economy.hold() else "CAN'T BUY THAT"
		elif sell_rect(i).grow(1).has_point(art):
			moved = economy.sell(i)
			note = "SOLD %d %s" % [moved, Economy.GOODS[i][0]] if moved > 0 else "NONE TO SELL"
		if moved >= 0:
			sound.play("click" if moved > 0 else "deny")
			changed.emit()


func _press_jobs(art: Vector2) -> void:
	for slot in Economy.BOARD_SIZE:
		if take_rect(slot).grow(2).has_point(art):
			var no := economy.take(slot)
			note = no if no != "" else "TAKEN. GOOD LUCK."
			sound.play("click" if no == "" else "deny")
			changed.emit()


func _press_ship(art: Vector2) -> void:
	if RESTART_HIT.grow(3).has_point(art):
		sound.play("click")
		if _sure:
			restart_pressed.emit()
		else:
			_sure = true
			note = "TAP AGAIN TO LOSE EVERYTHING."
		return
	_sure = false
	for i in Economy.UPGRADES.size():
		if upgrade_rect(i).grow(2).has_point(art):
			var part: String = Economy.UPGRADES[i]
			if economy.upgrade(part):
				note = "%s UPGRADED." % PART_NAMES[part]
				sound.play("repair")
				changed.emit()
			else:
				note = "ALREADY THE BEST." if economy.cost(part) == 0 else "YOU CAN'T AFFORD THAT YET."
				sound.play("deny")


func _choose(what: String) -> void:
	var who: Dictionary = PEOPLE[Economy.kind(here())]
	match what:
		"MECHANIC":
			if combat.hull < 100.0 or combat.shield < 100.0 or combat.ammo < Combat.MISSILES or economy.fuel < Economy.TANK - 0.5:
				var price := economy.repair_cost(combat.hull, Combat.MISSILES - combat.ammo)
				price += economy.fuel_cost()
				var paid := economy.pay(price)
				economy.fuel = Economy.TANK
				combat.repair()
				sound.play("repair")
				_say(who["mechanic"], ["HULL PATCHED, SHIELDS UP,", "MISSILES RACKED, TANK FULL.", "%d CR." % paid,
					"PAY THE REST NEVER." if paid < price else ""])
				Input.vibrate_handheld(120)
				changed.emit()
			else:
				sound.play("click")
				_say(who["mechanic"], ["NOTHING TO FIX. SHE'S IN", "BETTER SHAPE THAN I AM."])
		"DOCK CHIEF":
			sound.play("click")
			var cry := economy.trade.mayday()
			if cry != null:
				_say(who["chief"], ["THE %s IS UNDER ATTACK." % cry.name, "LAUNCH, POINT AT THE RED", "MARK AND CRUISE. THEY PAY."])
				return
			var talk: Array = PICKET_LINES if StarSystem.outpost(here()) else CHIEF_LINES
			_say(who["chief"], talk[_chief_line % talk.size()])
			_chief_line += 1
		"BAR":
			sound.play("click")
			if StarSystem.outpost(here()) and _tell_of_den(who["bar"]):
				return
			var tip := economy.rumour()
			_say(who["bar"], ["WORD IS %s FETCHES" % Economy.GOODS[tip[0]][0],
				"ABOUT %d AT %s." % [tip[1], Economy.PORT_SHORT[Economy.other(here())]],
				"PRICES MOVE, MIND."])
			changed.emit()
		_:
			sound.play("click")
			page = what
			note = ""
			_sure = false


## Over a drink at an outpost you may hear where the pirates put in.
func _tell_of_den(who: String) -> bool:
	for p: Dictionary in docking.system.places.values():
		if p.get("hidden", false):
			p.erase("hidden")
			economy.dens[economy.system] = true
			_say(who, ["THERE'S A DEN OUT HERE THEY", "DON'T PUT ON CHARTS. %s." % p.label, "STIMS COME CHEAP. IT'S ON", "YOUR LIST NOW."])
			changed.emit()
			return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or map_open or _time < 0.4:
		return
	if event is InputEventScreenTouch and event.pressed:
		press(make_input_local(event).position)


func _button(r: Rect2, text: String, on: bool) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.BLUE if on else Holo.DIM, Holo.INK)
	Pixel.centred(self, r.get_center(), text, 1, Holo.LIGHT if on else Holo.DIM)


func _write(x: float, y: float, text: String, color: Color) -> void:
	Pixel.text(self, Vector2(x, y), text, 1, color)


func _draw() -> void:
	if combat == null or economy == null:
		return
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	Pixel.plate(self, PANEL, Color(Holo.INK, 0.94), Holo.BLUE, Holo.DIM)
	var title: String = Economy.PORT_NAMES[here()] if page == "" else page
	_write(PANEL.position.x + 8, PANEL.position.y + 9, title, Holo.LIGHT)
	var right := "%d CR" % economy.credits
	if page == "" and StarSystem.hangar(here()):
		right = "PAD %02d   %s" % [docking.pad + 1, right]
	_write(PANEL.end.x - 8 - Pixel.width(right, 1), PANEL.position.y + 9, right, Holo.ORANGE)

	match page:
		"":
			_draw_front()
		"MARKET":
			_draw_market()
		"JOB BOARD":
			_draw_jobs()
		"YOUR SHIP":
			_draw_ship()

	Pixel.plate(self, LAUNCH_HIT, Color("#b8551a"), Color("#ffb340"), Color("#5a2408"))
	Pixel.centred(self, LAUNCH_HIT.get_center(), "LAUNCH" if page == "" else "BACK", 3, Holo.CREAM)

	# A frame counter, to judge how this test runs on the phone.
	var fps := "%d FPS  %d SHIPS MOVING" % [Engine.get_frames_per_second(), docking.traffic.moving()]
	var top := Vector2(180, maxf(-art_origin().y / s, 0.0) + 56)
	Pixel.plate(self, Rect2(top - Vector2(84, 9), Vector2(168, 18)), Color(Holo.GLASS, 0.75), Holo.DIM, Holo.INK)
	Pixel.centred(self, top, fps, 1, Holo.GREEN)
	var cry := economy.trade.mayday()
	if cry != null:
		var at := top + Vector2(0, 22)
		Pixel.plate(self, Rect2(at - Vector2(100, 9), Vector2(200, 18)), Color(Holo.GLASS, 0.85), Holo.RED, Holo.INK)
		Pixel.centred(self, at, "MAYDAY: %s  %dS" % [cry.name, ceili(cry.wait)], 1, Holo.RED)


func _draw_front() -> void:
	Pixel.plate(self, TALK, Holo.GLASS, Holo.DIM, Holo.INK)
	_write(TALK.position.x + 8, TALK.position.y + 7, speaker, Holo.ORANGE)
	for i in lines.size():
		_write(TALK.position.x + 8, TALK.position.y + 22 + i * 14, lines[i], Holo.CREAM)
	for i in BUTTONS.size():
		_button(button_rect(i), BUTTONS[i], true)


func _draw_market() -> void:
	var away := Economy.other(here())
	var old := economy.age(away)
	_write(82, 483, "HERE", Holo.BLUE)
	var there: String = Economy.PORT_SHORT[away] + ("" if old < 1 else " %dM" % old)
	_write(114, 483, there, Holo.BLUE)
	_write(186, 483, "HELD", Holo.BLUE)
	for i in Economy.GOODS.size():
		var y := buy_rect(i).position.y + 7
		var theirs: int = economy.seen[away]["prices"][i] if economy.seen.has(away) else 0
		var mine := economy.price(here(), i)
		_write(22, y, Economy.GOODS[i][0], Holo.RED if i == 5 else Holo.CREAM)
		_write(82, y, str(mine), Holo.LIGHT)
		_write(124, y, str(theirs) if theirs > 0 else "?", Holo.GREEN if theirs > mine * 1.15 else Holo.BLUE)
		_write(192, y, str(economy.cargo[i]), Holo.ORANGE if economy.cargo[i] > 0 else Holo.DIM)
		_button(buy_rect(i), "BUY", economy.used() < economy.hold() and economy.credits >= mine)
		_button(sell_rect(i), "SELL %d" % economy.sell_price(here(), i), economy.cargo[i] > 0)
	_write(22, 638, "HOLD %d/%d   %d AT A TAP" % [economy.used(), economy.hold(), Economy.LOT], Holo.ORANGE)
	_write(22, 652, note if note != "" else "STIMS: ILLEGAL AT %s." % Economy.PORT_SHORT.kestrel, Holo.CYAN)


func _draw_jobs() -> void:
	for slot in Economy.BOARD_SIZE:
		var job: Economy.Job = economy.boards[here()][slot]
		var r := Rect2(20, 482 + slot * 38, 320, 36)
		Pixel.plate(self, r, Holo.GLASS, Holo.DIM, Holo.INK)
		if job.kind == "":
			_write(28, r.position.y + 14, "NOTHING POSTED YET", Holo.DIM)
			continue
		_write(28, r.position.y + 7, job.title(), Holo.CREAM)
		var pay := "PAYS %d CR" % job.pay
		if job.kind == "RUSH":
			pay += "  IN %dS" % roundi(job.left)
		_write(28, r.position.y + 21, pay, Holo.GREEN)
		_button(take_rect(slot), "TAKE", economy.jobs.size() < Economy.MAX_JOBS and economy.used() + job.space() <= economy.hold())
	_write(22, 600, "YOUR JOBS %d/%d   HOLD %d/%d" % [economy.jobs.size(), Economy.MAX_JOBS, economy.used(), economy.hold()], Holo.ORANGE)
	for i in economy.jobs.size():
		var job: Economy.Job = economy.jobs[i]
		var extra := "  %dS" % ceili(job.left) if job.kind == "RUSH" else ""
		_write(22, 614 + i * 12, job.title() + extra, Holo.CYAN)
	_write(22, 654, note, Holo.CYAN)


func _draw_ship() -> void:
	for i in Economy.UPGRADES.size():
		var part: String = Economy.UPGRADES[i]
		var level: int = economy.levels[part]
		var y := upgrade_rect(i).position.y + 10
		_write(22, y, PART_NAMES[part], Holo.CREAM)
		var effect := ""
		match part:
			"HOLD":
				effect = "%d UNITS" % Economy.HOLD_SIZE[level]
			"GUNS":
				effect = "+%d%%" % roundi(Economy.GUN_POWER[level] * 100 - 100)
			"SHIELDS":
				effect = "+%d%%" % roundi(Economy.SHIELD_POWER[level] * 100 - 100)
			"ENGINE":
				effect = "+%d%%" % roundi(Economy.ENGINE_POWER[level] * 100 - 100)
		_write(110, y, effect, Holo.LIGHT)
		var price := economy.cost(part)
		_button(upgrade_rect(i), "BUY %d" % price if price > 0 else "DONE", price > 0 and economy.credits >= price)
	_write(22, 612, "HULL %d%%   SHIELD %d%%   MISSILES %d/%d" % [ceili(combat.hull), ceili(combat.shield), combat.ammo, Combat.MISSILES], Holo.ORANGE)
	var names := []
	for i in Law.SHORT.size():
		names.append("%s %+d" % [Law.SHORT[i], roundi(economy.law.standing[i])])
	_write(22, 626, "  ".join(names.slice(0, 3)), Holo.BLUE)
	_write(22, 640, "  ".join(names.slice(3)), Holo.BLUE)
	_button(RESTART_HIT, "SURE?" if _sure else "START OVER", true)
	_write(22, 654, note, Holo.CYAN)
