## The station menu, shown over the console while parked. You stay in the cockpit,
## and the hangar carries on outside the window.
class_name StationMenu
extends Control

signal launch_pressed
signal restart_pressed
signal changed
signal build_asked(system: int)      ## where to put a station of your own
signal modules_asked(system: int)                  ## something was bought, sold or taken: worth saving
signal orders_asked(ship: int)       ## a ship has just been given a captain
signal accepted(job: Economy.Job)
signal gps_asked(job: Economy.Job)
signal star_asked(system: int)   ## a headline was tapped: show where it happened
signal ship_gps_asked(system: int, place: String)

## In the cockpit picture's own 360x780 pixels.
const PANEL := Rect2(14, 456, 332, 262)
const TALK := Rect2(20, 482, 320, 66)
const BUTTONS := ["MECHANIC", "DOCK CHIEF", "MARKET", "JOB BOARD", "BAR", "YOUR SHIP", "SHIPYARD", "GALAXY NEWS"]
const LAUNCH_HIT := Rect2(90, 668, 180, 42)     ## also BACK on the inner pages
const RESTART_HIT := Rect2(236, 640, 100, 20)
## The job board needs more room than the rest.
const TALL := Rect2(14, 250, 332, 468)
const FRONT := Rect2(14, 422, 332, 296)
const NEWS_LINE := 11.0
const LIST := Rect2(20, 286, 320, 372)
const ROW := 34.0
const HEADING := 18.0
const SHIPS_HIT := Rect2(20, 448, 156, 26)    ## on YOUR SHIP, the way to the others
const RANKS_HIT := Rect2(184, 448, 156, 26)   ## and to your titles and their gear
const NO_HIT := Rect2(20, 624, 156, 36)      ## DECLINE, or SET GPS
const YES_HIT := Rect2(184, 624, 156, 36)    ## ACCEPT, or COMPLETE
const DRAG := 8.0               ## a finger that moves further than this is scrolling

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
var board: Callable              ## changes ship: (id) -> "" or why not
var yards := ShipyardPage.new(self)
var sound: Sound
var docking: Docking
var economy: Economy
var atlas: Atlas
var history: History
var side_name: Callable          ## what a power is called in a word
var fresh := {}                 ## headlines that were new when the news page opened
var _news_rows: Array = []      ## the news page laid out, kept until something changes
var map_open := false          ## the star map is over the menu
var page := ""                  ## "", "MARKET", "JOB BOARD" or "YOUR SHIP"
var speaker := ""
var lines: Array = []
var note := ""                  ## one line at the foot of an inner page
var _chief_line := 0
var _sure := false              ## START OVER has been tapped once
var viewing: Economy.Job        ## the job whose details are up, or null for the list
var scroll := 0.0
var _reward: Array = []         ## what the last job handed in gave
var _list := Control.new()      ## the scrolling part, which clips what runs off it
var _down: Variant              ## where a finger came down on the list, or null
var _from := 0.0                ## the scroll when it did
var _dragged := false
var _time := 0.0
var _name_box: LineEdit


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.clip_contents = true
	_list.visible = false
	_list.draw.connect(_draw_list)
	add_child(_list)


static func button_rect(i: int) -> Rect2:
	@warning_ignore("integer_division")
	var y := 522 + (i / 2) * 36
	return Rect2(20 + (i % 2) * 164, y, 156, 30)


static func buy_rect(good: int) -> Rect2:
	return Rect2(218, 328 + Economy.SHOWN.find(good) * 24, 56, 21)


static func sell_rect(good: int) -> Rect2:
	return Rect2(280, 328 + Economy.SHOWN.find(good) * 24, 56, 21)


static func loot_rect(i: int) -> Rect2:
	return Rect2(268, 268 + i * 15, 68, 14)


## The job list, top to bottom: {"heading"} or {"job", "slot"}. Slot -1 is one of yours.
func job_rows() -> Array:
	var rows: Array = []
	if not economy.jobs.is_empty():
		rows.append({"heading": "YOUR JOBS (%d)" % economy.jobs.size()})
		for job in economy.jobs:
			rows.append({"job": job, "slot": -1})
	if not economy.contracts.is_empty():
		rows.append({"heading": "WAR CONTRACTS"})
		for job in economy.contracts:
			rows.append({"job": job, "slot": -2})
	var board: Array = economy.boards[here()]
	for type: Array in Economy.TYPES:
		var under: Array = []
		for slot in board.size():
			if (type[1] as Array).has(board[slot].kind):
				under.append({"job": board[slot], "slot": slot})
		if not under.is_empty():
			rows.append({"heading": type[0]})
			rows.append_array(under)
	return rows


func _tall(row: Dictionary) -> float:
	return yards.height(row) if yards.scrolls() else _height(row)


static func _height(row: Dictionary) -> float:
	if row.has("item"):
		return (row.lines.size() + 1) * NEWS_LINE + 10.0
	return HEADING if row.has("heading") else NEWS_LINE + 2.0 if row.has("war") else ROW


