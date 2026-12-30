class_name Main
extends Node

## The 3D view is drawn small and scaled up, for chunky late-90s pixels.
const RETRO_WIDTH := 360   ## the same pixel size as the cockpit picture
## Pirates wait somewhere along this share of the way between the two places.
const AMBUSH_NEAR := 0.15
const AMBUSH_FAR := 0.75
const AMBUSH_CLEAR := 8000.0   ## but never this close to a station

var flight := Flight.new()
var tuning := Tuning.new()
var space := Space.new()
var combat := Combat.new()
var combat_view := CombatView.new()
var controls := Controls.new()
var docking := Docking.new()
var hangar := StationMenu.new()
var sound := Sound.new()
var cruise := Cruise.new()
var docked := false
var economy: Economy
var save_path := Economy.SAVE_PATH
var rng := RandomNumberGenerator.new()
var _ambush_due := false       ## this trip has not been looked over by pirates yet
var _ambush_at := AMBUSH_NEAR  ## how far along they are waiting
var _towing := false
## Pirates keep their distance from the two places.
const PATROLLED := {"kestrel": 3000.0, "picket": 1500.0}
const PATROL_REACH := 3500.0     ## Kestrel's patrol does not go further than this to fetch you
const PATROL_AFTER := 6.0        ## seconds from the crime to the patrol's arrival
const PATROL_AGAIN := 30.0       ## and before another one, if you shoot them down
const ANSWER_TIME := 10.0        ## how long they wait for you to pay

const MEET := 2000.0             ## this close, a hauler in trouble becomes real
const LEFT_BEHIND := 3500.0

var meeting: Trade.Hauler        ## the hauler the player has come to
var patrol_due := -1.0
var answer_left := 0.0

var _view := SubViewport.new()
var _screen := TextureRect.new()


func _ready() -> void:
	add_child(sound)
	tuning.apply(flight)
	_volumes()
	controls.sound = sound
	hangar.sound = sound
	space.docking = docking
	_view.add_child(space)
	space.add_child(combat_view)
	add_child(_view)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var layer := CanvasLayer.new()
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(back)
	_screen.texture = _view.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_screen)

	controls.flight = flight
	controls.tuning = tuning
	controls.space = space
	controls.combat = combat
	controls.docking = docking
	controls.cruise = cruise
	controls.settle = settle
	controls.answer_left = func() -> float: return answer_left
	space.cruise = cruise
	cruise.system = docking.system
	layer.add_child(controls)
	hangar.combat = combat
	hangar.docking = docking
	hangar.launch_pressed.connect(launch)
	hangar.restart_pressed.connect(restart)
	hangar.changed.connect(save)
	layer.add_child(hangar)
	rng.randomize()
	_begin(Economy.new())

	get_viewport().size_changed.connect(_layout)
	_layout()
	# A new game starts parked in the hangar; a saved one where you left it.
	dock(economy.port)


func _begin(fresh: Economy) -> void:
	economy = fresh
	economy.load_save(save_path)
	docking.system.time = economy.clock
	controls.economy = economy
	hangar.economy = economy
	combat.leave()
	combat.forgive()
	combat.repair()
	patrol_due = -1.0
	combat.hull = economy.hull
	combat.ammo = economy.ammo
	_upgrades()
	meeting = null
	docking.system.marked = false


func restart() -> void:
	DirAccess.remove_absolute(save_path)
	_begin(Economy.new())
	combat.wave = 0
	dock("kestrel")


func save() -> void:
	economy.hull = combat.hull
	economy.ammo = combat.ammo
	_upgrades()
	economy.save(save_path)


func _upgrades() -> void:
	combat.gun_power = Economy.GUN_POWER[economy.levels["GUNS"]]
	combat.shield_power = Economy.SHIELD_POWER[economy.levels["SHIELDS"]]


func _volumes() -> void:
	sound.effects_volume = tuning.values["sound"] / 10.0
	sound.music_volume = tuning.values["music"] / 10.0


## Parked on a pad: the station menu opens, and the hangar carries on outside.
func dock(at := "kestrel") -> void:
	docking.park(flight, at)
	economy.port = at
	economy.look()
	_parked()


