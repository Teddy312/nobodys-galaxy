## Cheats and shortcuts for testing: money, teleporting, and speeding up time.
## Set ENABLED to false to leave the whole thing out of a build.
class_name DebugMenu
extends Control

const INBOUND := 300.0     ## seconds out the debug menu sends a war fleet from
const ENABLED := true

const MONEY := [1000, 10000, 100000]
const SKY_RATES := [1.0, 100.0, 1000.0, 10000.0, 100000.0]
const GAME_RATES := [1.0, 2.0, 4.0]
const PANEL := Rect2(14, 186, 332, 570)
## Places far out in the Milky Way, one after another: a name and where, in light years.
## The first of them go round the kinds of star.
const FAR_OUT := [["BETELGEUSE", Vector3(-463, -78, -167)], ["RIGEL", Vector3(-681, -368, -381)],
	["ALDEBARAN", Vector3(-62.5, -23.1, -1.1)], ["MEISSA", Vector3(-1037, -228, -279)], ["VELA PULSAR", Vector3(-107.7, -46.7, -952.8)],
	["VAN MAANEN'S STAR", Vector3(-3.95, -11.72, 6.35)], ["LUHMAN 16", Vector3(1.7, 0.6, -6.25)],
	["GAMMA VELORUM", Vector3(-136.6, -147.2, -1081.5)], ["LA SUPERBA", Vector3(-195.6, 992.2, 264.8)],
	["T TAURI", Vector3(-438.2, -167.6, 28.9)], ["ALGOL", Vector3(-74.5, -23.1, 44.8)], ["ALPHA CENTAURI", Vector3(3.09, -0.05, -3.02)],
	["ORION NEBULA", Vector3(-1084, -436, -601)], ["CARINA NEBULA", Vector3(2494, -86, -7863)],
	["GAIA BH1", Vector3(1370, 482, 570)], ["CYGNUS X-1", Vector3(2305, 389, 6810)],
	["7,000 LY IN", Vector3(7000, 0, 0)],
	["THE CENTRE", Vector3(26590, 0, 0)], ["THE FAR RIM", Vector3(68000, 0, 0)], ["HOME", Vector3.ZERO]]

var game: Main
var shown := false
var note := ""
var confirming := false              ## asking before the galaxy is reset
var frames := false                  ## the frame counter, on every screen
var month_length := History.MONTH   ## for as long as the game stays open
var far_next := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.star_map.teleport_asked.connect(teleport)
	game.place_list.teleport_asked.connect(teleport_to)


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


## Under TUNE, in the top left corner.
func button_rect() -> Rect2:
	return Rect2(4, game.controls.top_row() + 66, 40, 17)


static func frames_rect() -> Rect2:
	return Rect2(24, 214, 312, 28)


static func money_rect(i: int) -> Rect2:
	return Rect2(24 + i * 106, 262, 100, 30)


static func fill_rect() -> Rect2:
	return Rect2(24, 318, 153, 30)


static func armour_rect() -> Rect2:
	return Rect2(183, 318, 153, 30)


static func upgrades_rect() -> Rect2:
	return Rect2(24, 354, 153, 30)


static func bounty_rect() -> Rect2:
	return Rect2(183, 354, 153, 30)


static func system_rect() -> Rect2:
	return Rect2(24, 410, 153, 30)


static func place_rect() -> Rect2:
	return Rect2(183, 410, 153, 30)


static func sky_rect(i: int) -> Rect2:
	return Rect2(24 + i * 63, 466, 60, 30)


static func day_rect() -> Rect2:
	return Rect2(24, 520, 153, 30)


static func today_rect() -> Rect2:
	return Rect2(183, 520, 153, 30)


static func game_rect(i: int) -> Rect2:
	return Rect2(24 + i * 106, 576, 100, 30)


static func month_rect() -> Rect2:
	return Rect2(24, 612, 102, 24)


static func news_rect() -> Rect2:
	return Rect2(129, 612, 102, 24)


static func war_rect() -> Rect2:
	return Rect2(234, 612, 102, 24)


static func inbound_rect() -> Rect2:
	return Rect2(24, 668, 312, 24)


static func far_rect() -> Rect2:
	return Rect2(24, 640, 312, 24)


static func cockpit_rect() -> Rect2:
	return Rect2(24, 724, 312, 24)