## The news page, top to bottom: the wars you have heard of, then the headlines.
## {"heading"}, {"war"} or {"item", "lines", "when"}.
func news_rows() -> Array:
	if not _news_rows.is_empty():
		return _news_rows
	var rows := _news_rows
	var alliance := history.tharn.alliance
	if alliance.stage != Alliance.NONE:
		rows.append({"heading": "ALLIANCE: " + ("ONE FLEET" if alliance.stage == Alliance.JOINT else "NEWS AND RELIEF")})
		for power: int in alliance.members:
			rows.append({"war": history.power_name(power), "colour": history.colour(power)})
	var pairs := history.war_pairs()
	if not pairs.is_empty():
		rows.append({"heading": "AT WAR"})
		for pair: Array in pairs:
			for line: String in _wrap("%s - %s" % [history.power_name(pair[0]), history.power_name(pair[1])], 50):
				rows.append({"war": line, "colour": history.colour(pair[0])})
	# Those there is word of: arrived, or set out.
	var massing := history.massing(economy.clock).filter(func(f: Dictionary) -> bool:
		var fleet := history.campaign.fleet(f.id)
		return fleet.called)
	var here_now: int = economy.system if atlas.settled(economy.system) else economy.last_settled
	massing = massing.filter(func(f: Dictionary) -> bool: return history.hops(here_now, f.star) <= 12)
	massing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return history.hops(here_now, a.star) < history.hops(here_now, b.star))
	if not massing.is_empty():
		rows.append({"heading": "FLEETS MASSING"})
		for f: Dictionary in massing.slice(0, 5):
			var far := history.hops(here_now, f.star)
			var line := "%s: %s ON %s, %s" % [atlas.star(f.star).title().to_upper(), side_name.call(f.att), side_name.call(f.def),
				"HERE" if far == 0 else "%d GATE%s" % [far, "" if far == 1 else "S"]]
			if not f.landed:
				line += ", IN %d MIN" % maxi(roundi(f.left / 60.0), 1)
			rows.append({"war": line, "at": f.star, "colour": history.colour(f.att)})
	rows.append({"heading": "NEWS"})
	if history.news.is_empty():
		rows.append({"war": "NOTHING HAS REACHED US YET.", "colour": Holo.BLUE})
	for item: Dictionary in history.news:
		var ago := maxf(history.now(economy.clock) - float(item.date), 0.0)
		var away := history.hops(economy.system if atlas.settled(economy.system) else economy.last_settled, item.at)
		# Galaxy time: a month is thirty days.
		var days := int(ago * 30.0)
		var when := "TODAY"
		if days >= 720:
			when = "%d YEARS AGO" % (days / 360)
		elif days >= 30:
			when = "%d MONTH%s AGO" % [days / 30, "" if days < 60 else "S"]
		elif days >= 1:
			when = "%d DAY%s AGO" % [days, "" if days == 1 else "S"]
		when += ", HERE" if away == 0 else ", %d GATE%s AWAY" % [away, "" if away == 1 else "S"]
		rows.append({"item": item, "lines": _wrap(item.text, 50), "when": when})
	return rows


## Something new has been heard: lay the news out again.
func news_changed() -> void:
	_news_rows = []
	queue_redraw()


func _rows() -> Array:
	if yards.scrolls():
		return yards.rows()
	return news_rows() if page == "GALAXY NEWS" else job_rows()


func _longest_scroll() -> float:
	var total := 0.0
	for row: Dictionary in _rows():
		total += _tall(row)
	return maxf(total - LIST.size.y, 0.0)


## Where a row is on the panel just now, in art pixels.
func row_rect(i: int) -> Rect2:
	var rows := _rows()
	var y := LIST.position.y - scroll
	for n in i:
		y += _tall(rows[n])
	return Rect2(LIST.position.x, y, LIST.size.x, _tall(rows[i]))


## Scrolls a job into view and returns where it is, or an empty box if it is not listed.
func show_job(job: Economy.Job) -> Rect2:
	var rows := job_rows()
	for i in rows.size():
		if rows[i].get("job") == job:
			var r := row_rect(i)
			scroll = clampf(scroll + maxf(r.end.y - LIST.end.y, 0.0) - maxf(LIST.position.y - r.position.y, 0.0),
				0.0, _longest_scroll())
			queue_redraw()
			return row_rect(i)
	return Rect2()


static func upgrade_rect(i: int) -> Rect2:
	return Rect2(236, 482 + i * 30, 100, 26)


func here() -> String:
	return economy.port


## The sizes of ship sold where you are: small and medium ones at wharfs, large and
## capital ones at shipyards, and all of them at the big hubs.
func ship_sizes() -> Array:
	var sizes := Shipyard.Size
	if here() == "kestrel_wharf":
		return [sizes.SMALL, sizes.MEDIUM]
	if here() == "kestrel_yard":
		return [sizes.LARGE, sizes.CAPITAL]
	if StarSystem.hangar(here()):
		for port: Dictionary in atlas.ports(economy.system):
			if port.id == here() and port.hub:
				return [sizes.SMALL, sizes.MEDIUM, sizes.LARGE, sizes.CAPITAL]
	return []


func has_shipyard() -> bool:
	return not ship_sizes().is_empty()


## A city talks like a station, though you set down in it as at an outpost.
func _manner() -> String:
	return "kestrel" if here() == "picket_city" else Economy.kind(here())


## Word of a new title reaches the dock chief.
func promoted(title: String) -> void:
	_say(PEOPLE[_manner()]["chief"], ["WORD GETS ROUND. YOU ARE", "NOW RANKED %s." % title, "SEE YOUR SHIP, RANKS."])
	queue_redraw()


static func gear_rect(i: int) -> Rect2:
	return Rect2(236, 330 + i * 86, 100, 24)


func _press_ranks(art: Vector2) -> void:
	for i in Ranks.TRACKS.size():
		if gear_rect(i).grow(3).has_point(art):
			var track: String = Ranks.TRACKS[i]
			var no := economy.buy_gear(track)
			note = no if no != "" else "%s FITTED." % Ranks.GEAR[track].name
			sound.play("deny" if no != "" else "repair")
			if no == "":
				changed.emit()