func _parked(news: Array = []) -> void:
	_station_takes_over()
	docked = true
	_ambush_due = false
	save()
	hangar.open(news)
	_look(0.0)


## The pad lets go; the ship is yours again once it has lifted clear.
func launch() -> void:
	if docking.phase != Docking.Phase.PARKED:
		return
	docked = false
	_ambush_due = true
	_ambush_at = rng.randf_range(AMBUSH_NEAR, AMBUSH_FAR)
	economy.look()
	save()
	sound.play("launch")
	docking.release(flight)
	hangar.close()
	combat.say("PAD RELEASED")


## Guns away and hands off: the station does not allow either.
func _station_takes_over() -> void:
	cruise.stop()
	controls.release_all()
	controls.tuning_open = false
	controls.set_armed(false)
	combat.leave()
	patrol_due = -1.0
	controls.card_time = 0.0
	controls.hunting = false
	controls.damage.clear()
	controls.flash = 0.0
	if meeting != null:
		_end_meeting()


func _look(delta: float) -> void:
	space.station.update(delta)
	space.advance(flight, delta)
	controls.queue_redraw()


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	controls.size = size
	hangar.size = size
	var view := controls.view_rect()
	_screen.position = view.position
	_screen.size = view.size
	_view.size = Vector2i(RETRO_WIDTH, roundi(RETRO_WIDTH * view.size.y / view.size.x))
	# Keep the readouts below a camera notch.
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var inset: float = safe.position.y * size.y / screen.y if OS.has_feature("mobile") and screen.y > 0 else 0.0
	if not is_equal_approx(inset, controls.top_inset):
		controls.top_inset = inset


func _physics_process(delta: float) -> void:
	controls.tick(delta)
	_volumes()
	economy.tick(delta)
	# The stations and the moon move round with the game's clock.
	docking.system.time = economy.clock
	_traffic_news()
	if docked:
		economy.notes.clear()
	controls.active = docking.phase == Docking.Phase.FREE
	if docking.phase != Docking.Phase.FREE:
		_station_step(delta)
		return
	# Two pips in the engines is the handling you set in TUNE.
	flight.boost = (0.7 + 0.15 * controls.power[2]) * Economy.ENGINE_POWER[economy.levels["ENGINE"]]
	_shift(docking.system.keep(flight.position, cruise.target if cruise.cruising() else ""))
	var drive := ""
	if not controls.tuning_open or not cruise.cruising():
		drive = cruise.step(delta, flight)
	if drive == "engaged":
		sound.play("launch")
		controls.damage.shake(3.0)
		Input.vibrate_handheld(80)
	elif drive == "arrived":
		_dropped("ARRIVING AT %s" % StarSystem.NAMES[cruise.target])
	elif not cruise.cruising():
		flight.step(delta)
	var ground := docking.system.hold_off(flight)
	if ground != "" and controls.flash <= 0.0:
		combat.say("TOO LOW OVER %s" % StarSystem.NAMES[ground])
		controls.flash = 0.6
		sound.play("deny")
	var bump := docking.step(delta, flight)
	match bump:
		"taken":
			_station_takes_over()
			sound.play("cleared")
			combat.say("STATION HAS CONTROL")
		"exited":
			combat.say("CLEAR OF %s" % Docking.NAME)
		"slow down":
			if controls.flash <= 0.0 and combat.message == "":
				combat.say("SLOW TO %d" % roundi(Docking.DOCK_SPEED))
		"bumped", "shut", "fast":
			if controls.flash <= 0.0:
				Input.vibrate_handheld(60)
				sound.play("bump")
				economy.jolt()
				if bump != "bumped":
					sound.play("deny")
				if bump == "shut":
					combat.say("REQUEST DOCK FIRST")
				elif bump == "fast":
					combat.say("TOO FAST TO DOCK")
			controls.flash = maxf(controls.flash, 0.6)
	space.station.update(delta)
	if space.advance(flight, delta):
		if controls.flash <= 0.0:
			Input.vibrate_handheld(60)
			sound.play("bump")
			controls.damage.shake(5.0)
			economy.jolt()
		controls.flash = 1.0
	if docking.inside:
		cruise.stop()
		# No fighting indoors, and pirates do not follow you in.
		if combat.fighting() or combat.countdown >= 0.0 or controls.armed or not combat.civilians.is_empty():
			controls.set_armed(false)
			combat.leave()
		combat.fade_message(delta)
	elif not controls.tuning_open:
		# The fight waits while the tuning panel is open.
		combat.watch(space.docking.traffic, docking.mouth(), delta)
		_meet()
		_police(delta)
		combat.step(delta, flight, controls.firing, controls.power, space.obstacles())
		combat_view.advance(combat, delta, flight.position)
		_feel()
		_trouble()
	if not economy.notes.is_empty() and combat.message == "":
		combat.say(economy.notes.pop_front())
	sound.mood = "hangar" if docking.inside else ("fight" if combat.fighting() else "flight")
	var pace := minf(cruise.speed / 6000.0, 1.0) + 0.6 if cruise.cruising() else flight.velocity.length() / flight.top_speed
	sound.engine(not controls.tuning_open, pace, flight.throttle, flight.drifting)
	controls.damage.tick(delta, combat, sound)
	space.camera.transform.basis *= controls.damage.camera_shake()
	controls.flash = maxf(controls.flash - delta * 2.5, 0.0)
	controls.queue_redraw()