## The cockpits to look at, your own first and then every power's in every size.
static func cockpits() -> Array:
	var out := [""]
	for faction: String in Designs.FACTIONS:
		for size: String in Shipyard.SIZE_NAMES:
			out.append("res://art/cockpits/%s_%s.png" % [faction, size.to_lower()])
	return out


func next_cockpit() -> void:
	var all := cockpits()
	game.controls.try_cockpit(all[(all.find(game.controls.preview) + 1) % all.size()])
	note = ""


static func wake_rect() -> Rect2:
	return Rect2(24, 756, 72, 24)


static func strike_rect() -> Rect2:
	return Rect2(104, 756, 72, 24)


static func hive_rect() -> Rect2:
	return Rect2(184, 756, 72, 24)


static func nest_rect() -> Rect2:
	return Rect2(264, 756, 72, 24)


static func close_rect() -> Rect2:
	return Rect2(24, 668, 153, 36)


static func reset_rect() -> Rect2:
	return Rect2(183, 668, 153, 36)


## Far from the button that asked, so a double tap cannot wipe anything.
static func confirm_rect() -> Rect2:
	return Rect2(60, 420, 240, 40)


static func cancel_rect() -> Rect2:
	return Rect2(60, 490, 240, 40)


## The top left corner, which every screen leaves free.
func counter_rect() -> Rect2:
	return Rect2(4, game.controls.top_row() + 4, 49, 15)


## The button keeps out of the way while another screen is up.
func _button_shown() -> bool:
	return not (shown or game.star_map.shown or game.system_map.shown or game.place_list.shown or game.job_list.shown or game.company_list.shown or game.controls.tuning_open)


func open() -> void:
	game.controls.release_all()
	game.controls.map_open = true
	game.hangar.map_open = true
	note = ""
	confirming = false
	shown = true


func close() -> void:
	shown = false
	game.controls.map_open = false
	game.hangar.map_open = false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		var at: Vector2 = (make_input_local(event).position - art_origin()) / art_scale()
		if shown or (_button_shown() and button_rect().grow(4).has_point(at)):
			press(at)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and shown:
		get_viewport().set_input_as_handled()