func _draw_ranks() -> void:
	for i in Ranks.TRACKS.size():
		var track: String = Ranks.TRACKS[i]
		var points: int = economy.career[track]
		var at := economy.rank(track)
		var y := 276.0 + i * 86
		_write(22, y, Ranks.NAMES[track], Holo.BLUE)
		Pixel.text(self, Vector2(22, y + 12), Ranks.TITLES[track][at], 2, Holo.LIGHT)
		var full := 1.0
		if at + 1 < Ranks.TITLES[track].size():
			var from: int = Ranks.NEEDS[track][at]
			var to: int = Ranks.NEEDS[track][at + 1]
			full = clampf(float(points - from) / (to - from), 0.0, 1.0)
			var next := "NEXT: %s" % Ranks.TITLES[track][at + 1]
			_write(336 - Pixel.width(next, 1), y + 16, next, Holo.BLUE)
		draw_rect(Rect2(22, y + 31, 314, 5), Color(Holo.GREEN, 0.18))
		draw_rect(Rect2(22, y + 31, roundf(314 * full), 5), Holo.GREEN)
		var item: Dictionary = Ranks.GEAR[track]
		_write(22, y + 44, item.name, Holo.CREAM if at >= Ranks.GEAR_RANK else Holo.DIM)
		_write(22, y + 58, item.says, Holo.BLUE)
		if economy.gear.has(track):
			_write(gear_rect(i).position.x + 24, y + 62, "FITTED", Holo.GREEN)
		elif at >= Ranks.GEAR_RANK:
			_button(gear_rect(i), "BUY %d" % item.price, economy.credits >= item.price)
		else:
			var need: String = Ranks.TITLES[track][Ranks.GEAR_RANK]
			_write(336 - Pixel.width(need, 1), y + 44, need, Holo.ORANGE)
	_write(22, 632, note, Holo.CYAN)


## The name that goes on the charts beside what you found first, typed on the
## phone's own keyboard.
func ask_name() -> void:
	if _name_box == null:
		_name_box = LineEdit.new()
		_name_box.max_length = 12
		_name_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_box.placeholder_text = "NAME FOR THE CHARTS"
		_name_box.text_submitted.connect(set_pilot)
		_name_box.focus_exited.connect(func() -> void: set_pilot(_name_box.text))
		add_child(_name_box)
	_name_box.position = to_canvas(Vector2(70, 250))
	_name_box.size = Vector2(220, 30) * art_scale()
	_name_box.add_theme_font_size_override("font_size", roundi(16 * art_scale()))
	_name_box.text = economy.pilot
	_name_box.visible = true
	_name_box.grab_focus()


## Takes a typed name, keeping what the charts can print. The charts you already
## signed take the new one.
func set_pilot(text: String) -> void:
	var name := ""
	for letter in text.to_upper():
		if "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -'.".contains(letter):
			name += letter
	name = name.strip_edges()
	if name != "":
		economy.pilot = name
		for id: int in economy.firsts:
			economy.firsts[id] = name
		note = "CHARTS SIGNED %s" % name
		changed.emit()
	if _name_box != null and _name_box.visible:
		_name_box.visible = false
		_name_box.release_focus()
	queue_redraw()


func open(news: Array = []) -> void:
	visible = true
	page = ""
	note = ""
	viewing = null
	_down = null
	_list.visible = false
	_time = 0.0
	var who: Dictionary = PEOPLE[_manner()]
	var latest: Array = economy.trade.news
	if not news.is_empty():
		_say(who["chief"], news.slice(0, 3))
	elif economy.jobs.any(economy.can_complete):
		_say(who["chief"], ["YOUR JOB CAN BE HANDED IN."])
	elif not economy.data.is_empty():
		_say(who["chief"], ["SURVEY DATA ABOARD? THE", "MARKET WILL BUY IT."])
	elif combat.hull < 100.0 or combat.ammo < Combat.MISSILES:
		_say(who["mechanic"], ["YOU BROUGHT HER BACK WITH", "HOLES."])
	elif docking.system.sites.has("front"):
		_say(who["chief"], ["THIS SYSTEM IS AT WAR.", "THE FIGHTING IS OUT THERE NOW."])
	elif _manner() == "picket":
		_say(who["chief"], ["WELCOME TO %s." % Economy.PORT_NAMES[here()], "NOT MUCH, BUT THE ORE'S CHEAP."])
	elif not latest.is_empty():
		_say(who["chief"], ["NEWS FROM THE RUN:"] + _wrap(latest[-1]))
	else:
		_say(who["chief"], ["WELCOME TO %s." % Economy.PORT_NAMES[here()]])
	queue_redraw()


func close() -> void:
	if _name_box != null and _name_box.visible:
		set_pilot(_name_box.text)
	visible = false


func tick(delta: float) -> void:
	_time += delta
	modulate.a = clampf(_time / 0.3, 0.0, 1.0)
	queue_redraw()


## Keeps the list's own window over its place on the panel.
func _process(_delta: float) -> void:
	_list.visible = visible and (page == "JOB BOARD" and viewing == null or page == "GALAXY NEWS" or yards.scrolls()) and economy != null
	if not _list.visible or map_open:
		return
	_list.position = to_canvas(LIST.position)
	_list.size = LIST.size * art_scale()
	scroll = clampf(scroll, 0.0, _longest_scroll())
	_list.queue_redraw()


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
		elif yards.back():
			sound.play("click")
			note = ""
			queue_redraw()
		elif page == "YOUR SHIPS" or page == "RANKS":
			sound.play("click")
			page = "YOUR SHIP"
			note = ""
			queue_redraw()
		elif viewing != null:
			sound.play("click")
			viewing = null
			note = ""
			queue_redraw()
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
		"RANKS":
			_press_ranks(art)
		"GALAXY NEWS", "YOUR SHIPS":
			if LIST.has_point(art):
				_touch_list(art)
		"SHIPYARD":
			if not yards.scrolls():
				yards.press(art)
			elif LIST.has_point(art):
				_touch_list(art)
	queue_redraw()