## Positions are now measured from somewhere else: move everything near the ship along.
func _shift(by: Vector3) -> void:
	if by == Vector3.ZERO:
		return
	flight.position += by
	var convoy: Array = [combat.convoy] if combat.convoy != null else []
	for list in [combat.pirates, combat.shots, combat.missiles, convoy]:
		for thing in list:
			thing.position += by
	space.shift(by)
	for child in combat_view.get_children():
		(child as Node3D).position += by


## Out of cruise and back to ordinary flying.
func _dropped(message: String) -> void:
	sound.play("cleared")
	controls.damage.shake(4.0)
	Input.vibrate_handheld(60)
	combat.say(message)


## Pirates on the run between the two places, and what happens when they win.
func _trouble() -> void:
	if _towing:
		# The escape pod is picked up and taken back to Kestrel.
		if combat.lost <= 0.0:
			_towing = false
			combat.leave()
			cruise.stop()
			docking.park(flight, "kestrel")
			economy.port = "kestrel"
			economy.look()
			var news := ["WE PICKED UP YOUR POD.", "INSURANCE GAVE YOU A NEW HULL.", "THE CARGO IS GONE."]
			if economy.law.wanted():
				news[2] = "CARGO GONE, BOUNTY PAID: %d" % economy.settle_fine()
			_parked(news)
		return
	var home := flight.position.distance_to(docking.mouth())
	var away := flight.position.distance_to(docking.picket())
	# Close to a station, pirates stay away. Armed, they find you once you are clear of it.
	if home < PATROLLED.kestrel or away < PATROLLED.picket:
		if combat.ambush == 0:
			combat.countdown = -1.0
	elif controls.armed and controls.hunting:
		controls.hunting = false
		combat.provoke()
	# Disarmed and clear: nobody else comes looking.
	if not controls.armed and not combat.fighting() and combat.ambush == 0:
		combat.countdown = -1.0
	var gone := home if economy.port == "kestrel" else away
	if _ambush_due and minf(home, away) > AMBUSH_CLEAR and gone / (home + away) > _ambush_at:
		_ambush_due = false
		var value := economy.cargo_value()
		if rng.randf() < ambush_chance(value):
			if combat.lie_in_wait(ambush_size(value)):
				sound.play("warning")
				if cruise.active():
					var was := cruise.cruising()
					cruise.drop(flight)
					if was:
						_dropped("PULLED OUT! ARM OR RUN")


## What the haulers have been up to.
func _traffic_news() -> void:
	var t := economy.trade
	for event in t.events:
		var h: Trade.Hauler = event[1]
		match event[0]:
			"mayday":
				_mark(h)
				combat.say("MAYDAY FROM %s" % h.name, 5.0)
				sound.play("warning")
			"lost", "escaped", "report":
				combat.say(t.news[-1], 5.0)
				if event[0] != "report":
					_unmark()
	t.events.clear()