func press(art: Vector2) -> void:
	if not shown:
		if _button_shown() and button_rect().grow(4).has_point(art):
			game.sound.play("click")
			open()
		return
	var hit := func(r: Rect2) -> bool: return r.grow(2).has_point(art)
	var e := game.economy
	if confirming:
		if hit.call(confirm_rect()):
			reset_galaxy()
		elif hit.call(cancel_rect()):
			confirming = false
		else:
			return
		game.sound.play("click")
		return
	if hit.call(reset_rect()):
		confirming = true
	elif hit.call(close_rect()):
		close()
	elif hit.call(cockpit_rect()):
		next_cockpit()
	elif hit.call(frames_rect()):
		frames = not frames
		note = ""
	elif hit.call(fill_rect()):
		fill_up()
	elif hit.call(armour_rect()):
		game.combat.invulnerable = not game.combat.invulnerable
		note = "NO DAMAGE IS %s" % ("ON" if game.combat.invulnerable else "OFF")
	elif hit.call(upgrades_rect()):
		for part: String in Economy.UPGRADES:
			e.levels[part] = e.COSTS[part].size()
		game._upgrades()
		game.save()
		note = "EVERY UPGRADE FITTED"
	elif hit.call(bounty_rect()):
		e.law.fines = {}
		game.combat.forgive()
		game.combat.hold_fire = false
		game.patrol_due = -1.0
		game.save()
		note = "BOUNTIES CLEARED"
	elif hit.call(system_rect()):
		close()
		game.star_map.open(e.system, e.course)
		game.star_map.teleporting = true
	elif hit.call(place_rect()):
		close()
		game.place_list.open("")
		game.place_list.teleporting = true
	elif hit.call(day_rect()):
		game.sky_time += 86400.0
		note = "ONE DAY LATER"
	elif hit.call(month_rect()):
		var at := History.MONTHS.find(month_length)
		month_length = History.MONTHS[(at + 1) % History.MONTHS.size()]
		game.history.set_month_length(month_length, e.clock)
		game.save()
		note = "THE RELEASE PACE" if month_length == History.MONTH else "FAST, FOR TESTING"
	elif hit.call(news_rect()):
		game.history.skip(12, e.clock)
		game._galaxy_step()
		game.save()
		note = "A YEAR OF WAR AND NEWS WENT BY"
	elif hit.call(war_rect()):
		if game.history.stage_war(e.system, e.clock):
			game._update_war()
			game.save()
			note = "WAR FLEETS ARE HERE. SEE PLACES"
		else:
			note = "NOBODY HOLDS THIS SYSTEM"
	elif hit.call(inbound_rect()):
		if game.history.stage_war(e.system, e.clock, INBOUND):
			game._update_war()
			game.save()
			note = "A WAR FLEET IS ON ITS WAY"
		else:
			note = "NOBODY HOLDS THIS SYSTEM"
	elif hit.call(wake_rect()):
		var t := game.history.tharn
		if t.state == "asleep":
			game._tharn_events(t.wake(e.clock, "SOMETHING HAS BEEN CUT OPEN FAR OUT, PAST THE OLD WARNINGS.", game.atlas.home()))
			note = "THE THARN ARE AWAKE. NEST: %s" % game.atlas.star(t.nest_star()).title().to_upper()
		else:
			note = "THEY ARE ALREADY AWAKE"
	elif hit.call(strike_rect()):
		var events := game.history.tharn.strike(e.clock, e.system)
		if events.is_empty():
			note = "NOBODY HOLDS THIS SYSTEM"
		else:
			game._tharn_events(events)
			game._update_war()
			note = "THE THARN ARE HERE. SEE PLACES"
	elif hit.call(nest_rect()):
		close()
		teleport(game.history.tharn.nest_star())
	elif hit.call(hive_rect()):
		var t := game.history.tharn
		var events := t.strike(e.clock, e.system)
		if not events.is_empty() and t.target == e.system and e.system != game.atlas.home():
			game._tharn_events(events)
			game._tharn_events(t.finish(e.clock, true))
			game._update_war()
			note = "A HIVE HOLDS THIS SYSTEM. SEE PLACES"
		else:
			game._tharn_events(events)
			note = "NOT HERE. TRY A SYSTEM AWAY FROM HOME"
	elif hit.call(far_rect()):
		close()
		teleport(far_star(FAR_OUT[far_next][1]))
		far_next = (far_next + 1) % FAR_OUT.size()
	elif hit.call(today_rect()):
		game.sky_rate = 1.0
		game.sky_time = game.today.call()
		note = "THE SKY IS BACK TO TODAY"
	for i in MONEY.size():
		if hit.call(money_rect(i)):
			e.credits += MONEY[i]
			game.save()
			note = "ADDED %d CR" % MONEY[i]
	for i in SKY_RATES.size():
		if hit.call(sky_rect(i)):
			game.sky_rate = SKY_RATES[i]
			note = ""
	for i in GAME_RATES.size():
		if hit.call(game_rect(i)):
			Engine.time_scale = GAME_RATES[i]
			note = ""
	game.sound.play("click")


func fill_up() -> void:
	game.combat.repair()
	game.economy.fuel = Economy.TANK
	game.save()
	note = "HULL, MISSILES AND FUEL FULL"


## Day one again: the save is wiped, and with it the ship, the money, the jobs and
## everything the galaxy has done since. The stars stay; their history is new.
func reset_galaxy() -> void:
	close()
	_free_ship()
	game.sky_rate = 1.0
	Engine.time_scale = 1.0
	game.combat.invulnerable = false
	month_length = History.MONTH
	game.atlas = null
	game.restart()


## Takes the ship out of whatever it is doing, ready to be put somewhere else.
func _free_ship() -> void:
	game._station_takes_over()
	game.combat.lost = 0.0
	game._towing = false
	game.jumping = 0.0
	game.controls.jumping = 0.0
	game.docked = false
	game.hangar.close()
	var docking := game.docking
	docking.phase = Docking.Phase.FREE
	docking.inside = false
	docking.leaving = false
	docking.cleared = false
	game._ambush_due = false
	game.flight.drifting = false
	game.flight._turn = Vector2.ZERO


## The star nearest a place in the galaxy; home's for the place home is.
func far_star(at: Vector3) -> int:
	if at == Vector3.ZERO:
		return game.atlas.home()
	return game.atlas.nearest(at)