## Rows above the goods: the survey data, then rare finds.
func _loot_row() -> int:
	return 0 if economy.data.is_empty() and economy.firsts.is_empty() else 1


static func name_rect() -> Rect2:
	return Rect2(190, 268, 74, 14)


func _press_market(art: Vector2) -> void:
	if _loot_row() == 1:
		if not economy.data.is_empty() and loot_rect(0).grow(1).has_point(art):
			note = "SOLD SURVEY DATA FOR %d CR" % economy.sell_data()
			if not economy.firsts.is_empty() and economy.pilot == "":
				ask_name()
			sound.play("click")
			changed.emit()
			return
		if not economy.firsts.is_empty() and name_rect().grow(1).has_point(art):
			sound.play("click")
			ask_name()
			return
	var from := _loot_row()
	for i in mini(economy.loot.size(), 3 - from):
		if loot_rect(i + from).grow(1).has_point(art):
			var thing: String = economy.loot[i]
			note = "SOLD %s FOR %d CR" % [thing, economy.sell_loot(i)]
			if thing == Tharn.SURVIVOR:
				note = "THEY ARE SAFE. +%d CR" % Tharn.SURVIVOR_PAY
			if thing == Tharn.RELIC and history != null:
				# They follow it.
				history.tharn.relic_at = economy.system
			sound.play("click")
			changed.emit()
			return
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


## On the job page a touch is only a tap if the finger comes up where it went down.
func _press_jobs(art: Vector2) -> void:
	if viewing == null:
		if LIST.has_point(art):
			_touch_list(art)
		return
	var mine := economy.jobs.has(viewing)
	var slot: int = economy.boards[here()].find(viewing)
	if NO_HIT.grow(3).has_point(art):
		sound.play("click")
		if mine:
			gps_asked.emit(viewing)
			note = "GPS SET."
			changed.emit()
		else:
			viewing = null
			note = ""
	elif YES_HIT.grow(3).has_point(art):
		if mine:
			var news := economy.complete(viewing)
			if news.is_empty():
				note = _why_not(viewing)
				sound.play("deny")
				return
			if viewing.kind == "ENVOY":
				for e: Dictionary in history.tharn.alliance.broker(economy.clock, viewing.band):
					news.append(e.text)
			viewing = null
			note = ""
			_reward = news
			sound.play("cleared")
			Input.vibrate_handheld(120)
		elif Economy.war_job(viewing) or viewing.kind == "ENVOY":
			var no := economy.enlist(viewing)
			if no != "":
				note = no
				sound.play("deny")
				return
			accepted.emit(viewing)
			viewing = null
			note = "SIGNED UP. GPS SET."
			sound.play("click")
		elif slot < 0:
			note = "SOMEONE ELSE TOOK IT."
			sound.play("deny")
			return
		else:
			var no := economy.take(slot)
			if no != "":
				note = no
				sound.play("deny")
				return
			accepted.emit(viewing)
			viewing = null
			note = "TAKEN. GPS SET."
			sound.play("click")
		changed.emit()


func _touch_list(art: Vector2) -> void:
	_down = art
	_from = scroll
	_dragged = false


func drag(at: Vector2) -> void:
	if _down == null:
		return
	var art := (at - art_origin()) / art_scale()
	_dragged = _dragged or art.distance_to(_down) > DRAG
	if _dragged:
		scroll = clampf(_from + (_down as Vector2).y - art.y, 0.0, _longest_scroll())
		queue_redraw()


func release(at: Vector2) -> void:
	if _down == null:
		return
	drag(at)
	var art: Vector2 = _down
	_down = null
	if _dragged or page != "JOB BOARD" and page != "GALAXY NEWS" and not yards.scrolls():
		return
	var rows := _rows()
	if yards.scrolls():
		for i in rows.size():
			if row_rect(i).has_point(art) and LIST.has_point(art):
				yards.tap_row(rows[i], row_rect(i), art)
				queue_redraw()
				return
		return
	for i in rows.size():
		if rows[i].has("item") and row_rect(i).has_point(art):
			sound.play("click")
			star_asked.emit(rows[i].item.at)
			return
		if rows[i].has("at") and row_rect(i).has_point(art):
			sound.play("click")
			star_asked.emit(rows[i].at)
			return
		if rows[i].has("job") and row_rect(i).has_point(art):
			viewing = rows[i].job
			note = ""
			_reward = []
			sound.play("click")
			queue_redraw()
			return


func _why_not(job: Economy.Job) -> String:
	if Economy.war_job(job):
		return "THE FLEET PAYS ON THE SPOT, ONCE IT IS DONE."
	if economy.can_complete(job) and not economy.room_for(job):
		return "MAKE ROOM IN THE HOLD FOR %s." % job.extra()
	if not job.done and not job.courier():
		return "THE GOAL IS NOT MET YET."
	if job.pay_system() != economy.system:
		return "HAND IN AT %s, IN ITS SYSTEM." % _turn_in_name(job)
	return "HAND IN AT %s." % _turn_in_name(job)