func _mark(h: Trade.Hauler) -> void:
	# Never move the mark out from under the ship.
	if docking.system.anchor == "distress":
		_shift(docking.system.reframe("planet"))
	docking.system.mark = docking.system.between(h.from, h.to, h.progress)
	docking.system.marked = true


func _unmark() -> void:
	if not docking.system.marked:
		return
	docking.system.marked = false
	if cruise.active() and cruise.target == "distress":
		var was := cruise.cruising()
		cruise.drop(flight)
		if was:
			_dropped("TOO LATE TO HELP")


## Turns a hauler in trouble into ships when you get there, and settles what happens.
func _meet() -> void:
	var t := economy.trade
	if meeting == null:
		var h := t.mayday()
		if h == null or not docking.system.marked or cruise.cruising() or combat.lost > 0.0:
			return
		var at := docking.system.local("distress")
		if flight.position.distance_to(at) > MEET:
			return
		meeting = h
		t.meet(h)
		var heading := docking.system.orbit_position(h.to) - docking.system.orbit_position(h.from)
		combat.meet(h, at, heading, true)
		sound.play("warning")
		return
	# Gone, one way or another.
	if combat.convoy == null or combat.convoy.trader != meeting:
		_end_meeting()
		return
	if meeting.state == Trade.State.ATTACKED and not combat.raiding() and combat.lost <= 0.0:
		var paid := t.reward(meeting)
		economy.credits += paid
		economy.law.like(meeting.faction, 6.0)
		t.rescue(meeting)
		combat.say("%s: THANK YOU! +%d CR" % [meeting.name, paid], 5.0)
		sound.play("cleared")
		_unmark()
		save()
	if flight.position.distance_to(combat.convoy.position) > LEFT_BEHIND or cruise.cruising():
		_end_meeting()


func _end_meeting() -> void:
	combat.part_company()
	economy.trade.part()
	meeting = null


## Shot down where only you saw it: no bounty, and some of the load is yours.
func _hauler_down(p: Combat.Pirate) -> void:
	var h := p.trader
	if h.state == Trade.State.PORT:
		return
	var by_player := p.hits >= p.full_hull * 0.5
	var taken := mini(h.load / 2, economy.hold() - economy.used()) if by_player else 0
	economy.cargo[h.good] += taken
	var message := "%s IS LOST" % h.name
	if by_player:
		message = "SCOOPED %d %s" % [taken, Economy.GOODS[h.good][0]] if taken > 0 else "NO ROOM FOR THE CARGO"
	economy.trade.lose(h, economy)
	combat.say(message, 5.0)
	_unmark()
	save()


## Kestrel's law: sends the patrol out, and runs the clock on its offer.
func _police(delta: float) -> void:
	var near := flight.position.distance_to(docking.mouth()) < PATROL_REACH
	if combat.hold_fire:
		answer_left -= delta
		if answer_left <= 0.0 or not combat.patrolled():
			combat.hold_fire = false
			if combat.patrolled():
				combat.say("PATROL OPENS FIRE")
	if not economy.law.wanted() or combat.patrolled() or not near or combat.lost > 0.0 or cruise.cruising():
		return
	if patrol_due < 0.0:
		patrol_due = PATROL_AFTER
	patrol_due -= delta
	if patrol_due > 0.0:
		return
	patrol_due = -1.0
	_send_patrol()


func _send_patrol() -> void:
	# They come out from the station's side of you.
	var back := (docking.mouth() + Vector3(0, 0, -200) - flight.position).normalized()
	if back == Vector3.ZERO:
		back = Vector3.BACK
	var side := back.cross(Vector3.UP).normalized()
	var spot := flight.position + back * 420.0
	combat.call_patrol([spot + side * 70.0, spot - side * 70.0, spot + back * 60.0], flight.position)
	combat.hold_fire = true
	answer_left = ANSWER_TIME
	combat.say("PATROL: PAY OR WE FIRE")


## The player pays what they owe.
func settle() -> void:
	var paid := economy.settle_fine()
	combat.stand_down()
	combat.forgive()
	patrol_due = -1.0
	controls.card_time = 0.0
	combat.say("PAID %d CR. MOVE ALONG" % paid)
	sound.play("cleared")
	save()