## To another system: in front of its main station, or beside its sun if it has none.
func teleport(to: int) -> void:
	game.star_map.close()
	_free_ship()
	var e := game.economy
	var from := e.system
	if to != from:
		if game.atlas.settled(to):
			e.last_settled = to
		game._name_places(to)
		if e.goal_system == from:
			game._forget_goal()
		e.travel(to)
		e.port = "kestrel"
		if e.course == to:
			e.course = -1
		game._dress_system()
	teleport_to("sun" if e.wild else "kestrel")
	game._arrived()


## To a place in this system, at rest and facing it.
func teleport_to(place: String) -> void:
	_free_ship()
	var system := game.docking.system
	var cruise := game.cruise
	if system.on_ground(place):
		_to_town(place)
		return
	game._shift(system.reframe(place))
	var from: Vector3
	if place.begins_with("ring:"):
		# Right into it, just over the rocks, looking along the ring toward its planet.
		from = cruise.centre(place)
	elif StarSystem.hangar(place):
		from = cruise.approach(place, Vector3.ZERO)
	elif system.is_body(place):
		# Far enough to see all of it, on the side the sun lights.
		var sunward := system.offset_between("planet" if place == "sun" else "sun", place).normalized()
		from = cruise.centre(place) + sunward * system.radius(place) * 3.0
	elif StarSystem.outpost(place):
		from = cruise.approach(place, Vector3.ZERO)
	else:
		from = cruise.centre(place) + system.offset_between("sun", place).normalized() * cruise.lock_of(place)
	var aim := cruise.centre(place) - from
	if place.begins_with("ring:"):
		var world: String = system.sites[place].by
		var inward := system.offset_between(world, place).normalized()
		var round_it: Vector3 = system.ring_frame(world).y.cross(inward)
		aim = (round_it * 0.75 + inward * 0.66).normalized() - system.ring_frame(world).y * 0.1
	game._shift(system.reframe(place, from))
	game.flight.position = Vector3.ZERO
	var upright := Vector3.UP if absf(aim.normalized().y) < 0.98 else Vector3.RIGHT
	if place.begins_with("ring:"):
		upright = system.ring_frame(system.sites[place].by).y
		upright *= 1.0 if upright.y >= 0.0 else -1.0
	game.flight.basis = Basis.looking_at(aim, upright)
	game.flight.throttle = 0.0
	game.flight.velocity = Vector3.ZERO
	game.combat.say("TELEPORTED TO %s" % StarSystem.NAMES[place])
	game.save()


## A short flight out from a city or camp, low down, facing it.
func _to_town(place: String) -> void:
	var system := game.docking.system
	var body := system.world_of(place)
	var dir := system.ground_way(place)
	var out := Ground.frame_at(dir)
	var from: Vector3 = (dir * system.ground_high(place) + out.z * 2200.0 + dir * 500.0)
	game._shift(system.reframe(body, system.turn(body) * from))
	game.flight.position = Vector3.ZERO
	var down: Vector3 = (-out.z * 2200.0 - dir * 450.0).normalized()
	game.flight.basis = (system.turn(body) * Basis.looking_at(down, dir)).orthonormalized()
	game.flight.throttle = 0.0
	game.flight.velocity = Vector3.ZERO
	game.combat.say("TELEPORTED TO %s" % StarSystem.NAMES[place])
	game.save()


## How far the sky has been run on, in words.
func ahead() -> String:
	var seconds: float = game.sky_time - game.today.call()
	if seconds < 60.0:
		return "THE SKY IS ON TODAY'S DATE"
	@warning_ignore("integer_division")
	var minutes := int(seconds) / 60
	@warning_ignore("integer_division")
	return "THE SKY IS AHEAD BY %dD %dH %dM" % [minutes / 1440, minutes / 60 % 24, minutes % 60]


func _process(_delta: float) -> void:
	queue_redraw()


func _button(r: Rect2, text: String, on := false) -> void:
	Pixel.plate(self, r, Holo.GLASS, Holo.ORANGE if on else Holo.BLUE, Holo.DIM)
	Pixel.centred(self, r.get_center(), text, 1, Holo.CREAM if on else Holo.LIGHT)


func _heading(y: float, text: String) -> void:
	Pixel.text(self, Vector2(24, y), text, 1, Holo.ORANGE)


func _draw_counter() -> void:
	if not frames:
		return
	Pixel.plate(self, counter_rect(), Color(Holo.GLASS, 0.85), Holo.DIM, Holo.INK)
	Pixel.centred(self, counter_rect().get_center(), "%d FPS" % Engine.get_frames_per_second(), 1, Holo.GREEN)