func _turn_in_name(job: Economy.Job) -> String:
	if job.courier():
		return job.place
	if job.pay_system() == economy.system and Economy.PORT_SHORT.has(job.from):
		return Economy.PORT_SHORT[job.from]
	return "THE STATION THAT ASKED"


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
	if RANKS_HIT.grow(2).has_point(art):
		sound.play("click")
		page = "RANKS"
		note = ""
		return
	if SHIPS_HIT.grow(2).has_point(art):
		sound.play("click")
		page = "YOUR SHIPS"
		yards.open()
		note = ""
		scroll = 0.0
		return
	if economy.yard.own.hull >= 0:
		return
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
	var who: Dictionary = PEOPLE[_manner()]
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
			var talk: Array = PICKET_LINES if _manner() == "picket" else CHIEF_LINES
			var hurt: float = economy.market.damage(economy.system, here())
			if hurt > 0.0 and _chief_line % 2 == 0:
				_say(who["chief"], ["THE FIGHTING WRECKED US. THE", "WORKS ARE DOWN. REBUILT %d%%." % roundi((1.0 - hurt) * 100.0),
					"HULL PARTS WOULD SPEED IT."])
				_chief_line += 1
				return
			# A shipyard waiting for goods is worth knowing about: bring them some.
			var short: int = economy.market.yard_short(economy.system)
			if short >= 0 and _chief_line % 3 == 0 and economy.market.yard(economy.system).id == here():
				_say(who["chief"], ["OUR YARD HAS A WARSHIP ON", "THE SLIPS AND NOT ENOUGH", "%s TO FINISH IT." % Economy.GOODS[short][0]])
				_chief_line += 1
				return
			# Every other time, word of a real ship on its way in or out.
			var ship: Market.Ship = economy.market.gossip(economy.system, here(), _chief_line / 2) if _chief_line % 2 == 0 else null
			if ship == null:
				_say(who["chief"], talk[_chief_line / 2 % talk.size()])
			else:
				var into := ship.dest == economy.system and ship.port == here()
				_say(who["chief"], ["%s IS %s" % [ship.name, "DUE IN" if into else "ON ITS WAY OUT"],
					"WITH %d %s" % [ship.load, Economy.GOODS[ship.good][0]],
					"FOR US." if into else "FOR %s." % (Economy.place_name(ship.port) if ship.dest == economy.system else atlas.star(ship.dest).title().to_upper())])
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
		"SHIPYARD" when not has_shipyard():
			sound.play("deny")
			_say(who["chief"], ["WE SELL NO SHIPS HERE. TRY", "A HUB, A WHARF OR A", "SHIPYARD."])
		_:
			sound.play("click")
			page = what
			yards.open()
			note = ""
			_sure = false
			viewing = null
			scroll = 0.0
			_reward = []
			if what == "GALAXY NEWS":
				fresh = {}
				for item: Dictionary in history.news:
					if item.new:
						fresh[item] = true
				history.read_all()
				news_changed()
				changed.emit()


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
	if event is InputEventScreenTouch:
		if event.pressed:
			press(make_input_local(event).position)
		else:
			release(make_input_local(event).position)
	elif event is InputEventScreenDrag:
		drag(make_input_local(event).position)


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
	var panel := FRONT if page == "" else PANEL
	if page == "JOB BOARD" or page == "GALAXY NEWS" or page == "MARKET" or page == "RANKS":
		panel = TALL
	elif page == "SHIPYARD" or page == "YOUR SHIPS":
		panel = yards.panel()
	elif page == "YOUR SHIP":
		panel = Rect2(14, 424, 332, 294)
	Pixel.plate(self, panel, Color(Holo.INK, 0.94), Holo.BLUE, Holo.DIM)
	var title: String = Economy.PORT_NAMES[here()] if page == "" else page
	_write(panel.position.x + 8, panel.position.y + 9, title, Holo.LIGHT)
	var right := "%d CR" % economy.credits
	if page == "" and StarSystem.hangar(here()):
		right = "PAD %02d   %s" % [docking.pad + 1, right]
	_write(panel.end.x - 8 - Pixel.width(right, 1), panel.position.y + 9, right, Holo.ORANGE)

	match page:
		"":
			_draw_front()
		"MARKET":
			_draw_market()
		"JOB BOARD":
			_draw_jobs()
		"YOUR SHIP":
			_draw_ship()
		"RANKS":
			_draw_ranks()
		"SHIPYARD", "YOUR SHIPS":
			yards.draw()

	Pixel.plate(self, LAUNCH_HIT, Color("#b8551a"), Color("#ffb340"), Color("#5a2408"))
	Pixel.centred(self, LAUNCH_HIT.get_center(), "LAUNCH" if page == "" else "DONE" if page == "SHIPYARD" and yards.view == "slot" else "BACK", 3, Holo.CREAM)

	var top := Vector2(180, maxf(-art_origin().y / s, 0.0) + 56)
	var cry := economy.trade.mayday()
	if cry != null:
		var at := top + Vector2(0, 22)
		Pixel.plate(self, Rect2(at - Vector2(100, 9), Vector2(200, 18)), Color(Holo.GLASS, 0.85), Holo.RED, Holo.INK)
		Pixel.centred(self, at, "MAYDAY: %s  %dS" % [cry.name, ceili(cry.wait)], 1, Holo.RED)