## A shot of yours landed on somebody who is not a pirate.
func _offence(p: Combat.Pirate) -> void:
	if p.trader != null:
		if p.hits >= Law.WARNING and not p.trader.grudge:
			p.trader.grudge = true
		combat.say("%s: HOLD YOUR FIRE!" % p.name)
		return
	if p.civil != null:
		docking.traffic.flee(p.civil)
		if p.charged:
			return
		if p.hits < Law.WARNING and p.alive():
			combat.say("%s: CEASE FIRE!" % p.name)
			return
		p.charged = true
		economy.law.assault(p.faction)
		combat.say("ASSAULT. BOUNTY %d CR" % economy.law.fine)
	else:
		# Firing on the patrol ends the talking.
		combat.hold_fire = false
		if p.charged or (p.hits < Law.WARNING and p.alive()):
			return
		p.charged = true
		economy.law.patrol_assault()
	if docking.cleared_for == "kestrel":
		docking.cleared = false
	sound.play("warning")
	save()


func _shot_down(p: Combat.Pirate) -> void:
	if p.trader != null:
		_hauler_down(p)
	elif p.civil != null:
		docking.traffic.destroy(p.civil)
		economy.law.destroyed(p.faction)
		combat.say("%s DESTROYED. BOUNTY %d" % [p.name, economy.law.fine])
	elif p.patrol:
		economy.law.patrol_destroyed()
		patrol_due = PATROL_AGAIN
	else:
		economy.law.pirate_down()
		combat.say("SALVAGE +%d CR" % economy.killed())
	save()


static func ambush_chance(value: int) -> float:
	return clampf(0.1 + value / 1500.0, 0.1, 0.7)


static func ambush_size(value: int) -> int:
	return 1 + int(value > 350) + int(value > 800)


## Landing, parked and lifting off: the station is in charge.
func _station_step(delta: float) -> void:
	match docking.step(delta, flight):
		"docked":
			sound.play("dock")
			Input.vibrate_handheld(150)
			_parked(economy.arrive(docking.port))
		"released":
			sound.play("cleared")
			combat.say("FLY OUT WHEN READY")
	sound.mood = "hangar"
	var moving := docking.phase != Docking.Phase.PARKED
	sound.engine(moving, 0.25, 0.3, false)
	combat.fade_message(delta)
	combat_view.advance(combat, delta, flight.position)
	if docking.phase == Docking.Phase.PARKED:
		hangar.tick(delta)
	_look(delta)


## The phone, the speakers and the cockpit react to what happened in the fight.
func _feel() -> void:
	for event in combat.events:
		# Things further off sound quieter.
		var near := clampf(1.0 - event[1].distance_to(flight.position) / 700.0, 0.15, 1.0)
		match event[0]:
			"shot":
				sound.play("gun", 1.0, randf_range(0.94, 1.06))
				controls.damage.muzzle = 1.0
			"pirate_shot":
				sound.play("enemy_gun", near * near, randf_range(0.9, 1.1))
			"missile":
				sound.play("missile")
				controls.damage.shake(2.0)
			"spark":
				sound.play("spark", near, randf_range(0.85, 1.15))
			"blast":
				sound.play("blast", near)
			"boom":
				sound.play("boom", maxf(near, 0.4))
				controls.damage.shake(7.0 * near * near)
				Input.vibrate_handheld(80)
				_shot_down(event[2])
			"struck":
				_offence(event[2])
			"wave":
				sound.play("warning")
			"hit":
				var through: bool = event[2]
				controls.damage.hit(event[1], through)
				sound.play("hull_hit" if through else "shield_hit", 1.0, randf_range(0.92, 1.08))
				if through:
					economy.jolt()
					controls.flash = maxf(controls.flash, 0.55)
				Input.vibrate_handheld(45 if through else 25)
			"shield_down":
				sound.play("shield_down")
			"lost":
				if meeting != null:
					_end_meeting()
				sound.play("lost")
				controls.damage.lose()
				controls.flash = 1.5
				Input.vibrate_handheld(400)
				flight.velocity = Vector3.ZERO
				economy.lose_ship()
				_towing = true
	combat.events.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controls.release_all()
		if economy != null and docked:
			save()