func _draw() -> void:
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	if not shown:
		_draw_counter()
		if _button_shown():
			_button(button_rect(), "DEBUG", game.sky_rate != 1.0 or Engine.time_scale != 1.0 or game.combat.invulnerable or month_length != History.MONTH)
		return
	Pixel.plate(self, PANEL, Color(Holo.INK, 0.96), Holo.ORANGE, Holo.DIM)
	if confirming:
		Pixel.centred(self, Vector2(180, 290), "RESET THE GALAXY?", 2, Holo.ORANGE)
		Pixel.centred(self, Vector2(180, 330), "BACK TO DAY ONE. YOUR SHIP,", 1, Holo.CREAM)
		Pixel.centred(self, Vector2(180, 346), "MONEY, CARGO AND JOBS ARE LOST,", 1, Holo.CREAM)
		Pixel.centred(self, Vector2(180, 362), "AND SO ARE THE WARS AND NEWS.", 1, Holo.CREAM)
		Pixel.centred(self, Vector2(180, 386), "THIS CANNOT BE UNDONE.", 1, Holo.RED)
		_button(confirm_rect(), "YES, RESET EVERYTHING", true)
		_button(cancel_rect(), "NO, KEEP MY GAME")
		_draw_counter()
		return
	_draw_counter()
	Pixel.centred(self, Vector2(180, 198), "DEBUG MENU", 2, Holo.LIGHT)
	_button(frames_rect(), "FRAME COUNTER: %s" % ("ON" if frames else "OFF"), frames)
	_heading(250, "MONEY: %d CR" % game.economy.credits)
	for i in MONEY.size():
		_button(money_rect(i), "+%d" % MONEY[i])
	_heading(306, "SHIP")
	_button(fill_rect(), "FILL UP AND REPAIR")
	_button(armour_rect(), "NO DAMAGE: %s" % ("ON" if game.combat.invulnerable else "OFF"), game.combat.invulnerable)
	_button(upgrades_rect(), "ALL UPGRADES")
	_button(bounty_rect(), "CLEAR BOUNTY")
	_heading(398, "TELEPORT")
	_button(system_rect(), "TO A SYSTEM")
	_button(place_rect(), "TO A PLACE HERE")
	_heading(454, "SKY SPEED (ORBITS AND SPIN)")
	for i in SKY_RATES.size():
		_button(sky_rect(i), "%dX" % int(SKY_RATES[i]), game.sky_rate == SKY_RATES[i])
	Pixel.text(self, Vector2(24, 504), ahead(), 1, Holo.BLUE)
	_button(day_rect(), "SKIP ONE DAY")
	_button(today_rect(), "BACK TO TODAY")
	Pixel.text(self, Vector2(24, 747), "THARN", 1, Holo.BLUE)
	_heading(564, "GAME SPEED (EVERYTHING)")
	for i in GAME_RATES.size():
		_button(game_rect(i), "%dX" % int(GAME_RATES[i]), Engine.time_scale == GAME_RATES[i])
	var long := "%d H" % int(month_length / 3600.0) if month_length >= 3600.0 else \
		"%d MIN" % int(month_length / 60.0) if month_length >= 60.0 else "%d SEC" % int(month_length)
	_button(month_rect(), "MONTH %s" % long, month_length != History.MONTH)
	_button(news_rect(), "PASS A YEAR")
	_button(war_rect(), "WAR HERE")
	_button(inbound_rect(), "WAR FLEET INBOUND, %d MIN" % int(INBOUND / 60.0))
	_button(far_rect(), "TELEPORT FAR: %s" % FAR_OUT[far_next][0])
	_button(wake_rect(), "WAKE")
	_button(strike_rect(), "ATTACK")
	_button(hive_rect(), "HIVE")
	_button(nest_rect(), "TO NEST")
	var tried: String = game.controls.preview.get_file().get_basename().replace("_", " ").to_upper()
	_button(cockpit_rect(), "LOOK AT COCKPIT: %s" % (tried if tried != "" else "YOURS"), tried != "")
	Pixel.centred(self, Vector2(180, 715), note, 1, Holo.GREEN)
	_button(close_rect(), "CLOSE")
	_button(reset_rect(), "RESET GALAXY")