func _draw_front() -> void:
	var talk := Rect2(TALK.position.x, FRONT.position.y + 26, TALK.size.x, TALK.size.y)
	Pixel.plate(self, talk, Holo.GLASS, Holo.DIM, Holo.INK)
	_write(talk.position.x + 8, talk.position.y + 7, speaker, Holo.ORANGE)
	for i in lines.size():
		_write(talk.position.x + 8, talk.position.y + 22 + i * 14, lines[i], Holo.CREAM)
	for i in BUTTONS.size():
		var text: String = BUTTONS[i]
		if text == "JOB BOARD" and economy.jobs.any(economy.can_complete):
			Pixel.plate(self, button_rect(i), Holo.GLASS, Holo.ORANGE, Holo.INK)
			Pixel.centred(self, button_rect(i).get_center(), "JOB BOARD !", 1, Holo.ORANGE)
		elif text == "GALAXY NEWS" and history.unread() > 0:
			Pixel.plate(self, button_rect(i), Holo.GLASS, Holo.ORANGE, Holo.INK)
			Pixel.centred(self, button_rect(i).get_center(), "GALAXY NEWS  %d NEW" % history.unread(), 1, Holo.ORANGE)
		else:
			_button(button_rect(i), text, text != "SHIPYARD" or has_shipyard())


func _draw_market() -> void:
	var from := _loot_row()
	if from == 1:
		var r := loot_rect(0)
		if economy.data.is_empty():
			_write(22, r.position.y + 4, "NO SURVEY DATA", Holo.DIM)
		else:
			_write(22, r.position.y + 4, "SURVEY DATA %d CR" % economy.data_value(), Holo.CYAN)
			_button(r, "SELL", true)
		if not economy.firsts.is_empty():
			_button(name_rect(), "NAME", true)
	for i in mini(economy.loot.size(), 3 - from):
		var r := loot_rect(i + from)
		_write(22, r.position.y + 4, "RARE: %s" % economy.loot[i], Holo.ORANGE)
		_write(196, r.position.y + 4, "%d CR" % Economy.loot_price(economy.loot[i]), Holo.GREEN)
		_button(r, "SELL", true)
	var away := Economy.other(here())
	var old := economy.age(away)
	_write(100, 314, "HERE", Holo.BLUE)
	var there: String = Economy.PORT_SHORT[away] + ("" if old < 1 else " %dM" % old)
	_write(132, 314, there, Holo.BLUE)
	_write(196, 314, "HELD", Holo.BLUE)
	var works := economy.market.place(economy.system, here())
	for i in Economy.GOODS.size():
		var y := buy_rect(i).position.y + 8
		var theirs: int = economy.seen[away]["prices"][i] if economy.seen.has(away) else 0
		var mine := economy.price(here(), i)
		var colour := Holo.LIGHT
		if works != null and works.make[i] > 0.0:
			colour = Holo.GREEN
		elif works != null and works.want[i] < Economy.USUAL * 0.95:
			colour = Holo.ORANGE
		_write(22, y, Economy.GOODS[i][0], Holo.RED if i == Economy.STIMS else Holo.CREAM)
		_write(100, y, str(mine), colour)
		_write(140, y, str(theirs) if theirs > 0 else "?", Holo.GREEN if theirs > mine * 1.15 else Holo.BLUE)
		_write(198, y, str(economy.cargo[i]), Holo.ORANGE if economy.cargo[i] > 0 else Holo.DIM)
		_button(buy_rect(i), "BUY", economy.used() < economy.hold() and economy.credits >= mine and economy.stock[here()][i] >= 1.0)
		_button(sell_rect(i), "SELL %d" % economy.sell_price(here(), i), economy.cargo[i] > 0)
	_write(22, 624, "HOLD %d/%d" % [economy.used(), economy.hold()], Holo.ORANGE)
	_write(22, 644, note, Holo.CYAN)


func _draw_jobs() -> void:
	if viewing != null:
		_draw_job()
		return
	# Two lines above the list: what a job just gave, or how much room there is.
	if _reward.is_empty():
		_write(22, 270, note if note != "" else "HOLD %d/%d" % [economy.used(), economy.hold()], Holo.CYAN)
		return
	_write(22, 265, "  ".join(_reward.slice(0, 1)), Holo.GREEN)
	_write(22, 276, "  ".join(_reward.slice(1)), Holo.ORANGE)


## The rows of the list, drawn inside the window that clips them.
func _draw_list() -> void:
	var s := art_scale()
	_list.draw_set_transform(-LIST.position * s, 0.0, Vector2(s, s))
	var rows := _rows()
	for i in rows.size():
		var r := row_rect(i)
		if r.end.y < LIST.position.y or r.position.y > LIST.end.y:
			continue
		if yards.scrolls():
			yards.draw_row(_list, rows[i], r)
			continue
		if rows[i].has("war"):
			Pixel.text(_list, r.position + Vector2(7, 3), rows[i].war, 1, rows[i].colour)
			continue
		if rows[i].has("item"):
			var item: Dictionary = rows[i].item
			var plate := Rect2(r.position, Vector2(r.size.x - 6, r.size.y - 2))
			var new_one := fresh.has(item)
			Pixel.plate(_list, plate, Holo.GLASS, Holo.ORANGE if new_one else Holo.DIM, Holo.INK)
			var y := plate.position.y + 5
			for line: String in rows[i].lines:
				Pixel.text(_list, Vector2(plate.position.x + 6, y), line, 1, Holo.LIGHT if item.weight >= 2 else Holo.CREAM)
				y += NEWS_LINE
			Pixel.text(_list, Vector2(plate.position.x + 6, y), rows[i].when, 1, Holo.BLUE)
			continue
		if rows[i].has("buy"):
			var box := Rect2(r.position, Vector2(r.size.x - 6, r.size.y - 3))
			var can: bool = economy.credits >= rows[i].price
			Pixel.plate(_list, box, Holo.GLASS, Holo.CYAN if can else Holo.DIM, Holo.INK)
			Pixel.text(_list, box.position + Vector2(7, 7), rows[i].text, 1, Holo.CREAM)
			var price := "%d CR" % rows[i].price
			Pixel.text(_list, Vector2(box.end.x - 7 - Pixel.width(price, 1), box.position.y + 7), price, 1, Holo.GREEN if can else Holo.DIM)
			continue
		if rows[i].has("heading"):
			Pixel.text(_list, Vector2(r.position.x + 2, r.position.y + 7), rows[i].heading, 1, Holo.ORANGE)
			_list.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x - 6, 1), Holo.DIM)
			continue
		var job: Economy.Job = rows[i].job
		var mine: bool = rows[i].slot == -1
		var ready := mine and economy.can_complete(job)
		var box := Rect2(r.position, Vector2(r.size.x - 6, r.size.y - 2))
		Pixel.plate(_list, box, Holo.GLASS, Holo.GREEN if ready else Holo.CYAN if mine else Holo.DIM, Holo.INK)
		Pixel.text(_list, box.position + Vector2(7, 6), job.title(), 1, Holo.CREAM)
		var line := "PAYS %d CR" % job.pay
		if job.kind == "RUSH" and not job.done:
			line += "  IN %dS" % ceili(job.left)
		Pixel.text(_list, box.position + Vector2(7, 19), line, 1, Holo.GREEN)
		if job.bonus != "":
			Pixel.text(_list, box.position + Vector2(7 + Pixel.width(line, 1) + 12, 19), "+ " + job.extra(), 1, Holo.ORANGE)
		if Economy.war_job(job) or job.where() != economy.system:
			var far := history.hops(economy.system, job.where())
			var where := "HERE" if far == 0 else "%d GATE%s" % [far, "" if far == 1 else "S"]
			# No gate runs out to the wild: say how far it is to jump.
			if job.kind == "CHART" and not job.done:
				where = "%d LY" % ceili(atlas.distance(economy.system, job.system))
			Pixel.text(_list, Vector2(box.end.x - 7 - Pixel.width(where, 1), box.position.y + 6), where, 1, Holo.ORANGE)
		var state := "READY!" if ready else "DONE" if job.done and not job.courier() else ">"
		if not mine and job.tier > 0:
			var need: String = Ranks.TITLES[Ranks.JOBS[job.kind]][job.tier]
			state = "NEEDS %s" % need if economy.locked(job) else "%s >" % need
		Pixel.text(_list, Vector2(box.end.x - 7 - Pixel.width(state, 1), box.position.y + 19), state, 1, Holo.GREEN if ready else Holo.BLUE)
	var longest := _longest_scroll()
	if longest > 0.0:
		var bar := LIST.size.y * LIST.size.y / (LIST.size.y + longest)
		_list.draw_rect(Rect2(LIST.end.x - 3, LIST.position.y, 3, LIST.size.y), Color(Holo.DIM, 0.35))
		_list.draw_rect(Rect2(LIST.end.x - 3, LIST.position.y + (LIST.size.y - bar) * scroll / longest, 3, bar), Holo.BLUE)


## What the job is, in words.
func _describe(job: Economy.Job) -> Array:
	var station := _turn_in_name(job)
	match job.kind:
		"HAUL", "RUSH":
			var goods: String = "GOODS" if job.good < 0 else Economy.GOODS[job.good][0]
			var there := station
			if job.system != economy.system:
				there = "%s IN %s" % [station, economy.market.atlas.star(job.system).title().to_upper()]
			var why := "%s IS SHORT OF %s." if job.kind == "HAUL" else "%s IS RUNNING OUT OF %s."
			return [why % [there, goods],
				"TAKE %d CRATES THERE%s AND COMPLETE THE JOB." % [job.size, "" if job.kind == "HAUL" else " IN TIME"]]
		"HUNT":
			var band: Pirates.Band = economy.market.pirates.bands.get(job.band)
			var who := "PIRATES" if band == null else "THE %sS" % band.name
			var where := "THIS SYSTEM" if job.system == economy.system else economy.market.atlas.star(job.system).title().to_upper()
			return ["%s ARE PREYING ON SHIPPING IN %s." % [who, where],
				"DESTROY THEM, THEN REPORT BACK TO %s." % station]
		"MINE":
			var where := "A BELT OR RING HERE" if job.system == economy.system else "A BELT OR RING IN %s" % job.place
			return ["THE WORKS WANT %s, AND PAY WELL FOR IT FRESH." % Economy.GOODS[job.good][0],
				"MINE %d %s YOURSELF, IN %s, THEN BRING IT TO %s." % [job.size, Economy.GOODS[job.good][0], where, station]]
		"CHART":
			return ["THE CARTOGRAPHERS WANT %s ON THE CHARTS." % job.place,
				"SCAN THE SYSTEM%s, THEN REPORT TO %s. THE DATA IS YOURS TO SELL." % ["" if job.tier == 0 else " AND ITS BEST WORLDS", station]]
		"SCAN":
			return ["SURVEYORS WANT FRESH READINGS OF %s." % job.target_name,
				"SCAN %s, THEN BRING THE DATA BACK TO %s." % [job.target_name, station]]
	match job.kind:
		"SHIPS":
			return ["%s IS AT WAR WITH %s AND PAYS FOR EVERY SHIP THEY LOSE." % [history.power_name(job.band).to_upper(), job.target_name],
				"DESTROY %d %s SHIPS, ANYWHERE. THE FLEET PAYS ON THE SPOT." % [Economy.SHIPS_WANTED, job.target_name]]
		"CONVOY":
			return ["%s WANTS ITS CONVOYS KEPT SAFE AND %s CONVOYS TAKEN." % [history.power_name(job.band).to_upper(), job.target_name],
				"FLY FOR THEM AND WIN %d CONVOY FIGHTS, ESCORTING OR RAIDING." % Economy.FIGHTS_WANTED]
		"STATION":
			return ["%s AND %s ARE FIGHTING OVER STATIONS." % [history.power_name(job.band).to_upper(), job.target_name],
				"FLY FOR THEM AND WIN %d FIGHTS AT A STATION, ATTACKING OR DEFENDING." % Economy.FIGHTS_WANTED]
	if job.kind == "ENVOY":
		return ["%s STILL STAND ASIDE WHILE THE THARN SPREAD. A PILOT OF NO FLEET MIGHT BE HEARD." % job.target_name,
			"CARRY THE APPEAL TO %s AND DOCK AT THEIR CAPITAL." % job.place]
	if job.kind == "WAR":
		return ["%s IS MASSING ITS FLEET AT %s AND WANTS EXPERIENCED PILOTS." % [job.target_name, job.place],
			"SET OUT FOR %s AND JOIN THE FIGHTING. THE FLEET PAYS ONCE THE SIEGE IS WON." % job.place]
	return ["A CARGO POD WAS LOST OVER %s. SOMEONE WANTS IT BACK." % job.target_name,
		"FLY INTO THE POD TO PICK IT UP, THEN BRING IT BACK TO %s." % station]


func _draw_job() -> void:
	var mine := economy.jobs.has(viewing)
	var job := viewing
	var y := 274.0
	for type: Array in Economy.TYPES:
		if (type[1] as Array).has(job.kind):
			_write(22, y, "%s JOB" % type[0], Holo.ORANGE)
	if job.tier > 0:
		var need := "FOR %s AND UP" % Ranks.TITLES[Ranks.JOBS[job.kind]][job.tier]
		_write(338 - Pixel.width(need, 1), y, need, Holo.RED if not mine and economy.locked(job) else Holo.GREEN)
	y += 18
	for line: String in _wrap(job.title(), 26):
		Pixel.text(self, Vector2(22, y), line, 2, Holo.LIGHT)
		y += 20
	y += 8
	var text := _describe(job)
	for line: String in _wrap(text[0], 50):
		_write(22, y, line, Holo.CREAM)
		y += 13
	y += 12
	_write(22, y, "GOAL", Holo.BLUE)
	y += 15
	for line: String in _wrap(text[1], 50):
		_write(22, y, line, Holo.CREAM)
		y += 13
	if mine and (job.kind == "HUNT" or job.kind in ["SHIPS", "CONVOY", "STATION"]) and not job.done:
		_write(22, y, "%d STILL TO GO." % job.size, Holo.ORANGE)
		y += 13
	y += 12
	_write(22, y, "REWARD", Holo.BLUE)
	y += 15
	var faction: int = Law.OWNERS.get(job.turn_in(), Law.LAWGIVER)
	if job.courier() and job.system != economy.system:
		faction = maxi(economy.market.atlas.owner(job.system), 0)
	if Economy.war_job(job):
		faction = history.sim.factions[Economy.employer(job)].culture
	_write(22, y, "%d CREDITS" % job.pay, Holo.GREEN)
	_write(22, y + 13, "%s REPUTATION +%d" % [Faction.NAMES[faction].to_upper(), job.rep], Holo.GREEN)
	if job.bonus != "":
		var worth := "  (SELLS FOR %d CR)" % Economy.loot_price(job.bonus) if Economy.loot_price(job.bonus) > 0 else ""
		_write(22, y + 26, job.extra() + worth, Holo.ORANGE)
	if job.kind == "RUSH" and not job.done:
		_write(22, y + 44, "TIME LEFT: %dS" % ceili(job.left), Holo.RED)
	if job.space() > 0 and not mine:
		_write(22, y + 57, "NEEDS %d HOLD SPACE (%d FREE)" % [job.space(), economy.hold() - economy.used()], Holo.BLUE)
	_write(22, 610, note, Holo.CYAN)
	if mine:
		_button(NO_HIT, "SET GPS", true)
		_button(YES_HIT, "COMPLETE JOB", economy.can_complete(job))
	else:
		_button(NO_HIT, "DECLINE", true)
		_button(YES_HIT, "ACCEPT & SET GPS", economy.used() + job.space() <= economy.hold())


func _draw_ship() -> void:
	_button(SHIPS_HIT, "YOUR SHIPS (%d) >" % (1 + economy.yard.fleet.size()), true)
	_button(RANKS_HIT, "RANKS AND GEAR >", true)
	var bought: Dictionary = economy.yard.own
	if bought.hull >= 0:
		_write(22, 492, "%s, %s" % [Shipyard.name_of(bought), Shipyard.HULLS[bought.hull].role], Holo.LIGHT)
		for i in Shipyard.SLOTS.size():
			var slot: String = Shipyard.SLOTS[i]
			_write(22, 512 + i * 18, Shipyard.SLOT_NAMES[slot], Holo.BLUE)
			_write(110, 512 + i * 18, Shipyard.list(slot)[bought.parts[slot]].name, Holo.CREAM)
	for i in Economy.UPGRADES.size() if bought.hull < 0 else 0:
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
