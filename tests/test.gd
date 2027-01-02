## Run with: godot --headless --path . -s tests/test.gd
extends SceneTree

const DAY := 8.52e8  ## a fixed date for the sky, late in 2026

var _failed := 0


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func run(f: Flight, seconds: float) -> void:
	for i in int(seconds * 60):
		f.step(1.0 / 60.0)


var _maps := {}


func check_map(name: String) -> void:
	if not _maps.has(name):
		_maps[name] = true
		check(load("res://art/worlds/%s.png" % name) != null, "there is a map of %s" % name)


func _initialize() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	var f := Flight.new()
	f.throttle = 1.0
	run(f, 5.0)
	check(absf(f.velocity.length() - f.top_speed) < 1.0, "full throttle reaches top speed")

	f.stick = Vector2(1, 0)
	run(f, 0.5)
	check(f.forward().x > 0.3, "dragging right turns right")
	f.stick = Vector2.ZERO
	run(f, 4.0)
	check(f.velocity.normalized().dot(f.forward()) > 0.999, "flight path follows the nose")
	check(absf(f.basis.x.y) < 0.01, "ship levels out")

	f = Flight.new()
	f.stick = Vector2(0, 1)
	run(f, 0.4)
	check(f.forward().y > 0.3, "dragging up raises the nose")

	f = Flight.new()
	f.throttle = 1.0
	run(f, 5.0)
	var heading := f.velocity.normalized()
	f.drifting = true
	f.stick = Vector2(1, 0)
	run(f, 1.3)
	check(f.velocity.normalized().dot(heading) > 0.999, "drifting keeps the old flight path")
	check(f.forward().dot(heading) < -0.5, "drifting lets the nose swing round to face backwards")

	f = Flight.new()
	f.velocity = Vector3(0, 0, -50)
	f.bounce(Vector3(0, 0, 1))
	check(f.velocity.z > 0.0, "bouncing off a rock reverses the approach")

	var t := Tuning.new("user://test_tuning.cfg")
	t.reset()
	for i in 40:
		t.nudge("turn_speed", 1)
	check(is_equal_approx(t.values["turn_speed"], 3.4), "tuning stops at its limit")
	check(is_equal_approx(Tuning.new("user://test_tuning.cfg").values["turn_speed"], 3.4), "tuning is saved")
	t.reset()

	var main: Node = load("res://main.tscn").instantiate()
	main.save_path = "user://test_save.cfg"
	DirAccess.remove_absolute(main.save_path)
	main.today = func() -> float: return DAY
	root.add_child(main)
	await process_frame
	await process_frame
	var c: Controls = main.controls
	main.tuning.path = "user://test_tuning.cfg"
	main.tuning.reset()
	main.tuning.apply(main.flight)

	# A new game starts parked in the hangar.
	var h: StationMenu = main.hangar
	check(main.docked and h.visible and c.visible and not c.active, "a new game starts docked, in the cockpit")
	main._physics_process(1.0)
	check(main.flight.velocity == Vector3.ZERO and main.flight.position.is_equal_approx(_on_pad(main)), "nothing flies while docked")
	var tap := func(name: String) -> void:
		h.press(h.to_canvas(StationMenu.button_rect(StationMenu.BUTTONS.find(name)).get_center()))
	main.combat.hull = 40.0
	main.combat.ammo = 1
	tap.call("YOUR SHIP")
	check(h.page == "YOUR SHIP", "YOUR SHIP shows the ship and its upgrades")
	h.press(h.to_canvas(StationMenu.LAUNCH_HIT.get_center()))
	tap.call("DOCK CHIEF")
	check(h.speaker == StationMenu.CHIEF, "the dock chief talks")
	tap.call("MECHANIC")
	check(main.combat.hull == 100.0 and main.combat.ammo == Combat.MISSILES, "the mechanic repairs and rearms")
	await process_frame
	h.press(h.to_canvas(StationMenu.LAUNCH_HIT.get_center()))
	check(not main.docked and not h.visible and main.docking.phase == Docking.Phase.LIFTING, "LAUNCH releases the pad")
	for i in int(Docking.LIFT_TIME * 60) + 5:
		main._physics_process(1.0 / 60.0)
	check(main.docking.phase == Docking.Phase.FREE and main.docking.inside and c.active, "then the ship is yours, still indoors")
	c.press(5, c.to_canvas(Cockpit.ARM_HIT.get_center()))
	c.release(5)
	check(not c.armed, "no arming indoors")
	var bumps := 0
	for i in 60 * 40:
		main._physics_process(1.0 / 60.0)
		if not main.docking.leaving:
			break
	check(not main.docking.inside and main.flight.position.z < main.docking.mouth().z, "flying straight ahead takes you out of the door")
	await _test_docking(main, c)

	var art := func(p: Vector2) -> Vector2: return c.to_canvas(p)
	var drift: Vector2 = art.call(Cockpit.DRIFT_HIT.get_center())
	var arm: Vector2 = art.call(Cockpit.ARM_HIT.get_center())
	var mid: Vector2 = art.call(Cockpit.on_screen(Cockpit.LEFT) * Vector2(46, 44))
	var start: Vector2 = art.call(Vector2(160, 740))

	c.press(0, start)
	c.drag(0, start + Vector2(400, -400))
	check(main.flight.stick.x > 0.6 and main.flight.stick.y > 0.6, "left thumb steers from where it lands")
	c.press(1, drift)
	check(main.flight.drifting, "drift works while steering")
	c.tick(1.0)
	c.release(1)
	check(not main.flight.drifting and main.flight.stick.length() > 0.9, "letting go of drift keeps steering")
	c.release(0)
	check(main.flight.stick == Vector2.ZERO, "lifting the thumb stops the turn")
	c.press(0, art.call(Vector2(100, 250)))
	c.drag(0, art.call(Vector2(100, 250)) + Vector2(150, 0))
	check(main.flight.stick.x > 0.5, "the left thumb can also steer on the window")
	c.release(0)
	c.press(2, art.call(Vector2(57, 700)))
	check(main.flight.throttle > 0.8, "throttle goes up")
	c.drag(2, art.call(Vector2(57, 680)))
	check(main.flight.throttle == 1.0, "throttle goes to full")
	c.drag(2, art.call(Vector2(40, 778)))
	check(main.flight.throttle == 0.0, "throttle goes to zero")
	c.release(2)
	# The joystick comes after every control and panel, near misses too.
	var page := c.page
	for near: Vector2 in [Vector2(10, 700), Vector2(110, 735), Vector2(57, 670)]:
		c.press(2, art.call(near))
		check(c._throttle_finger == 2 and c._stick_finger < 0, "just by the throttle is the throttle (%s)" % near)
		c.release(2)
	c.press(2, art.call(Vector2(57, 700)))
	c.press(0, art.call(Vector2(60, 720)))
	check(c._stick_finger < 0, "a second thumb on the throttle does not steer")
	c.release(0)
	c.release(2)
	c.press(2, art.call(Vector2(8, 630)))
	check(c._swipe_finger == 2 and c._stick_finger < 0, "just by the left screen is the left screen")
	c.release_all()
	for glass: Vector2 in [Cockpit.on_screen(Cockpit.RADAR) * Vector2(44, 44), Cockpit.THROTTLE_READOUT.get_center()]:
		c.press(2, art.call(glass))
		check(c._stick_finger < 0, "the radar and readouts do not steer (%s)" % glass)
		c.release(2)
	c.page = page
	main.flight.throttle = 0.0
	c.press(0, art.call(c.tune_rect().get_center()))
	c.press(0, art.call(c.plus_rect(0).get_center()))
	check(is_equal_approx(main.flight.turn_speed, 1.8), "tuning panel changes the ship")
	c.press(0, art.call(c.tune_rect().get_center()))

	# The middle monitor swipes between its five pages.
	c.press(3, mid)
	c.drag(3, mid - Vector2(200, 0))
	c.release(3)
	check(c.page == 1, "swiping left shows the next screen")
	for i in 2:
		c.press(3, mid)
		c.drag(3, mid + Vector2(200, 0))
		c.release(3)
	check(c.page == 4, "swiping right goes back and wraps round")
	for i in Screens.PAGES.size():
		c.page = i
		c.queue_redraw()
		await process_frame

	# Arming is only ever by the button.
	check(not c.armed, "starts with weapons safe")
	c.press(1, art.call(Cockpit.FIRE_AT))
	check(not c.firing, "no fire button until armed")
	c.release(1)
	c.press(0, start)
	c.drag(0, start + Vector2(150, 0))
	c.press(1, arm)
	c.release(1)
	check(c.armed, "ARM button arms")
	check(main.flight.stick.x > 0.5, "arming keeps your steering")
	c.press(1, art.call(Cockpit.FIRE_AT))
	check(c.firing, "right thumb holds fire")
	c.press(2, drift)
	check(main.flight.drifting and c.firing, "drift and fire are separate buttons")
	c.release(1)
	c.tick(1.0)
	c.release(2)
	c.press(2, drift)
	c.release(2)
	check(main.flight.drifting and c.drift_locked, "a tap locks drift on")
	c.press(1, art.call(Cockpit.FIRE_AT))
	check(c.firing and main.flight.drifting, "one thumb can fire while drift is locked")
	c.release(1)
	c.press(2, drift)
	c.tick(1.0)
	c.release(2)
	check(not main.flight.drifting and not c.drift_locked, "touching DRIFT again lets go")
	c.press(2, art.call(Cockpit.MISSILE_AT))
	check(c.missile_held and not c.firing and not main.flight.drifting, "missiles have their own button")
	c.release(2)
	c.press(2, art.call(Cockpit.on_screen(Cockpit.LEFT) * Vector2(10, 60)))
	c.release(2)
	check(c.power == [3, 1, 2] or c.power == [3, 2, 1], "tapping a power column moves a pip into it")
	c.press(1, arm)
	check(not c.armed and not c.firing, "the same button disarms")
	c.release(0)

	for tall in [1920.0, 2400.0]:
		c.size = Vector2(1080, tall)
		var lowest: float = c.to_canvas(Cockpit.FIRE_AT + Vector2(0, Cockpit.FIRE_RADIUS)).y
		check(lowest <= tall and c.to_canvas(Cockpit.ARM_HIT.position).y > 0, "controls fit on screen (%d)" % tall)
		var view := c.view_rect()
		check(absf(view.get_center().y - c.to_canvas(Cockpit.AIM).y) < 1.0 and view.position.y <= 0.0
			or view.position.y > 0.0, "gunsight sits in the middle of the view (%d)" % tall)
	main._layout()

	# The fight, running inside the real scene.
	main.flight.position = Vector3(0, 0, 0)
	main.flight.basis = Basis.IDENTITY
	main.flight.throttle = 0.0
	main.flight.velocity = Vector3.ZERO
	main.combat.spawn_wave(main.flight)
	c.set_armed(true)
	var first: Combat.Pirate = main.combat.pirates[0]
	var second: Combat.Pirate = main.combat.pirates[1]
	first.position = Vector3(0, 0, -200)
	second.position = Vector3(40, 0, -200)
	main._physics_process(1.0 / 60.0)
	await process_frame
	await process_frame
	var seen: Vector2 = c._project(second.position)
	c.press(4, seen)
	c.release(4)
	check(main.combat.target == second, "tapping a pirate targets it")
	var screen: Vector2 = art.call(Cockpit.on_screen(Cockpit.RIGHT) * Vector2(30, 40))
	c.press(4, screen)
	c.release(4)
	check(Combat.PARTS[main.combat.part] == "GUNS", "tapping the target screen changes the part")
	c.press(1, art.call(Cockpit.MISSILE_AT))
	c.release(1)
	check(main.combat.ammo == Combat.MISSILES - 1, "MSL fires a missile")
	c.press(1, art.call(Cockpit.FIRE_AT))
	for i in 600:
		main._physics_process(1.0 / 60.0)
		if i % 60 == 0:
			await process_frame
	c.release(1)
	var hurt_them: bool = main.combat.pirates.size() < 2 or main.combat.pirates.any(func(p: Combat.Pirate) -> bool: return p.shield < 40.0)
	check(hurt_them, "holding FIRE in the scene damages pirates")

	await _test_feel(main, c)
	_test_combat()
	_test_size()
	_test_battle()
	_test_station_shape()
	_test_leaving()
	_test_ways_in()
	_test_hub_docking()
	_test_rings()
	_test_orbits()
	_test_traffic()
	await _test_law(main, c)
	await _test_trade(main, c)
	await _test_galaxy(main, c)
	await _test_jumps(main, c)
	await _test_taps(main, c)
	await _test_system_map(main, c)
	_test_real_ships(main)
	_test_economy()
	_test_market()
	_test_warships()
	_test_plans()
	_test_company()
	_test_settlers()
	_test_star_kinds()
	await _test_loop(main, c)
	await _test_shipyard(main, c)
	await _test_jobs(main, c)
	await _test_job_list(main, c)
	await _test_many_jobs(main)
	await _test_real_work(main, c)
	await _test_company_list(main, c)
	await _test_orders(main, c)
	await _test_travel(main)
	await _test_cruise(main, c)
	await _test_through(main, c)
	await _test_overshoot(main)
	await _test_debug(main, c)
	await _test_history(main, c)
	_test_fixed_stars()
	_test_nebulae()
	await _test_black_holes(main, c)
	await _test_milky_way(main, c)
	await _test_star_map(main)
	_test_sway(main, c)
	_test_landfall(main, c)
	_test_towns(main, c)
	_test_wild(main, c)
	_test_variety(main)
	_test_mining(main, c)
	_test_exploring(main, c)
	await _test_ranks(main, c)
	await _test_tharn(main)
	await _test_hives(main)
	await _test_alliance(main)
	await _test_ending(main)
	DirAccess.remove_absolute("user://test_tuning.cfg")
	DirAccess.remove_absolute("user://test_save.cfg")
	print("%d failed" % _failed)
	quit(1 if _failed else 0)


func fight(k: Combat, f: Flight, seconds: float, firing := false, power := [2, 2, 2]) -> void:
	for i in int(seconds * 60):
		k.step(1.0 / 60.0, f, firing, power)


## One pirate that sits still, straight ahead, and never shoots.
func dummy(k: Combat, f: Flight, at: Vector3) -> Combat.Pirate:
	var p := Combat.Pirate.new()
	p.position = at
	p.forward = (f.position - at).normalized()
	p.cooldown = 1000.0
	p.parts["ENGINES"] = 0.0
	k.pirates.append(p)
	k.target = p
	return p


## A battle run for up to `seconds`, with the pilot far off and safe.
func _watch(k: Combat, seconds: float) -> void:
	var f := Flight.new()
	f.position = Vector3(0, 3000, 0)
	k.invulnerable = true
	for i in int(seconds * 30):
		k.step(1.0 / 30.0, f, false, [2, 2, 2])
		k.events.clear()
		if not k.battle:
			return


## Size counts: what a lone small ship can and cannot do to bigger ones.
func _test_size() -> void:
	var k := Combat.new(8)
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[1, 0, 0], [0, 1, 1]])
	k.join(1)
	var bigs := k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.size > 0)
	for big: Combat.Pirate in bigs:
		for i in 3000:
			if i % 17 == 0:
				big.soak = Battle.SOAK[big.size]
			k.hit(big, 5.0 * 2.25, big.position + Vector3(0, 500, 0), "HULL")
		check(big.parts["HULL"] == big.full_hull and big.shield == big.full_shield,
			"one small fighter's guns never wear down a %s, however long they fire" % ["", "frigate", "capital ship"][big.size])
	var ship: Combat.Pirate = bigs[0]
	var turret := Battle.working(ship, Battle.TURRET, Vector3.ZERO)
	for i in 100:
		k.hit(ship, 5.0, Battle.mount_at(ship, turret), "GUNS")
	check(turret.hp == 0.0 and ship.provoked and ship.parts["HULL"] == ship.full_hull, "but they can shoot off its turrets, and it notices")
	var shield := ship.shield
	k.hit(ship, Combat.MISSILE_DAMAGE, ship.position + Vector3(0, 500, 0), "HULL", true)
	check(ship.shield < shield, "missiles get through to the shield")
	k.size_class = Combat.Class.CAPITAL
	var hull_before: float = ship.parts["HULL"]
	ship.shield = 0.0
	k.hit(ship, 100.0, ship.position + Vector3(0, 500, 0), "HULL")
	check(ship.parts["HULL"] == hull_before - 100.0, "a big ship of your own hits with everything")

	var gunship := Combat.Pirate.new()
	Combat.make_gunship(gunship)
	k = Combat.new(9)
	k.hit(gunship, 100.0, Vector3.ZERO, "HULL")
	check(is_equal_approx(gunship.shield, Combat.GUNSHIP_SHIELD - 100.0 * Combat.ARMOUR[0][1]), "a gunship's armour turns some of a fighter's fire")

	k = Combat.new(10)
	k.grand_entry = true
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[12, 1, 2], [4, 1, 0]])
	check(k.war_ships().all(func(p: Combat.Pirate) -> bool: return p.size < 2) and k.war_ships().any(func(p: Combat.Pirate) -> bool: return p.gunship),
		"capital ships are not there at first, and some of the fighters are gunships")
	var f := Flight.new()
	f.position = Vector3(0, 3000, 0)
	var seen := false
	var ran := false
	for i in int((Battle.ENTRY_AT[0] + 1.0) * 30):
		k.step(1.0 / 30.0, f, false, [2, 2, 2])
		seen = seen or k.events.any(func(e: Array) -> bool: return e[0] == "capital")
		ran = ran or k.war_ships().any(func(p: Combat.Pirate) -> bool: return p.side == 2 and p.size == 0 and p.fleeing)
		k.events.clear()
	var capitals := k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.size == 2)
	check(seen and capitals.size() == 2 and capitals[0].hold > 0.0, "then they jump in, and take a moment to bring their guns up")
	check(ran, "and the weaker side's small ships start to run")


func _test_battle() -> void:
	var k := Combat.new(5)
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[20, 3, 2], [20, 3, 2]])
	var ships := k.war_ships()
	var aboard := 0
	for p in ships:
		aboard += p.aboard
	var fighters := ships.filter(func(p: Combat.Pirate) -> bool: return p.size == 0).size()
	check(ships.size() - fighters == 10 and fighters + aboard == 40 and aboard > 0, "every ship of both fleets is there, some still in the hangars")
	_watch(k, 20.0)
	var later := 0
	for p in k.war_ships():
		later += p.aboard
	check(later < aboard, "the hangars launch them")
	_watch(k, 600.0)
	check(k.fight.decided != 0 and not k.battle, "it is fought to an end without you (%.0fs)" % k.fight.time)
	var lost := [0, 0]
	for row: Array in k.fight.losses:
		lost[row[0] - 1] += Battle.WORTH[row[1]]
	check(lost[2 - k.fight.decided] > lost[k.fight.decided - 1], "the beaten side loses more (%s)" % str(lost))
	check(k.pirates.is_empty() and k.allies.is_empty() and k.neutrals.is_empty(), "nothing is left in the sky but wrecks")

	k = Combat.new(6)
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[4, 0, 1], [0, 1, 0]])
	var ship: Combat.Pirate = k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.size == 2)[0]
	var turret := Battle.working(ship, Battle.TURRET, Vector3.ZERO)
	ship.shield = 0.0
	var guns: float = ship.parts["GUNS"]
	k.fight.damage(ship, turret.hp, Battle.mount_at(ship, turret))
	check(turret.hp == 0.0 and ship.parts["GUNS"] < guns and ship.alive(), "turrets can be knocked off a big ship")
	var held := ship.aboard
	k.hurt(ship, 1500.0, "HANGAR")
	_watch(k, 8.0)
	check(held > 0 and ship.aboard == held, "without a hangar nothing more comes out")
	k.hurt(ship, 1500.0, "ENGINES")
	check(ship.parts["ENGINES"] == 0.0, "and without engines it cannot manoeuvre")
	ship.parts["HULL"] = 0.0
	k._bury()
	check(k.wrecks.size() == 1 and k.fight.losses.filter(func(r: Array) -> bool: return r[1] == 0).size() >= held,
		"it breaks up, with the fighters still inside")

	k = Combat.new(7)
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[6, 1, 0], [6, 1, 0]], [[5, 1, 0], [0, 0, 0]])
	for p in k.war_ships():
		if p.side == 1 and p.size == 0:
			p.parts["HULL"] = 0.0
		p.aboard = 0
	k._bury()
	_watch(k, Battle.RESERVE_TAKES + 1.0)
	check(k.fight.arrived[0] == [5, 1, 0], "a side that is losing calls up its reserve")
	_test_waiting()


## Big fleets do not all fight at once: the rest wait, and jump in as ships are lost.
func _test_waiting() -> void:
	var k := Combat.new(8)
	k.grand_entry = true
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[114, 28, 14], [94, 24, 12]])
	var field := func(side: int) -> int:
		return k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.side == side).size()
	var waiting := func(side: int) -> int:
		var q: Array = k.fight.queue[side - 1]
		return q[0] + q[1] + q[2]
	var all := func(side: int) -> int:
		var n: int = field.call(side) + waiting.call(side) + k.fight.due[side - 1]
		for p in k.war_ships():
			if p.side == side:
				n += p.aboard
		return n
	check(all.call(1) == 156 and all.call(2) == 130, "every ship of a big fleet is there or waiting (%d, %d)" % [all.call(1), all.call(2)])
	var most := 0
	var before: int = waiting.call(1)
	for i in 120:
		_watch(k, 1.0)
		most = maxi(most, maxi(field.call(1), field.call(2)))
	check(most <= Battle.FIELD, "no more than %d a side are out at once (%d)" % [Battle.FIELD, most])
	var lost := [0, 0]
	for row: Array in k.fight.losses:
		lost[row[0] - 1] += 1
	check(waiting.call(1) < before, "those waiting jump in as ships are lost")
	if k.fight.decided == 0:
		check(all.call(1) + lost[0] == 156 and all.call(2) + lost[1] == 130, "and none is made up or forgotten")


func _test_combat() -> void:
	var f := Flight.new()
	f.throttle = 0.0
	var k := Combat.new()
	fight(k, f, 10.0)
	check(k.pirates.is_empty(), "no pirates until you arm")
	k.provoke()
	fight(k, f, Combat.ARRIVE_AFTER + 0.1)
	check(k.pirates.size() == 2 and k.target != null, "arming brings two pirates")
	var start := k.pirates[0].position.distance_to(f.position)
	fight(k, f, 4.0)
	check(k.pirates[0].position.distance_to(f.position) < start - 100.0, "pirates close in")
	fight(k, f, 12.0)
	check(k.shield < 100.0 or k.hull < 100.0, "pirates hit a ship that sits still")

	k = Combat.new()
	var p := dummy(k, f, Vector3(10, 0, -150))
	check(k.aim(f).x > 0.05, "aim assist bends shots onto a pirate near the nose")
	p.position = Vector3(80, 0, -150)
	check(k.aim(f).is_equal_approx(f.forward()), "aim assist ignores one far off the nose")
	p.position = Vector3(0, 0, -150)
	fight(k, f, 0.6, true)
	check(p.shield < 40.0, "shots hit and wear down shields")
	fight(k, f, 8.0, true)
	check(k.pirates.is_empty() and k.countdown > 0.0, "shooting destroys a pirate and the next wave is on the way")

	k = Combat.new()
	p = dummy(k, f, Vector3(0, 0, -150))
	k.part = Combat.PARTS.find("GUNS")
	p.shield = 0.0
	k.hurt(p, 30.0, "GUNS")
	check(p.parts["GUNS"] == 0.0 and p.alive(), "guns can be destroyed without killing the ship")
	p.cooldown = 0.0
	fight(k, f, 3.0)
	check(k.shots.is_empty() and k.shield == 100.0, "a pirate without guns cannot shoot")

	k = Combat.new()
	p = dummy(k, f, Vector3(0, 0, -200))
	check(k.launch(f) and not k.launch(f), "missiles have a reload time")
	fight(k, f, 3.0)
	check(p.shield == 0.0 and p.parts["HULL"] < 80.0, "a missile homes in and hits")
	k.ammo = 0
	check(not k.launch(f), "missiles run out")

	k = Combat.new()
	k.hurt_player(60.0)
	fight(k, f, 4.0, false, [1, 4, 1])
	var fast := k.shield
	k = Combat.new()
	k.hurt_player(60.0)
	fight(k, f, 4.0, false, [4, 0, 2])
	check(fast > 60.0 and k.shield == 40.0, "shield power sets how fast shields come back")
	k = Combat.new()
	fight(k, f, 2.0, true, [0, 4, 2])
	var weak := k.energy
	k = Combat.new()
	fight(k, f, 2.0, true, [4, 0, 2])
	check(k.energy > weak + 20.0, "weapon power keeps the guns charged")
	var quick := Flight.new()
	quick.throttle = 1.0
	quick.boost = 1.3
	run(quick, 5.0)
	check(quick.velocity.length() > quick.top_speed * 1.25, "engine power makes the ship faster")

	k = Combat.new()
	k.provoke()
	fight(k, f, Combat.ARRIVE_AFTER + 0.1)
	k.hurt_player(500.0)
	check(k.lost > 0.0 and k.pirates.is_empty(), "losing the ship ends the fight")
	fight(k, f, Combat.RESPAWN_AFTER + Combat.NEXT_WAVE_AFTER + 0.2)
	check(k.hull == 100.0 and k.wave == 1 and k.pirates.size() == 2, "you get a new ship and the same wave again")


## Where the pilot sits on the claimed pad, wherever the drum has carried it.
func _on_pad(main: Node) -> Vector3:
	var d: Docking = main.docking
	return d.mouth() + d.turn() * (d.shape().pad_at(d.pad) + d.shape().pad_up(d.pad) * Docking.PARK_HEIGHT)


## Flies at the entrance for up to the given time; returns true if the ship ends up docked.
func approach(main: Node, from: Vector3, throttle: float, seconds: float) -> bool:
	main.flight.position = from
	main.flight.basis = Basis(Vector3.UP, PI)
	main.flight.velocity = Vector3(0, 0, throttle * main.flight.top_speed)
	main.flight.throttle = throttle
	for i in int(seconds * 60):
		main._physics_process(1.0 / 60.0)
		if main.docked:
			return true
	return false


func _test_docking(main: Node, c: Controls) -> void:
	var front: Vector3 = main.docking.mouth() + Vector3(0, 0, -60)
	main.docking.traffic.ships.clear()
	check(not approach(main, front, 0.3, 4.0), "the door stays shut without clearance")
	check(main.flight.position.z < main.docking.mouth().z, "and the ship bounces off it")
	main.flight.position = front
	c.press(5, c.to_canvas(Cockpit.DOCK_HIT.get_center()))
	c.release(5)
	check(main.docking.cleared, "REQUEST DOCK gives clearance")
	check(not approach(main, front, 1.0, 1.0) and main.flight.position.z < main.docking.mouth().z, "coming in too fast is turned away")
	main.combat.spawn_wave(main.flight)
	var wave: int = main.combat.wave
	c.set_armed(true)
	check(approach(main, front, 0.33, 30.0), "a slow approach ends parked on a pad")
	check(main.flight.position.is_equal_approx(_on_pad(main)) and main.docking.traffic.taken(main.docking.pad), "on a pad kept for you")
	check(not c.armed and main.combat.pirates.is_empty() and main.combat.wave == wave - 1, "docking ends the fight and disarms")
	main.launch()
	check(main.docking.phase == Docking.Phase.LIFTING, "and you can launch again")
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.flight.position = main.docking.mouth() + Vector3(0, 0, -900)
	main._physics_process(1.0 / 60.0)
	c.set_armed(true)
	check(main.combat.countdown < 0.0, "pirates stay away from the station")
	main.flight.position = main.docking.mouth() + Vector3(0, 0, -5000)
	main._physics_process(1.0 / 60.0)
	check(main.combat.countdown > 0.0, "and find you once you are clear of it, still armed")
	c.set_armed(false)
	main.combat.leave()
	main.combat.wave = 0
	await process_frame


## Every hub's rings are a part that turns, and are solid where they now are.
func _test_rings() -> void:
	var wheels := 0
	var follows := 0
	for faction in [-1, 0, 1, 2, 3, 4]:
		var port := Port.of(Port.Kind.HUB, faction)
		var node := port.node()
		var wheel := node.get_node_or_null("Model/Wheel")
		if wheel != null and not wheel.find_children("*", "MeshInstance3D", true, false).is_empty():
			wheels += 1
		node.free()
		# A corner of the ring, well clear of the hull, and the same spot a turn later.
		var at := Vector3.ZERO
		for p: Vector3 in port._wheel_tris:
			if Vector2(p.x, p.y).length() > Vector2(at.x, at.y).length():
				at = p
		var moved := Basis(Vector3.BACK, 1.0) * (at + Vector3(at.x, at.y, 0).normalized())
		if Vector2(at.x, at.y).length() > 1000.0 and port.push(moved, 3.0, 1.0).length() > 1.0:
			follows += 1
	check(wheels == 6, "every hub design has rings that can turn (%d of 6)" % wheels)
	check(follows == 6, "and they are solid where they have turned to (%d of 6)" % follows)
	var d := Docking.new()
	var f := Flight.new()
	d.step(15.0, f)
	check(is_equal_approx(d.ring, PI / 2.0), "a quarter turn every fifteen seconds")


## Coming into a hub the ship keeps level with the entrance, not with the drum's
## turning floor. It only rolls onto the floor as it sets down, and off it as it
## takes off.
func _test_hub_docking() -> void:
	var tilt_coming := 0.0
	var tilt_leaving := 0.0
	var tilt_heading_in := 0.0
	var worst_jump := 0.0
	var all_parked := true
	# One pad on each side of the drum, the ceiling included, and the drum at several turns.
	for side in Port.Drum.FACES:
		var d := Docking.new()
		d.traffic.ships.clear()
		d.system.places["kestrel"]["design"] = Port.of(Port.Kind.HUB, Faction.Culture.COMBINE)
		d.traffic.use(d.shape())
		for i in d.shape().pad_count():
			if i != 24 + side:
				d.traffic.claim([i])
		d.spin = side * 0.7
		var f := Flight.new()
		f.throttle = 0.35
		f.position = d.mouth() + Vector3(70, 20, -40)
		f.basis = Basis(Vector3.UP, PI)
		f.velocity = Vector3(0, 0, 30)
		d.cleared = true
		var result := ""
		for i in 3000:
			f.step(1.0 / 60.0)
			result = d.step(1.0 / 60.0, f)
			tilt_coming = maxf(tilt_coming, absf(f.basis.x.y))
			if result == "taken":
				break
		var time := 0.0
		while result != "docked" and time < 20.0:
			var was := f.basis.get_rotation_quaternion()
			result = d.step(1.0 / 60.0, f)
			time += 1.0 / 60.0
			worst_jump = maxf(worst_jump, was.angle_to(f.basis.get_rotation_quaternion()))
			if time < Docking.APPROACH_TIME * 0.55:
				# The far edge of the doorway as seen on screen: level means no roll.
				tilt_heading_in = maxf(tilt_heading_in, absf(f.basis.x.y))
		var want := d.turn() * d.park_basis(d.pad)
		all_parked = all_parked and result == "docked" and d.pad == 24 + side and f.basis.is_equal_approx(want)
		for i in 60:
			d.step(1.0 / 60.0, f)
		d.release(f)
		time = 0.0
		while result != "released" and time < 10.0:
			var was := f.basis.get_rotation_quaternion()
			result = d.step(1.0 / 60.0, f)
			time += 1.0 / 60.0
			worst_jump = maxf(worst_jump, was.angle_to(f.basis.get_rotation_quaternion()))
		for i in 120:
			f.step(1.0 / 60.0)
			result = d.step(1.0 / 60.0, f)
			tilt_leaving = maxf(tilt_leaving, maxf(absf(f.basis.x.y), 1.0 - f.basis.y.y))
	check(tilt_coming < 0.01, "flying into a hub off centre, the entrance stays level (%.3f)" % tilt_coming)
	check(tilt_heading_in < 0.01, "and still does once the hub takes over (%.3f)" % tilt_heading_in)
	check(all_parked, "the ship still sets down square on any pad, floor or ceiling")
	check(tilt_leaving < 0.01, "taking off, it is level with the exit again (%.3f)" % tilt_leaving)
	check(worst_jump < 0.05, "and rolls on and off the floor smoothly (%.3f rad in a frame)" % worst_jump)


## Flying out of the door sets off no warning, at any speed; coming back uncleared does.
func _test_leaving() -> void:
	for speed: float in [1.0, 0.25, 0.05]:
		var d := Docking.new()
		var f := Flight.new()
		d.park(f)
		d.release(f)
		var heard: Array = []
		for i in 60 * 200:
			d.traffic.ships.clear()
			if d.phase == Docking.Phase.FREE:
				f.throttle = speed
				f.step(1.0 / 60.0)
			var result := d.step(1.0 / 60.0, f)
			if result in ["shut", "fast", "bumped", "exited"]:
				heard.append(result)
			if f.position.z - d.mouth().z < -60.0:
				break
		check(heard == ["exited"] and not d.leaving, "leaving at %d%% throttle sets off no warning (%s)" % [roundi(speed * 100.0), heard])
		f.position = d.mouth() + Vector3(0, 0, -2.0)
		f.velocity = Vector3(0, 0, 20)
		check(d.step(1.0 / 60.0, f) == "shut", "and coming back uncleared is still turned away")


func _test_station_shape() -> void:
	var d := Docking.new()
	var f := Flight.new()
	d.traffic.ships.clear()
	var shape := d.shape()
	f.position = d.mouth() + Vector3(shape.door.x + 8.0, 0, -2.0)
	check(d.step(0.0, f) == "bumped", "the face of the station is solid")
	# Head on into its side: no way through.
	var middle := shape.bounds.get_center().z
	f.position = d.mouth() + Vector3(shape.bounds.end.x + 30.0, 0, middle)
	var hit := false
	for i in 2000:
		f.position.x -= 1.0
		if d.step(0.0, f) == "bumped":
			hit = true
			break
		if f.position.x < d.mouth().x:
			break
	check(hit, "so is its side")
	d.inside = true
	f.position = d.mouth() + Vector3(Port.HALL_HALF - 2.0, 0, 300)
	check(d.step(0.0, f) == "bumped" and shape.within(f.position - d.mouth()), "so are the hangar walls")
	f.position = d.mouth() + Vector3(0, Port.FLOOR - 1.0, 300)
	d.step(0.0, f)
	check(f.position.y - d.mouth().y >= Port.FLOOR + 2.9, "and the deck")
	d.inside = false
	f.position = d.mouth() + Vector3(0, 0, -Docking.HAIL_RANGE - 10.0)
	check(not d.hail(f), "too far away to ask for docking")


## Every design can be flown into, and a slim one's hangar is solid from outside.
func _test_ways_in() -> void:
	var blocked := []
	var open := []
	for faction in 5:
		var designs: Array = [Port.of(Port.Kind.STATION, faction, 0), Port.of(Port.Kind.STATION, faction, 1), Port.of(Port.Kind.HUB, faction)]
		designs.append_array(Port.TYPES.map(func(type: String) -> Port: return Port.typed(faction, type)))
		for design: Port in designs:
			for z in range(-400, 1, 4):
				if design.push(Vector3(0, 0, z), Docking.SHIP_SIZE).length() > 0.001:
					blocked.append("%d/%d" % [faction, design.kind])
					break
			if design.hub():
				continue
			for x in [-1.0, 1.0]:
				if design.push(Vector3(x * (Port.HALL_HALF + 1.0), 0, 400), Docking.SHIP_SIZE).x * x <= 0.0:
					open.append("%d" % faction)
	check(blocked.is_empty(), "nothing solid stands across any way in %s" % [blocked])
	check(open.is_empty(), "every station's hangar walls are solid from outside %s" % [open])


## A long spell of station traffic: pads are never shared and ships keep moving.
func _test_traffic() -> void:
	var t := Traffic.new(3)
	var shared := false
	var lowest := 999
	var highest := 0
	var through := false
	for i in 15 * 60 * 30:
		t.step(1.0 / 15.0)
		var used := {}
		for ship in t.ships:
			if ship.pad >= 0:
				shared = shared or used.has(ship.pad)
				used[ship.pad] = true
			var p: Vector3 = ship.position
			if ship.state != Traffic.State.AWAY and p.z > 0.0 and not Port.usual(false).within(p):
				through = true
		lowest = mini(lowest, t.moving())
		highest = maxi(highest, t.moving())
	print("ships moving: between %d and %d" % [lowest, highest])
	check(not shared, "no two ships share a pad")
	check(lowest >= 2, "something is always coming or going")
	check(not through, "no ship flies through a wall")


func _test_feel(main: Node, c: Controls) -> void:
	var sound: Sound = main.sound
	main.combat.leave()
	main.combat.repair()
	main.combat.lost = 0.0
	main.flight.velocity = Vector3.ZERO
	main.combat.wave = 0
	c.damage.clear()
	main.flight.position = Vector3.ZERO
	main.flight.throttle = 0.0
	sound.played.clear()
	sound._last.clear()
	c.set_armed(false)
	c.set_armed(true)
	check(sound.played.has("arm"), "arming makes a sound")
	main.combat.spawn_wave(main.flight)
	for p in main.combat.pirates:
		p.cooldown = 1000.0
	main._physics_process(1.0 / 60.0)
	check(sound.mood == "fight" and sound.played.has("warning"), "pirates arriving change the music")
	c.firing = true
	main._physics_process(0.2)
	c.firing = false
	check(sound.played.has("gun"), "the guns are heard")
	main.combat.hurt_player(10.0, Vector3.RIGHT)
	main._physics_process(1.0 / 60.0)
	check(sound.played.has("shield_hit") and c.damage.shield_glow > 0.0 and c.damage.hits.size() == 1,
		"a hit on the shield shows and sounds")
	check(c.damage.trauma > 0.0 and c.to_canvas(Cockpit.ARM_HIT.position) == c.art_origin() + Cockpit.ARM_HIT.position * c.art_scale(),
		"the cockpit shakes but the buttons stay put")
	main.combat.hurt_player(160.0, Vector3.LEFT)
	main._physics_process(1.0 / 60.0)
	check(sound.played.has("hull_hit") and sound.played.has("shield_down") and c.damage.sparks.size() > 0,
		"a hit on the hull throws sparks")
	check(c.damage.low(main.combat) and c.damage.cracks == 1 and sound.played.has("alarm"), "low hull cracks the glass and sounds the alarm")
	main.combat.hurt_player(500.0)
	main._physics_process(1.0 / 60.0)
	check(sound.played.has("lost") and c.damage.blackout > 0.5, "losing the ship whites out")
	main.tuning.values["sound"] = 0.0
	main._physics_process(1.0 / 60.0)
	var guns: int = sound.played["gun"]
	sound.play("gun")
	check(sound.played["gun"] == guns, "sound can be turned off")
	main.tuning.values["sound"] = 8.0
	for i in 400:
		main._physics_process(1.0 / 60.0)
	check(c.damage.hits.is_empty() and c.damage.trauma == 0.0 and c.damage.cracks == 0, "the effects clear away")
	main.dock()
	main._physics_process(1.0 / 60.0)
	check(sound.mood == "hangar", "the hangar has its own music")
	main.launch()
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.flight.position = Vector3.ZERO
	c.set_armed(false)
	main.combat.leave()
	await process_frame


func _test_economy() -> void:
	var e := Economy.new(5)
	var here := e.price("kestrel", 0)
	check(here < e.price("picket", 0), "food is cheap at Kestrel and dear at Picket Rock")
	check(e.price("picket", 1) < e.price("kestrel", 1), "ore is the other way round")
	var money := e.credits
	var got := e.buy(0)
	check(got == Economy.LOT and e.cargo[0] == got and e.credits < money and e.price("kestrel", 0) >= here, "buying fills the hold and raises the price")
	while e.buy(0) > 0:
		pass
	check(e.used() <= e.hold() and e.credits >= 0, "never more than the hold or the purse allows")
	var carried := e.cargo[0]
	money = e.credits
	e.arrive("picket")
	e.sell(0, carried)
	check(e.cargo[0] == 0 and e.credits > money, "selling where it is short pays")
	e = Economy.new(5)
	var job: Economy.Job = e.boards["kestrel"][0]
	check(job.kind == "HAUL" and e.take(0) == "" and e.used() == job.size, "a hauling job takes up hold space")
	money = e.credits
	check(e.complete(job).is_empty() and e.jobs.size() == 1, "it cannot be handed in before you get there")
	e.arrive("picket")
	check(e.credits == money and e.jobs.size() == 1 and e.can_complete(job), "docking does not hand it in for you")
	var standing: float = e.law.standing[Law.OWNERS.picket]
	var told := e.complete(job)
	check(not told.is_empty() and e.jobs.is_empty() and e.credits == money + job.pay, "COMPLETE pays")
	check(told.has("DRIFT CLANS REPUTATION +%d" % job.rep), "and names the faction in full")
	check(e.law.standing[Law.OWNERS.picket] == standing + job.rep, "and earns reputation")
	var rush := Economy.Job.new()
	rush.kind = "RUSH"
	rush.size = 2
	rush.left = 5.0
	e.jobs.append(rush)
	e.tick(6.0)
	check(e.jobs.is_empty(), "a rush job can run out of time")
	var hunt := Economy.Job.new()
	hunt.kind = "HUNT"
	hunt.size = 2
	hunt.pay = 80
	e.jobs.append(hunt)
	money = e.credits
	hunt.system = e.system
	e.port = "kestrel"
	e.killed()
	e.killed()
	check(hunt.done and e.jobs.size() == 1 and e.credits == money + 2 * Economy.KILL_PAY, "kills pay salvage, and meet a hunt's goal")
	e.complete(hunt)
	check(e.jobs.is_empty() and e.credits == money + 2 * Economy.KILL_PAY + 80, "the hunt pays when handed in")
	e.loot.clear()
	var finds := 0
	for i in 400:
		var one := Economy.Job.new()
		one.kind = "FETCH"
		one.system = e.system
		one.done = true
		e._add_bonus(one)
		e.cargo.fill(0)          ## an empty hold for whatever it pays
		e.jobs.append(one)
		e.complete(one)
	finds = e.loot.size()
	check(finds > 40 and finds < 130, "a job now and then turns up a rare find (%d in 400)" % finds)
	var paid := Economy.Job.new()
	paid.system = e.system
	paid.done = true
	paid.kind = "SCAN"
	paid.bonus = "ORE"
	paid.bonus_count = 3
	e.jobs.append(paid)
	e.cargo.fill(0)
	e.cargo[0] = e.hold() - 2
	check(e.complete(paid).is_empty() and e.jobs.has(paid), "goods are not paid into a full hold")
	e.cargo.fill(0)
	var news := e.complete(paid)
	check(e.cargo[1] == 3 and news.has("IN YOUR HOLD: 3 ORE"), "a job can pay out trade goods")
	paid.bonus = "STAR GEM"
	var back_again := Economy._job(Economy._row(paid))
	check(back_again.bonus == "STAR GEM" and back_again.extra() == "STAR GEM", "and its reward is saved")
	e.cargo.fill(0)
	money = e.credits
	var thing: String = e.loot[0]
	check(e.sell_loot(0) == Economy.loot_price(thing) and e.credits == money + Economy.loot_price(thing), "which can be sold")
	e.loot.clear()
	e.credits = 700
	check(e.upgrade("HOLD") and e.hold() == 20 and e.credits == 100 and not e.upgrade("GUNS"), "upgrades cost money")
	e.cargo[2] = 3
	e.levels["GUNS"] = 1
	e.save("user://test_save2.cfg")
	var back := Economy.new(9)
	back.load_save("user://test_save2.cfg")
	check(back.credits == 100 and back.cargo[2] == 3 and back.levels["GUNS"] == 1 and back.hold() == 20, "progress is saved")
	DirAccess.remove_absolute("user://test_save2.cfg")
	back.lose_ship()
	check(back.used() == 0 and back.credits == 90, "losing the ship loses the cargo and a tenth of your money")


## Buy, fly to the outpost, be ambushed, dock, sell, come home.
func _test_market() -> void:
	# Nothing comes from nowhere: with no works, a shelf only empties.
	var idle := Market.new()
	idle.ships.clear()
	for p: Market.Place in idle.systems[-1].places:
		p.make.fill(0.0)
	var before: float = idle.shelf(-1, "kestrel")[Industry.FOOD] + idle.shelf(-1, "picket")[Industry.FOOD]
	for i in 30:
		idle.step(60.0)
	var after: float = idle.shelf(-1, "kestrel")[Industry.FOOD] + idle.shelf(-1, "picket")[Industry.FOOD]
	check(after < before - 20.0 and after >= 0.0, "shelves do not refill by themselves (%.0f food, then %.0f)" % [before, after])
	# Factories need what goes into them.
	var market := Market.new()
	market.ships.clear()
	var rock := market.place(-1, "picket")
	rock.make.fill(0.0)
	rock.make[Industry.METAL] = 5.0
	rock.stock[Industry.ORE] = 0.0
	rock.stock[Industry.METAL] = 0.0
	rock.use.fill(0.0)
	market.place(-1, "kestrel").make.fill(0.0)
	market.place(-1, "kestrel").stock[Industry.ORE] = 0.0
	market.step(60.0)
	check(rock.stock[Industry.METAL] < 0.01, "a smelter with no ore makes no metal")
	rock.stock[Industry.ORE] = 30.0
	market.step(60.0)
	check(rock.stock[Industry.METAL] > 2.0 and rock.stock[Industry.ORE] < 25.0, "given ore, it turns it into metal")

	var atlas := Atlas.new(11)
	var whole := Market.new(atlas)
	var count := 0
	for i in 6 * 60:
		whole.step(60.0)
	var short := PackedStringArray()
	for good in Industry.COUNT:
		var asked := whole.used[good] + whole.unmet[good]
		if asked > 0.0 and whole.unmet[good] / asked > 0.25:
			short.append("%s %d%%" % [Economy.GOODS[good][0], roundi(100.0 * whole.unmet[good] / asked)])
		check(whole.made[good] > 0.0, "%s is made somewhere" % Economy.GOODS[good][0])
	check(short.is_empty(), "after six hours the galaxy still gets what it needs (%s)" % ", ".join(short))
	for sys: Market.Sys in whole.systems.values():
		for p in sys.places:
			for good in Industry.COUNT:
				if p.stock[good] < -0.01 or p.stock[good] > 600.0:
					count += 1
	check(count == 0, "no shelf runs below empty or piles up without end")
	var kept := whole.pack()
	var again := Market.new(Atlas.new(11))
	again.unpack(kept)
	var home: int = atlas.home()
	check(absf(again.shelf(home, "kestrel")[0] - whole.shelf(home, "kestrel")[0]) < 0.01, "shelves are saved")


func _test_warships() -> void:
	var atlas := Atlas.new(11)
	var h := History.new(atlas)
	h.begin(0.0)
	var market := Market.new(atlas)
	market.history = h
	market.ships.clear()
	h.yards = true
	var sim := atlas.sim
	var f: Faction = sim.factions[atlas.holder(atlas.home())]
	check(f.navy.size() > 0 and absf(Warship.total(f.navy) - f.ships) < 0.01, "a navy is so many ships, each built somewhere")
	var yard := market.yard(atlas.home())
	check(yard != null, "home has a shipyard")
	f.build_rate = 100.0
	for good: int in Industry.WARSHIP:
		yard.stock[good] = 0.0
	var had := f.navy.size()
	market._build(market.systems[atlas.home()], 30.0)
	check(f.navy.size() == had and market.yard_short(atlas.home()) >= 0, "with no goods, no warship is built")
	for good: int in Industry.WARSHIP:
		yard.stock[good] = 10000.0
	market._build(market.systems[atlas.home()], 30.0)
	check(f.navy.size() > had and yard.stock[Industry.HULL] < 10000.0, "given them, the yard builds (%d ships)" % (f.navy.size() - had))
	check(f.navy[-1].yard == atlas.home(), "and the ship remembers where")
	var total := h.navy(f.id)
	var saved := sim.to_state()
	sim.from_state(saved)
	check(h.navy(f.id) == total, "navies are saved ship by ship")
	saved.erase("navies")
	saved.erase("hulls")
	sim.from_state(saved)
	check(absf(Warship.total(sim.factions[f.id].navy) - sim.factions[f.id].ships) < 0.01 and sim.factions[f.id].navy.size() > 0,
		"an older save's numbers become ships")


func _test_plans() -> void:
	var atlas := Atlas.new(11)
	var h := History.new(atlas)
	h.begin(0.0)
	var market := Market.new(atlas)
	market.attach(h)
	var sim := atlas.sim
	check(h.yards and sim.value.size() > 100, "the powers know what stands where")
	# Short of something, a power builds for it.
	var f: Faction = sim.factions[atlas.holder(atlas.home())]
	f.money = 1000.0
	for good in Industry.COUNT:
		market._wanted[f.id * Industry.COUNT + good] = 100.0
		market._short[f.id * Industry.COUNT + good] = 60.0 if good == Industry.MEDICINE else 0.0
	var ships := market.ships.size()
	market._provide(f)
	var built := []
	for id: int in market.systems:
		for p: Market.Place in market.systems[id].places:
			if not p.sites.is_empty():
				built.append([id, p.id, p.sites[0].works])
				check(p.added.is_empty(), "it takes time to put up")
				for good: int in Industry.MODULE_NEEDS:
					p.stock[good] = 100.0
				market._construct(market.systems[id], p, Industry.FACTION_SITE_TIME)
	check(built.size() == 1 and Industry.WORKS[built[0][2]].makes == Industry.MEDICINE and f.money < 1000.0,
		"short of medicine, it puts up a lab")
	check(market.ships.size() + market.builds.size() > ships, "with ships ordered to serve it")
	# The fighting wrecks stations, and they are rebuilt.
	var at: int = built[0][0]
	if at == atlas.home():
		at = market.systems.keys().filter(func(id: int) -> bool: return id != atlas.home() and sim.value.get(id, 0.0) > 0.0)[0]
	var worth: float = sim.value[at]
	market.wreck(at)
	var hit: Array = market.systems[at].places.filter(func(p: Market.Place) -> bool: return p.damage > 0.0)
	check(hit.size() == 1 and sim.value[at] < worth, "a wrecked station's works are worth nothing to anyone")
	var again := Market.new(Atlas.new(11))
	again.unpack(market.pack())
	check(again.damage(at, hit[0].id) == 1.0 and again.place(built[0][0], built[0][1]).works.has(built[0][2]),
		"new works and wrecks are saved")
	var p: Market.Place = hit[0]
	p.stock[Industry.HULL] = 200.0
	market._repair(p, 60.0)
	check(p.damage < 0.01, "hull parts rebuild it")
	p.damage = 1.0
	p.stock[Industry.HULL] = 0.0
	market._repair(p, Industry.REPAIR_UNAIDED + 1.0)
	check(p.damage == 0.0, "and survivors manage in the end without")
	# War goes after supply lines with real ships.
	sim.yards_outside = true
	for turn in 400:
		if sim.raids.is_empty():
			sim.step()
	check(not sim.raids.is_empty(), "at war, raiders are sent out")
	var raid: GalaxySim.Fleet = sim.raids[0]
	var navy := h.navy(raid.faction)
	check(raid.hulls.size() > 0 and navy[0] >= raid.hulls.size(), "they are corvettes of the navy")
	market.plan()
	var ship: Market.Ship = market.ships.values()[0]
	ship.dest = raid.target
	check(market._risk(ship) == Market.RAID_LOSS, "and ships there are far more likely lost")
	var saved := sim.to_state()
	var count := sim.raids.size()
	sim.from_state(saved)
	check(sim.raids.size() == count and sim.raids[0].hulls.size() > 0, "raiders are saved")


## Settlers go out, the goods are hauled to them, and only then is the system settled.
func _test_star_kinds() -> void:
	var atlas := Atlas.new(5)
	var find := func(name: String) -> int:
		for i in atlas.stars.size():
			if atlas.star(i).name == name:
				return i
		return -1
	var giant: int = atlas.nearest(Vector3(-463, -78, -167))
	var sirius: int = find.call("Sirius")
	var alpha: int = find.call("Alpha Centauri")
	check(atlas.kind(giant).kind == "RED_SUPERGIANT" and atlas.kind(sirius).kind == "A", "real stars are the kind they really are")
	var sun := func(id: int) -> Dictionary:
		return atlas.layout(id).filter(func(p: Dictionary) -> bool: return p.name == "sun")[0]
	var big: float = sun.call(giant).radius
	check(big > 3.0 * 1.496e11 and atlas.layout(giant).all(func(p: Dictionary) -> bool:
		return p.parent != "sun" or p.kind == "gate" or p.distance > big), "a giant is its real size, and nothing circles inside it")
	var far: Array = atlas.layout(alpha).filter(func(p: Dictionary) -> bool: return p.name == "sun2")
	check(far.size() == 1 and far[0].distance > 8000.0 * 1.496e11, "a far companion is at its real distance")
	var economy := Economy.new(5)
	var wild: int = atlas.stars.size()
	economy.travel(wild)
	var again := Economy.new(6)
	economy.save("user://test_kinds.cfg")
	again.load_save("user://test_kinds.cfg")
	check(again.visited.has(wild), "where you have been is kept")


func _test_settlers() -> void:
	var atlas := Atlas.new(5)
	var history := History.new(atlas)
	history.begin(0.0)
	var market := Market.new(atlas)
	market.history = history
	market.attach(history)
	var sim := history.sim
	sim.colonies.clear()
	var star := -1
	var founder := -1
	for f in sim.factions:
		for s in sim.map.owned_by(f.id):
			for l in s.links:
				if star < 0 and not atlas.settled(l) and sim.map.stars[l].owner == -1 and maxf(sim.map.stars[l].food, sim.map.stars[l].ore) > 0.5:
					star = l
					founder = f.id
	sim.colonies.append({"star": star, "faction": founder, "turn": sim.month})
	market._send_settlers()
	var site := market.place(star, "kestrel")
	check(site != null and site.sites.size() == 1 and site.want[Industry.HULL] > 0.0 and not atlas.settled(star),
		"a colony starts as a site that asks for goods")
	market._construct(market.systems[star], site, 60.0)
	check(not atlas.settled(star), "and does not stand without them")
	var board := Economy.new(5)
	board.market = market
	board.system = market.systems[star].links[0]
	check(board._around().all(func(row: Array) -> bool: return atlas.settled(row[0])), "no work is posted out to a site nobody can dock at")
	for good: int in Industry.COLONY_NEEDS:
		site.stock[good] = Industry.COLONY_NEEDS[good]
	history.advance(10.0)
	market._construct(market.systems[star], site, Industry.FACTION_SITE_TIME + 1.0)
	history.player_at = star
	history.advance(11.0)
	check(sim.map.stars[star].owner == founder and not atlas.settled(star), "it does not open up round the pilot")
	history.player_at = -1
	history.advance(12.0)
	check(atlas.settled(star) and atlas.holder(star) == founder and not atlas.gates(star).is_empty()
		and atlas.gates(atlas.gates(star)[0]).has(star), "once built it is theirs, with gates both ways")
	check(site.sites.is_empty() and market.place(star, "picket") != null and atlas.ports(star).size() == 2,
		"with a station and a rock, and no site left")
	var given := sim.map.stars[star].title()
	check(given != sim.map.stars[star].name and sim.map.stars[star].given == given,
		"its settlers have named it (%s is now %s)" % [sim.map.stars[star].name, given])
	var chart := StarMap.new()
	chart.atlas = atlas
	chart.history = history
	chart.here = atlas.home()
	for asked: String in [given.to_upper(), sim.map.stars[star].name.to_upper()]:
		chart.search(asked)
		check(chart.found.filter(func(row: Array) -> bool: return row[0] == star and row[2] == given.to_upper()).size() == 1,
			"and a search for %s finds it, once" % asked)
	chart.free()
	var taken: Array = []
	for i in 200:
		taken.append(SettlerNames.pick(5, 7, Faction.Culture.CHOIR, taken))
	check(taken.size() == 200 and range(200).all(func(i: int) -> bool: return taken.find(taken[i]) == i),
		"no two systems are given the same name")
	var own := market.ships.values().filter(func(s: Market.Ship) -> bool: return s.home == star).size()
	own += market.builds.filter(func(b: Market.Build) -> bool: return b.home == star).size()
	check(own > 0, "and ships ordered for it (%d)" % own)

	var packed := history.pack(20.0, 0.0)
	var shelves := market.pack()
	var again := Atlas.new(5)
	var later := History.new(again)
	later.unpack(packed, 20.0, 0.0)
	var reopened := Market.new(again)
	reopened.history = later
	reopened.unpack(shelves)
	check(again.settled(star) and again.gates(star) == atlas.gates(star)
		and reopened.place(star, "kestrel").works == market.place(star, "kestrel").works, "and it is still there after a save")
	check(again.star(star).title() == given, "under the same name")
	packed.erase("names")
	var old := Atlas.new(5)
	History.new(old).unpack(packed, 20.0, 0.0)
	check(old.star(star).given != "", "and one settled before systems were named gets one")


func _test_company() -> void:
	var atlas := Atlas.new(11)
	var h := History.new(atlas)
	h.begin(0.0)
	var home: int = atlas.home()
	var market := Market.new(atlas)
	var e := Economy.new(3)
	e.system = home
	e.port = "kestrel"
	e.join(market)
	market.attach(h)
	e.credits = 100
	check(e.buy_ship(Market.Job.FREIGHTER) != "" and market.own_ships().is_empty(), "a trader of your own costs money")
	e.credits = 100000
	check(e.buy_ship(Market.Job.FREIGHTER) == "" and e.buy_ship(Market.Job.MINER) == "" and market.own_builds().size() == 2
		and market.own_ships().is_empty(), "a trader and a miner are ordered from a shipyard")
	var order: Market.Build = market.own_builds()[0]
	check(market.building(order).contains(atlas.stars[order.yard].name.to_upper()), "which you can follow (%s)" % market.building(order))
	var kept := Market.new(atlas)
	kept.unpack(market.pack())
	check(kept.own_builds().size() == 2, "orders are saved")
	for i in 600:
		market.tick(2.0, home)
	check(market.own_builds().is_empty() and market.own_ships().size() == 2
		and market.own_ships().all(func(s: Market.Ship) -> bool: return s.captain != ""), "and in a few minutes they fly out, each with a captain")
	# A yard with nothing on its shelves makes you wait for the goods.
	var dry := market.order_ship(home, "kestrel", Market.Job.FREIGHTER, true)
	for good: int in Industry.CIVIL_SHIP:
		market.place(dry.yard, dry.port).stock[good] = 0.0
	market._work_yards()
	check(dry.done < 0.0 and market.building(dry).contains("WAITS FOR"), "a yard without the goods waits for them")
	market.clock += Industry.SCRAPED_TOGETHER
	market._work_yards()
	check(dry.done > market.clock, "but not for ever")
	market.builds.erase(dry)
	check(e.found_station(home) == "" and e.found_station(home) != "", "one station of yours to a system")
	atlas.extra = e.outposts.duplicate(true)
	check(atlas.ports(home).any(func(p: Dictionary) -> bool: return p.id == "picket9")
		and atlas.layout(home).any(func(p: Dictionary) -> bool: return p.name == "picket9"), "it has its place in the system")
	var mine := market.place(home, "picket9")
	check(mine.sites.size() == 1 and mine.works.is_empty() and mine.want[Industry.METAL] >= 40.0, "a building site asks for its goods")
	e.port = "picket9"
	for good: int in Industry.STATION_NEEDS:
		mine.stock[good] = 100.0
	market._construct(market.systems[home], mine, Industry.STATION_TIME - 10.0)
	check(mine.sites.size() == 1 and mine.stock[Industry.METAL] < 61.0, "work takes hours once the goods are in")
	market._construct(market.systems[home], mine, 20.0)
	check(mine.sites.is_empty(), "and then the station stands")
	check(e.add_module(home, Vector2i(2, 0), Industry.Module.HANGAR) != "", "a module has to join on")
	var metal := Industry.WORKS.find_custom(func(w: Dictionary) -> bool: return w.makes == Industry.METAL)
	check(e.add_module(home, Vector2i(1, 0), Industry.Module.FACTORY, metal) == ""
		and e.add_module(home, Vector2i(2, 0), Industry.Module.HANGAR) == ""
		and e.add_module(home, Vector2i(-1, 0), Industry.Module.HABITAT) == "", "modules snap on one to another")
	var most := e.ships_most()
	for i in 3:
		for good: int in Industry.MODULE_NEEDS:
			mine.stock[good] = 100.0
		market._construct(market.systems[home], mine, 3600.0)
	check(mine.modules.size() == 3 and mine.works == [metal] and e.ships_most() == most + Industry.HANGAR_SHIPS,
		"a factory makes things and a hangar holds ships")
	var spent := e.credits
	# Raiders are tested elsewhere: by luck they could take the factory in these two hours.
	mine.raid_at = 1.0e9
	mine.raid_told = true
	for i in 60 * 60:
		h.advance(i * 2.0)
		market.tick(2.0, home)
		e.collect()
	var ships: Array = market.own_ships()
	check(e.credits > spent, "in two hours they have paid you %d credits" % (e.credits - spent))
	var again := Market.new(atlas)
	again.unpack(market.pack())
	check(again.own_ships().size() == ships.size() and again.place(home, "picket9").owned
		and again.place(home, "picket9").works.size() == 1 and again.place(home, "picket9").modules.size() == mine.modules.size(),
		"your ships and station are saved")
	if not ships.is_empty():
		var lost := ships.size()
		market.fallen.clear()
		var row: int = market._new_ships.size()
		market.lose(ships[0])
		check(market.own_ships().size() == lost - 1 and market.fallen.size() == 1 and market._new_ships.size() == row,
			"a ship of yours that is lost stays lost")
	# A miner earns wherever you bought it, mine or no mine.
	var bought := []
	for id: int in market.systems.keys().slice(0, 40):
		var ship := market.buy_ship(id, "kestrel", Market.Job.MINER, 1)
		bought.append(ship)
	var left := {}
	for i in 900:
		market.step(2.0)
		for ship: Market.Ship in bought:
			if ship.state != Trade.State.PORT:
				left[ship.id] = true
	var paid := bought.filter(func(s: Market.Ship) -> bool: return s.earned > 0.0).size()
	check(left.size() >= 38 and paid >= 30, "miners set out from any station and get paid (%d left, %d paid, of 40)" % [left.size(), paid])

	_test_building()
	_test_stealing()
	# Sink enough of somebody's shipping and they come for you.
	check(not e.offend(2) and not e.offend(2) and e.offend(2) and e.hunted_by(2), "three of their ships and you are hunted")
	e.tick(Economy.FORGET * 2.0)
	check(not e.hunted_by(2), "in time it is forgotten")


func _test_building() -> void:
	var atlas := Atlas.new(11)
	var h := History.new(atlas)
	h.begin(0.0)
	var home: int = atlas.home()
	var market := Market.new(atlas)
	var e := Economy.new(3)
	e.system = home
	e.port = "kestrel"
	e.join(market)
	market.attach(h)
	e.credits = 100000
	# A system with nothing in it at all.
	var empty := -1
	for id in atlas.stars.size():
		if not atlas.settled(id) and (empty < 0 or atlas.distance(home, id) < atlas.distance(home, empty)):
			empty = id
	check(e.found_station(empty, ["sun", StarSystem.AU, 1.0]) == "", "you can build where nobody lives")
	atlas.extra = e.outposts.duplicate(true)
	var port: Array = atlas.ports(empty).filter(func(p: Dictionary) -> bool: return p.id == "picket9")
	var laid: Array = atlas.layout(empty).filter(func(p: Dictionary) -> bool: return p.name == "picket9")
	check(port.size() == 1 and laid.size() == 1 and laid[0].parent == "sun" and is_equal_approx(laid[0].distance, StarSystem.AU),
		"at the very spot you chose")
	var at := market.place(empty, "picket9")
	check(not market.path(home, empty).is_empty() and market.path(home, empty)[-1] == empty, "and the lanes reach it")
	var short := func() -> float: return at.sites[0].need.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0) if not at.sites.is_empty() else 0.0
	var asked: float = short.call()
	for i in 1800:
		h.advance(i * 2.0)
		market.tick(2.0, home)
	check(short.call() < asked, "haulers bring what it needs (%d of %d to come)" % [short.call(), asked])
	var kept := Market.new(atlas)
	kept.unpack(market.pack())
	check(kept.place(empty, "picket9") != null and kept.place(empty, "picket9").sites.size() == at.sites.size(), "the site is saved")
	market.away(Industry.WAIT_FOR_GOODS + Industry.STATION_TIME)
	check(at.sites.is_empty(), "and it is finished while the game is closed")

	# Raiders: warning first, and never while you are away.
	check(e.add_module(empty, Vector2i(1, 0), Industry.Module.HABITAT) == "", "a habitat")
	market._finish(market.systems[empty], at, at.sites.pop_front())
	market.notices.clear()
	market.player_at = home
	at.raid_at = market.clock
	at.raid_told = false
	market._look_after(market.systems[empty], at, 0.01)
	check(market.notices.any(func(n: String) -> bool: return n.begins_with("RAIDERS MAKING")) and at.raid_at >= market.clock + Industry.RAID_WARNING - 4.0,
		"you are warned in time to fly back")
	market.away(Industry.RAID_WARNING * 3.0)
	check(at.modules.size() == 1, "nothing is lost while the game is closed")
	market.clock = at.raid_at
	market._look_after(market.systems[empty], at, 0.01)
	check(at.modules.is_empty(), "left to itself, it loses a module")
	at.modules[Vector2i(1, 0)] = Industry.Module.DEFENCE
	at.raid_at = market.clock
	at.raid_told = true
	market.player_at = empty
	market._look_after(market.systems[empty], at, 0.01)
	check(at.modules.size() == 1, "be there and the raid is beaten off")

	# The powers build in their own time, and put up new stations when they are full.
	var f: Faction = h.sim.factions[0]
	var made: Array = market._new_station(f)
	check(not made.is_empty() and atlas.ports(made[0]).any(func(p: Dictionary) -> bool: return p.id == made[1].id), "a power can put up a new station")
	var again := Market.new(atlas)
	again.unpack(market.pack())
	check(made.is_empty() or again.place(made[0], made[1].id) != null, "which is saved")


func _test_stealing() -> void:
	var atlas := Atlas.new(11)
	var h := History.new(atlas)
	h.begin(0.0)
	var market := Market.new(atlas)
	market.attach(h)
	var loaded: Market.Ship = null
	for i in 600:
		market.tick(2.0, atlas.home())
		for ship: Market.Ship in market.ships.values():
			if loaded == null and ship.load > 0 and ship.state == Trade.State.ROUTE and not ship.pirate:
				loaded = ship
		if loaded != null and i > 30:
			break
	var load := loaded.load
	var prize := market.take_cargo(loaded)
	market.lose(loaded)
	check(prize != null and prize.pirate and prize.load == load and market.ships.has(prize.id),
		"raiders run off with the cargo, in a ship of its own")
	var kept := Market.new(atlas)
	kept.unpack(market.pack())
	check(kept.ships.values().any(func(s: Market.Ship) -> bool: return s.pirate and s.load == load), "which is saved")
	var there := market.place(prize.dest, prize.port)
	var had: float = there.stock[prize.good]
	var row: int = market._new_ships.size()
	for i in 3000:
		market.tick(2.0, atlas.home())
		if prize.gone:
			break
	check(prize.gone and not market.ships.has(prize.id) and market._new_ships.size() >= row,
		"and sells it, then is heard of no more")

	# The powers live on what they trade.
	for i in 400:
		market.tick(2.0, atlas.home())
	market.plan()
	var shares: Array = h.sim.factions.map(func(f: Faction) -> float: return f.trade)
	var all: float = shares.reduce(func(a: float, b: float) -> float: return a + maxf(b, 0.0), 0.0)
	check(absf(all - 1.0) < 0.01, "each power has its share of the trade (%.2f)" % all)
	var f: Faction = h.sim.factions[0]
	var own: Array = atlas.stars.filter(func(s: GalaxyMap.Star) -> bool: return s.owner == f.id)
	var earn := func(share: float) -> float:
		f.trade = share
		f.money = 500.0
		h.sim._economy(f, own)
		return f.money
	check(earn.call(0.3) > earn.call(0.0) + 1.0, "and the more of it, the richer")


func _test_shipyard(main: Node, c: Controls) -> void:
	main.restart()
	await process_frame
	var h: StationMenu = main.hangar
	var e: Economy = main.economy
	var page: ShipyardPage = h.yards
	var tap := func(r: Rect2) -> void: h.press(h.to_canvas(r.get_center()))
	var tap_list := func(at: Vector2) -> void:
		h.press(h.to_canvas(at))
		h.release(h.to_canvas(at))
	var row_of := func(what: String, value: Variant) -> Rect2:
		var rows := h._rows()
		for i in rows.size():
			if rows[i].has(what) and (value == null or rows[i][what] == value):
				return h.row_rect(i)
		return Rect2()
	var mine: int = Law.OWNERS["kestrel"]
	e.credits = 20000
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("SHIPYARD")))
	check(h.page == "SHIPYARD" and page.view == "list", "the station has a shipyard")
	check(StationMenu.BUTTONS.find("COMPANY") < 0, "the station menu has no COMPANY button")
	check(row_of.call("crew", null) == Rect2(), "miners and traders are no longer sold apart")
	# A second station is no hub: it sells none, even one that builds hulls.
	var hub_port := e.port
	e.port = "kestrel2"
	var second: Market.Place = e.market.place(e.system, "kestrel2")
	if second != null:
		var works := second.works.duplicate()
		second.works.clear()
		check(not h.has_shipyard(), "a plain station has no shipyard")
		second.works.append(7)
		check(not h.has_shipyard(), "nor has one with a hull yard")
		second.works = works
	e.port = "picket"
	check(not h.has_shipyard(), "an outpost has no shipyard")
	e.port = "kestrel_wharf"
	check(h.ship_sizes() == [Shipyard.Size.SMALL, Shipyard.Size.MEDIUM], "a wharf sells small and medium ships")
	e.port = "kestrel_yard"
	check(h.ship_sizes() == [Shipyard.Size.LARGE, Shipyard.Size.CAPITAL], "a shipyard sells large and capital ships")
	check(page.rows().filter(func(r: Dictionary) -> bool: return r.has("hull")).size() == 4, "and lists only those")
	e.port = "kestrel_wharf"
	check(page.rows().any(func(r: Dictionary) -> bool: return r.get("hull") == Shipyard.MINER), "a wharf sells mining ships")
	e.port = hub_port
	check(h.ship_sizes().size() == 4, "a hub sells every size")
	tap_list.call(row_of.call("hull", 0).get_center())
	check(page.view == "fit" and page.fit == Shipyard.STANDARD, "a hull opens at the standard fit")
	tap.call(ShipyardPage.preset_rect(0))
	check(Shipyard.price(0, page.fit) == Shipyard.HULLS[0].price, "the basic fit costs the hull")
	tap.call(ShipyardPage.slot_rect(1))
	tap.call(ShipyardPage.part_rect(3))
	check(page.fit.gun1 == 0, "the best guns wait until you are trusted")
	tap.call(ShipyardPage.part_rect(1))
	check(page.view == "slot" and page.fit.gun1 == 1, "a single part can be swapped")
	tap.call(StationMenu.LAUNCH_HIT)
	check(page.view == "fit", "and DONE goes back to the fit")
	var cost := Shipyard.price(0, page.fit)
	tap.call(ShipyardPage.BUILD_HIT)
	check(page.view == "slips" and e.credits == 20000 - cost and e.yard.slips.size() == 1, "BUILD IT pays and lays her down")
	h.queue_redraw()
	await process_frame
	await process_frame
	e.yard.away(e, Shipyard.SCRAPED_TOGETHER + Shipyard.HULLS[0].time + 120.0)
	check(e.yard.slips.is_empty() and e.yard.fleet.size() == 1, "the yard finishes her")
	var bought: Dictionary = e.yard.fleet[0]
	check(e.yard.order(e, mine, 2, Shipyard.preset(0, 0.0)) == "YOU CAN'T AFFORD THAT YET.", "no money, no ship")
	check(e.yard.order(e, mine, 4, Shipyard.preset(0, 0.0)).ends_with("MUST TRUST YOU"), "destroyers wait for trust")

	main.combat.hull = 60.0
	check(main.board_ship(bought.id) == "" and e.yard.own.id == bought.id, "you can change over to a ship parked here")
	check(main.combat.hull == 100.0 and e.yard.fleet[0].hull == -1 and e.yard.fleet[0].damage == 60.0, "each keeps its own damage")
	check(main.combat.guns[0].name == "SCATTER GUN" and e.hold() == Shipyard.HULLS[0].hold, "and flies with its own parts")
	main.save()
	var again := Economy.new()
	check(again.load_save(main.save_path) and again.yard.own.id == bought.id and again.yard.fleet.size() == 1, "your ships are saved")
	var old: int = e.yard.fleet[0].id
	check(main.board_ship(old) == "" and main.combat.hull == 60.0 and e.hold() == Economy.HOLD_SIZE[0], "and back again")

	e.credits = 200000
	check(e.yard.order(e, mine, 2, Shipyard.preset(0, 0.0)) == "", "a gunship can be ordered")
	e.yard.away(e, 8.0 * 3600.0)
	var big: Dictionary = e.yard.fleet.filter(func(s: Dictionary) -> bool: return s.hull == 2)[0]
	check(main.board_ship(big.id) == "" and c.hull_size == Shipyard.Size.MEDIUM and c.hull_faction == mine,
		"a bigger ship is yours to fly, from her own cockpit")
	await process_frame
	check(main.board_ship(old) == "" and c.hull_faction == -1, "and the fighter has the first cockpit")
	big = e.yard.fleet.filter(func(s: Dictionary) -> bool: return s.hull == 2)[0]
	var drawn := DebugMenu.cockpits().slice(1).all(func(p: String) -> bool:
		return ResourceLoader.exists(p) and (load(p) as Texture2D).get_size() == Cockpit.ART)
	check(drawn and DebugMenu.cockpits().size() == 21, "every power has a cockpit of every size")
	c.try_cockpit("res://art/cockpits/meridian_capital.png")
	await process_frame
	await process_frame
	main.save()
	check(c.hull_size == Shipyard.Size.CAPITAL and c.hull_faction == 1, "the debug menu can look round any of them")
	c.try_cockpit("")
	check(c.hull_faction == -1, "and you are back in your own")
	big.port = "picket"
	var had := e.credits
	check(e.yard.send_for(e, big.id, 0) == "" and e.credits == had - Shipyard.FERRY_PRICE, "a captain is paid to bring her")
	e.yard.away(e, Shipyard.FERRY_TIME + 60.0)
	check(e.yard.here(e, big), "and she arrives")

	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("YOUR SHIP")))
	tap.call(StationMenu.SHIPS_HIT)
	check(h.page == "YOUR SHIPS" and h._rows().size() == 3, "YOUR SHIPS lists all you own")
	h.queue_redraw()
	await process_frame
	tap.call(StationMenu.LAUNCH_HIT)
	check(h.page == "YOUR SHIP", "and BACK returns")
	_test_captains(main)
	main.restart()
	check(main.economy.yard.fleet.is_empty(), "starting over leaves one ship")


func _test_captains(main: Node) -> void:
	var e: Economy = main.economy
	var market := e.market
	var yard: Shipyard = e.yard
	e.credits = 50000
	var courier := {"id": 90, "hull": 1, "faction": Law.LAWGIVER, "parts": Shipyard.preset(1, 0.0),
		"system": e.system, "port": e.port, "damage": 100.0, "ammo": Combat.MISSILES, "ferry": 0.0}
	yard.fleet.append(courier.duplicate(true))
	var fighter := courier.duplicate(true)
	fighter.merge({"id": 91, "hull": 0}, true)
	yard.fleet.append(fighter)
	check(yard.hire(e, 91).has("no"), "a fighter takes no trading captain")
	var before := market.own_ships().size()
	var out := yard.hire(e, 90)
	check(out.has("ship") and market.own_ships().size() == before + 1 and e.credits == 50000 - Shipyard.CAPTAIN_FEE
		and not yard.fleet.any(func(s: Dictionary) -> bool: return s.id == 90), "a courier takes a captain and leaves your ships")
	if not out.has("ship"):
		return
	var ship: Market.Ship = out.ship
	check(ship.hold == Shipyard.hold_of(courier) and ship.order == Market.Order.HOLD and ship.captain != "",
		"it holds what the hull holds and waits for orders")
	main.company_list.show_orders(ship.id)
	check(main.company_list.order_list().size() == 8, "it can be told to trade")
	check(not main.company_list.order_list().any(func(o: Array) -> bool: return o[0] == Market.Order.MINE),
		"only a mining ship mines")
	market.give(ship, Market.Order.AREA, e.system)
	check(ship.job == Market.Job.FREIGHTER, "a courier is a trader")
	var digger := courier.duplicate(true)
	digger.merge({"id": 92, "hull": Shipyard.MINER}, true)
	yard.fleet.append(digger)
	var dug := yard.hire(e, 92)
	check(dug.has("ship") and dug.ship.job == Market.Job.MINER, "a mining ship with a captain is a miner")
	if dug.has("ship"):
		var here := market.at_port(e.system, e.port).filter(func(r: Dictionary) -> bool: return r.id == dug.ship.id)
		var traffic := Traffic.new()
		traffic.sync(here, true)
		check(traffic.ships.any(func(s: Traffic.Ship) -> bool: return s.id == dug.ship.id and s.miner),
			"at the station it is drawn as a mining ship")
		var combat := Combat.new()
		combat.set_wing([{"id": 1, "name": "X", "faction": 1, "miner": true, "look": 2}], Flight.new())
		check(combat.wing[0].miner and combat.wing[0].look == 2, "and so is one in your wing")
		market.withdraw(dug.ship)
	for f in 5:
		var model := Designs.model(f, Designs.hull_model(Shipyard.MINER))
		check(model.get_child_count() > 0 and Shipyard.NAMES[f].size() == Shipyard.HULLS.size(), "%s have a mining ship" % Designs.FACTIONS[f])
		model.free()
	var kept := Market.new(main.atlas)
	kept.unpack(market.pack())
	var again: Market.Ship = kept.ships.get(ship.id)
	check(again != null and again.hull.get("id", -1) == 90 and again.hold == ship.hold, "its hull is saved with it")
	market.give(ship, Market.Order.HOLD)
	var no := yard.lay_off(e, ship)
	check(no == "" and market.own_ships().size() == before
		and yard.fleet.any(func(s: Dictionary) -> bool: return s.id == 90), "paid off, it is yours to fly again (%s)" % no)
	main.company_list.close()


func _test_loop(main: Node, c: Controls) -> void:
	main.restart()
	await process_frame
	var h: StationMenu = main.hangar
	var e: Economy = main.economy
	var tap := func(r: Rect2) -> void: h.press(h.to_canvas(r.get_center()))
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("MARKET")))
	tap.call(StationMenu.buy_rect(0))
	check(h.page == "MARKET" and e.cargo[0] == 4, "the market sells to you")
	tap.call(StationMenu.LAUNCH_HIT)
	check(h.page == "" and main.docked, "BACK returns to the station menu")
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("JOB BOARD")))
	var haul: Economy.Job = e.boards["kestrel"][0]
	_tap_job(h, haul)
	check(h.viewing == haul and e.jobs.is_empty(), "tapping a job shows it, and takes nothing")
	tap.call(StationMenu.NO_HIT)
	check(h.viewing == null and e.jobs.is_empty() and e.boards["kestrel"][0] == haul, "DECLINE goes back to the list")
	_tap_job(h, haul)
	tap.call(StationMenu.YES_HIT)
	check(e.jobs.size() == 1 and h.viewing == null and h.page == "JOB BOARD", "ACCEPT takes the job")
	check(e.picked == "picket", "and sets the GPS")
	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("BAR")))
	check(e.seen.has("picket"), "the bar gives a price tip")
	tap.call(StationMenu.LAUNCH_HIT)
	check(not main.docked, "and you launch")
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.docking.leaving = false
	c.active = true
	# Halfway there, with a roll that always brings pirates.
	main.docking.system.reframe("kestrel")
	main.flight.position = main.docking.picket() * 0.5
	main.flight.velocity = Vector3.ZERO
	main.flight.throttle = 0.0
	main.rng.seed = 1
	while main.rng.randf() >= main.ambush_chance(e.cargo_value()):
		pass
	var found := 0
	for s in range(1, 200):
		main.rng.seed = s
		if main.rng.randf() < main.ambush_chance(e.cargo_value()):
			found = s
			break
	main.rng.seed = found
	main._ambush_at = 0.3
	main._physics_process(1.0 / 60.0)
	check(main.combat.ambush > 0 and not c.armed, "pirates lie in wait, and the dashboard does not switch by itself")
	for i in 60 * 4:
		main._physics_process(1.0 / 60.0)
	check(main.combat.fighting(), "they arrive")
	main.flight.position += Vector3(0, 0, 3000)
	main._physics_process(1.0 / 60.0)
	check(not main.combat.fighting() and main.combat.countdown < 0.0, "you can outrun them")
	main.docking.rock = "picket"          # some galaxies give home a second outpost
	main.docking.system.reframe("picket")  # exact numbers need measuring from close by
	main.flight.position = main.docking.picket() + Vector3(0, 30, 250)
	main.flight.velocity = Vector3.ZERO
	c.press(5, c.to_canvas(Cockpit.DOCK_HIT.get_center()))
	c.release(5)
	check(main.docking.cleared and main.docking.cleared_for == "picket", "Picket Rock answers a docking request")
	main.flight.position = main.docking.picket() + Vector3(0, 20, 90)
	var money: int = e.credits
	for i in 60 * 12:
		main._physics_process(1.0 / 60.0)
		if main.docked:
			break
	check(main.docked and e.port == "picket" and h.visible, "coming close and slow lands you on the deck")
	check(e.credits == money and e.jobs.size() == 1, "docking does not pay by itself")
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("JOB BOARD")))
	await create_timer(0.1).timeout
	_tap_job(h, e.jobs[0])
	tap.call(StationMenu.YES_HIT)
	check(e.credits > money and e.jobs.is_empty(), "COMPLETE JOB pays for the delivery")
	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("MARKET")))
	await create_timer(0.1).timeout
	money = e.credits
	tap.call(StationMenu.sell_rect(0))
	check(e.credits > money, "the outpost buys your food")
	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.LAUNCH_HIT)
	for i in int(Docking.LIFT_TIME * 60) + 5:
		main._physics_process(1.0 / 60.0)
	check(main.docking.phase == Docking.Phase.FREE and not main.docking.inside and main.flight.forward().dot((main.docking.mouth() - main.flight.position).normalized()) > 0.8, "you lift off facing Kestrel")
	main.combat.hurt_player(500.0)
	for i in 60 * 6:
		main._physics_process(1.0 / 60.0)
	check(main.docked and e.port == "kestrel" and main.combat.hull == 100.0, "losing the ship tows you home")


## Scrolls to a job on the board and taps it.
func _tap_job(h: StationMenu, job: Economy.Job) -> void:
	var r := h.show_job(job)
	h.press(h.to_canvas(r.get_center()))
	h.release(h.to_canvas(r.get_center()))


## Saved games, scrolling, scanning and picking up pods.
func _test_jobs(main: Node, c: Controls) -> void:
	main.restart()
	await process_frame
	var e: Economy = main.economy
	var h: StationMenu = main.hangar
	var tap := func(r: Rect2) -> void:
		h.press(h.to_canvas(r.get_center()))
		h.release(h.to_canvas(r.get_center()))
	# The fault Jessie met: a job taken after the game is reopened never paid.
	main.save()
	main._begin(Economy.new())
	e = main.economy
	main.dock("kestrel")
	check(e.boards["kestrel"].all(func(j: Economy.Job) -> bool: return j.posted == e.system), "after reopening, the board's jobs know where they are")
	var local := range(3).filter(func(i: int) -> bool: return e.boards["kestrel"][i].system == e.system)
	e.take(local[0])
	var haul: Economy.Job = e.jobs[0]
	e.arrive(haul.to)
	check(e.can_complete(haul), "so they can be handed in")
	# A job already stuck in a save is put right.
	haul.system = -1
	main.save()
	main._begin(Economy.new())
	e = main.economy
	check(e.jobs.size() == 1 and e.jobs[0].system == e.system, "a job stuck by the old fault is mended")
	e.jobs.clear()
	main.dock("kestrel")

	var named := e.boards["kestrel"].filter(func(j: Economy.Job) -> bool: return j.kind == "SCAN" or j.kind == "FETCH") as Array
	check(named.all(func(j: Economy.Job) -> bool: return j.target_name == StarSystem.NAMES[j.target]), "jobs name real worlds")
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("JOB BOARD")))
	var headings := h.job_rows().filter(func(r: Dictionary) -> bool: return r.has("heading")).map(func(r: Dictionary) -> String: return r.heading)
	# A war near the new galaxy's home adds the fleets' own offers above.
	headings.erase("WAR FLEETS")
	check(headings == ["COURIER", "HUNTING", "SCANNING", "RETRIEVAL", "MINING", "EXPLORING"], "jobs are listed by sort")
	var from := h.to_canvas(StationMenu.LIST.get_center())
	h.press(from)
	h.drag(from + Vector2(0, -200) * h.art_scale())
	h.release(from + Vector2(0, -200) * h.art_scale())
	check(h.scroll > 100.0 and h.viewing == null, "the list scrolls under a finger without opening a job")

	var kinds := {}
	for job: Economy.Job in e.boards["kestrel"]:
		kinds[job.kind] = job
	var scan: Economy.Job = kinds["SCAN"]
	var fetch: Economy.Job = kinds["FETCH"]
	for job: Economy.Job in [scan, fetch]:
		_tap_job(h, job)
		tap.call(StationMenu.YES_HIT)
	check(e.jobs.size() == 2 and main.docking.system.sites.has(fetch.pod()), "a retrieval job puts a pod out there")
	check(e.picked == fetch.pod() and e.usual_course() == fetch.pod(), "and the GPS points at it")
	tap.call(StationMenu.LAUNCH_HIT)
	tap.call(StationMenu.LAUNCH_HIT)
	for i in int(Docking.LIFT_TIME * 60) + 5:
		main._physics_process(1.0 / 60.0)
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.docking.leaving = false

	# The drive takes you to the pod.
	main.docking.system.reframe(scan.target)
	var system: StarSystem = main.docking.system
	var centre: Vector3 = main.cruise.centre(scan.target)
	var above: Vector3 = centre + Vector3(0, 0, main.cruise.lock_of(scan.target))
	_free_at(main, above, centre)
	for i in 60 * 7:
		main.flight.velocity = Vector3.ZERO
		main.flight.throttle = 0.0
		main._physics_process(1.0 / 60.0)
	check(scan.done and e.picked == "kestrel", "holding your nose on a world scans it, and the GPS turns home")
	main._shift(system.reframe(fetch.pod()))
	var pod: Vector3 = system.local(fetch.pod())
	_free_at(main, pod + Vector3(0, 0, 300), pod)
	main.flight.velocity = Vector3.ZERO
	main.cruise.engage(main.flight, e.usual_course())
	main.cruise.stop()
	main.flight.throttle = 1.0
	for i in 60 * 15:
		main._physics_process(1.0 / 60.0)
		if fetch.done:
			break
	check(fetch.done and not system.sites.has(fetch.pod()), "flying into the pod picks it up")
	var height: float = main.flight.position.distance_to(system.local(fetch.target))
	check(absf(height - system.radius(fetch.target) * 1.12) < 2000.0, "and leaves you where you were")
	main.docking.system.reframe("kestrel")
	main.dock("kestrel")
	var money: int = e.credits
	tap.call(StationMenu.button_rect(StationMenu.BUTTONS.find("JOB BOARD")))
	await create_timer(0.1).timeout
	for job: Economy.Job in [scan, fetch]:
		_tap_job(h, job)
		tap.call(StationMenu.YES_HIT)
	check(e.jobs.is_empty() and e.credits == money + scan.pay + fetch.pay, "both pay when handed in")
	main.restart()
	await process_frame


## No limit on how many jobs you take, and the list scrolls to show them all.
func _test_many_jobs(main: Node) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var list: JobList = main.job_list
	var board: Array = e.boards["kestrel"]
	var taken := 0
	for i in board.size():
		var job: Economy.Job = board[i]
		if job.kind != "" and job.space() == 0 and e.take(i) == "":
			taken += 1
	check(taken > 3 and e.jobs.size() == taken, "there is no limit on jobs (%d taken)" % taken)
	for i in board.size():
		if (board[i] as Economy.Job).space() > 0:
			e.cargo[0] += e.hold() - e.used()
			check(e.take(i) == "NOT ENOUGH ROOM IN THE HOLD.", "a delivery still needs room")
			e.cargo[0] = 0
			break
	main.launch()
	list.open()
	check(list.longest_scroll() > 0.0, "a long list of jobs scrolls")
	var from := list.gps_rect(1).get_center()
	list.drag_start(from)
	list.drag_to(from + Vector2(0, -3000))
	list.drag_end(from + Vector2(0, -3000))
	check(is_equal_approx(list.scroll, list.longest_scroll()) and list.note == "", "dragging scrolls it without pressing anything")
	check(list.card_rect(taken - 1).end.y <= JobList.FOOT + 1.0, "down to the last one")
	list.drag_start(list.gps_rect(taken - 1).get_center())
	list.drag_end(list.gps_rect(taken - 1).get_center())
	check(list.note != "", "and a tap still sets the GPS")
	list.close()


## The list of jobs taken, and the GPS marked on the maps.
func _test_job_list(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var atlas: Atlas = main.atlas
	var list: JobList = main.job_list
	var view: SystemMap = main.system_map
	var home: int = e.system
	var by_kind := {}
	for i in e.boards["kestrel"].size():
		if not e.locked(e.boards["kestrel"][i]):
			by_kind[(e.boards["kestrel"][i] as Economy.Job).kind] = i
	e.take(by_kind["HAUL"])
	e.take(by_kind["FETCH"])
	var haul: Economy.Job = e.jobs[0]
	var fetch: Economy.Job = e.jobs[1]
	main._place_pods()
	main.launch()
	for i in int(Docking.LIFT_TIME * 60) + 5:
		main._physics_process(1.0 / 60.0)
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.docking.leaving = false
	list.press(list.button_rect().get_center())
	check(list.shown and c.map_open, "JOBS opens out in space")
	list.press(list.gps_rect(1).get_center())
	check(e.gps_on(fetch) and e.picked == fetch.pod() and list.note == "GPS SET.", "SET GPS leads to the job")
	list.press(list.close_rect().get_center())
	check(not list.shown and not c.map_open, "CLOSE goes back to the cockpit")
	check(Screens.gps(main.space, e) == fetch.pod(), "the cockpit map marks it")
	view.open(home)
	check(view.gps() == fetch.target and view._adrift() == "CARGO POD OVER ", "the system map marks the world a pod hangs over")
	view.close()

	# The same job, but waiting in the next system.
	var next: int = atlas.gates(home)[0]
	fetch.system = next
	fetch.target = "planet"       ## a world every system has
	list.press(list.button_rect().get_center())
	list.press(list.gps_rect(1).get_center())
	list.press(list.close_rect().get_center())
	check(e.gps_on(fetch) and e.course == next, "a job far off sets the course")
	check(main.star_map.target() == next, "the galaxy map marks its system")
	check(Screens.gps(main.space, e) == "gate:%d" % next, "and the cockpit map marks the gate there")
	view.open(next)
	check(view.gps() == fetch.target, "its own system map marks the world")
	view.close()
	var war := Economy.Job.new()
	war.kind = "WAR"
	war.system = next
	war.target = "front"
	war.serial = 7
	e.jobs.append(war)
	e.goal_place = "front"
	view.open(next)
	var worlds := atlas.layout(next).filter(func(p: Dictionary) -> bool: return p.radius > 0.0 and p.kind != "star")
	check(view.gps() == worlds[7 % worlds.size()].name and view._adrift() == "WAR FLEETS AT ", "and where far war fleets gather")
	view.close()

	# A course by drive has nothing here to mark.
	e.picked = ""
	e.by_gate = false
	check(Screens.gps(main.space, e) == "" and main.star_map.target() == next, "a jump by drive marks only the star")
	e.jobs.clear()
	list.press(list.button_rect().get_center())
	await process_frame
	list.press(list.close_rect().get_center())
	await main.restart()


## Tapping what is seen out of the window.
func _test_taps(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	main.launch()
	for i in 60 * 30:
		main._physics_process(1.0 / 60.0)
		if main.docking.phase == Docking.Phase.FREE:
			break
	main._layout()
	var system: StarSystem = main.docking.system
	var f: Flight = main.flight
	var e: Economy = main.economy
	# Well clear of the station, with the nose on a world.
	f.position = Vector3(0, 0, -20000)
	f.velocity = Vector3.ZERO
	var world := ""
	for body: String in system.bodies():
		var to: Vector3 = system.local(body) - f.position
		if body != "sun" and not c._hidden(to, f.position):
			world = body
			break
	var look := func(at: Vector3) -> void:
		f.basis = Basis.looking_at(at - f.position, Vector3.UP)
		main.space.advance(f, 0.0)
	look.call(system.local(world))
	var middle := c.to_canvas(Cockpit.AIM)
	check(c.place_under(middle) == world, "a world out of the window can be tapped")
	check(c.place_under(middle + Vector2(20, 20) * c.art_scale()) == world, "and near enough will do")
	e.picked = ""
	c.press(3, middle)
	c.drag(3, middle + Vector2(40, 0))
	c.tick(0.4)
	c.release(3)
	check(e.picked == world and f.stick == Vector2.ZERO, "a tap that wavers still sets the course, with the steering thumb")
	e.picked = ""
	c.press(3, middle)
	c.drag(3, middle + Vector2(200, 0))
	c.release(3)
	check(e.picked == "", "a drag only steers")
	# Only through the window: the same world behind the cockpit cannot be tapped.
	var console := c.to_canvas(Vector2(180, 700))
	var pillar := c.to_canvas(Vector2(35, 300))
	check(c.through_window(middle) and not c.through_window(console) and not c.through_window(pillar),
		"the window is told from the cockpit")
	for spot: Vector2 in [console, pillar]:
		look.call(system.local(world))
		var way: Vector3 = system.local(world) - f.position
		f.basis = Basis(Quaternion(c._ray(spot).normalized(), way.normalized())) * f.basis
		main.space.advance(f, 0.0)
		var at: Variant = c._project(system.local(world))
		check(at != null and (at as Vector2).distance_to(spot) < 40.0 and c.place_under(at) == "",
			"a world behind the cockpit cannot be tapped (%s)" % c.to_art(spot))
		e.picked = ""
		c.press(3, at)
		c.release(3)
		check(e.picked == "", "and a tap there sets no course")
	for name: String in DirAccess.get_files_at("res://art/cockpits"):
		if name.ends_with(".png"):
			c.try_cockpit("res://art/cockpits/" + name)
			check(c.through_window(middle) and not c.through_window(console), "and in %s" % name)
	c.try_cockpit("")
	f.position = main.docking.picket() + Vector3(0, 0, 5000)
	look.call(main.docking.picket())
	e.picked = world
	check(c.place_under(middle) == main.docking.rock, "a station seen from afar can be tapped")
	f.position = main.docking.picket() + Vector3(0, 0, Space.SEEN * 1.5)
	look.call(main.docking.picket())
	e.picked = world
	check(c.place_under(middle) != main.docking.rock, "but not one too far off to be drawn")
	e.picked = main.docking.rock
	main.docking.leaving = false
	check(c.place_under(middle) == main.docking.rock, "unless it wears the course mark")
	await main.restart()


func _test_company_list(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var list: CompanyList = main.company_list
	e.credits = 20000
	e.market.buy_ship(e.system, "kestrel", Market.Job.FREIGHTER, Law.LAWGIVER)
	list.press(list.close_rect().get_center())
	list.open()
	check(c.map_open and list.things().size() == 1, "COMPANY lists your ship out in space or parked")
	var ship: Market.Ship = e.market.own_ships()[0]
	var away: int = main.atlas.gates(e.system)[0]
	e.market._set_off(ship, away, "kestrel", away, "picket")
	list.press(list.gps_rect(0).get_center())
	check(e.follow == ship.id and e.gps_system() == away and list.led(list.things()[0]), "SET GPS leads to it")
	var further: int = main.atlas.gates(away).filter(func(g: int) -> bool: return g != e.system)[0]
	e.market._set_off(ship, further, "kestrel", further, "picket")
	main._follow_step()
	check(e.follow == ship.id and e.gps_system() == further, "and keeps up with it when it moves on")
	main.set_course(away)
	main._follow_step()
	check(e.follow == -1 and e.gps_system() == away, "until you set the GPS to something else")
	list.press(list.map_rect(0).get_center())
	check(main.star_map.shown and not list.shown and main.star_map.selected == further, "MAP shows where it is")
	main.star_map.close()


func _test_orders(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var market: Market = e.market
	var list: CompanyList = main.company_list
	var home: int = e.system
	var next: int = main.atlas.gates(home)[0]
	e.credits = 60000
	for job in [Market.Job.FREIGHTER, Market.Job.MINER, Market.Job.FREIGHTER, Market.Job.FREIGHTER]:
		market.buy_ship(home, "kestrel", job, Law.LAWGIVER)
	var own: Array = market.own_ships()
	var trader: Market.Ship = own[0]
	var miner: Market.Ship = own[1]
	var guard: Market.Ship = own[2]
	market.player_at = home
	list.open()
	list.press(list.orders_rect(0).get_center())
	check(list.telling == trader.id and list.order_list().size() == 7, "ORDERS opens on a ship")

	list.press(list.order_rect(1).get_center())
	check(main.star_map.shown and main.star_map.picking == "SEND HERE" and not list.shown, "GO TO asks for a star")
	main.star_map.show_star(next)
	main.star_map.touch(3, main.star_map.course_rect().get_center())
	await process_frame
	check(list.shown and not main.star_map.shown and trader.order == Market.Order.GOTO and trader.at == next, "and sends it there")
	for attempt in 3:
		for i in 600:
			market.step(2.0)
			if trader.order == Market.Order.HOLD:
				break
		if not trader.gone:
			break
		# Pirates got it, which happens: send another.
		trader = market.buy_ship(home, "kestrel", Market.Job.FREIGHTER, Law.LAWGIVER)
		market.give(trader, Market.Order.GOTO, next)
	check(trader.sys == next and market.doing(trader).begins_with("HOLDING"), "it gets there and holds")

	# Mine at a named system, only one good.
	list.telling = miner.id
	miner.load = 0
	list.press(list.order_rect(2).get_center())
	main.star_map.show_star(next)
	main.star_map.touch(3, main.star_map.course_rect().get_center())
	await process_frame
	list.press(list.good_rect(0).get_center())
	check(miner.order == Market.Order.MINE and miner.home == next and miner.goods == 1 << Industry.ORE, "MINE AT moves it there, ore only")
	var carried := {}
	for i in 900:
		market.step(2.0)
		if miner.load > 0:
			carried[miner.good] = true
	check(miner.gone or carried.keys() == [Industry.ORE] or carried.is_empty(), "and it carries nothing else (%s)" % str(carried.keys()))

	# A route between two systems.
	market.give(trader, Market.Order.ROUTE, home, next)
	var ends := {}
	for i in 1500:
		market.step(2.0)
		if trader.load > 0:
			ends[[trader.sys, trader.dest]] = true
	check(trader.gone or ends.is_empty() or ends.keys() == [[home, next]], "a route only carries from one end to the other (%s)" % str(ends.keys()))

	# The wing, with a new ship: an old one may have met pirates by now.
	guard = market.buy_ship(home, "kestrel", Market.Job.FREIGHTER, Law.LAWGIVER)
	market.give(guard, Market.Order.FOLLOW)
	guard.load = 0
	for i in 600:
		market.step(2.0)
		if market.wing(home).has(guard):
			break
	check(market.wing(home).has(guard), "FOLLOW ME brings it to you")
	list.close()
	main.launch()
	for i in int(Docking.LIFT_TIME * 60) + 5:
		main._physics_process(1.0 / 60.0)
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.docking.leaving = false
	main._physics_process(1.0 / 60.0)
	check(main.combat.wing.size() == 1 and main.combat.wing[0].wing_id == guard.id, "it flies with you")
	var raider := Combat.Pirate.new()
	raider.position = main.flight.position + main.flight.forward() * 200.0
	main.combat.pirates.append(raider)
	for i in 1800:
		main.combat.hull = 100.0
		main.combat.step(1.0 / 60.0, main.flight, false, [1.0, 1.0, 1.0])
		if not raider.alive() or main.combat.wing.is_empty():
			break
	check(not raider.alive(), "and fights off a pirate")
	main.combat.pirates.clear()
	e.travel(next)
	check(market.wing(next).has(guard), "and goes where you go")
	main.combat.wing[0].parts["HULL"] = 0.0
	main.combat._bury()
	main._wing_step()
	check(guard.gone and not market.ships.has(guard.id), "shot down, it is gone for good")

	# Escorts leave and arrive with their charge, and orders last through a save.
	# New ships: the ones above may have been lost to pirates along the way.
	e.travel(home)
	trader = market.buy_ship(home, "kestrel", Market.Job.FREIGHTER, Law.LAWGIVER)
	var escort: Market.Ship = market.buy_ship(home, "kestrel", Market.Job.FREIGHTER, Law.LAWGIVER)
	market.give(trader, Market.Order.HOLD)
	market.give(escort, Market.Order.ESCORT, -1, -1, trader.id)
	for i in 900:
		market.step(2.0)
		if escort.state == Trade.State.PORT and escort.sys == trader.sys:
			break
	market._set_off(trader, trader.sys, trader.source, home, "kestrel")
	check(escort.dest == home and escort.duration == trader.duration, "an escort leaves with its charge")
	market.unpack(market.pack())
	var kept: Array = market.own_ships().filter(func(s: Market.Ship) -> bool: return s.order == Market.Order.ESCORT)
	check(kept.size() == 1 and market.ships.has(kept[0].charge), "orders are kept in the save")


func _test_travel(main: Node) -> void:
	main.port_real = true
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var market: Market = e.market
	var atlas: Atlas = main.atlas
	var home: int = e.system
	# A run three gates long can be met in every system on the way.
	var far := -1
	for id: int in market.systems:
		if atlas.route(home, id).size() == 3:
			far = id
			break
	var way: Array = atlas.route(home, far)
	var ship := market.buy_ship(home, "kestrel", Market.Job.FREIGHTER, Law.LAWGIVER)
	market._set_off(ship, home, "kestrel", far, market._port0(far))
	var leg: float = (ship.duration - Market.HOP * 3) / 2.0
	var met := []
	for k in 2:
		ship.started = market.clock - leg - Market.HOP * (k + 0.5)
		if market.visible(way[k]).has(ship):
			met.append([ship.from, ship.to, market.whereabouts(ship)])
	check(met == [["gate:%d" % home, "gate:%d" % way[1], way[0]], ["gate:%d" % way[0], "gate:%d" % far, way[1]]], "a ship is met in each system it passes through (%s)" % str(met))

	# The ships at the station are the market's.
	market._unindex(ship)
	market._park(ship, home, "kestrel")
	market._index(ship)
	main.docking.traffic.ships = Traffic.new(3).ships      ## earlier tests empty the station
	main.docking.traffic._taken.clear()
	main._sync_port(true)
	var here: Array = main.docking.traffic.ships.filter(func(s: Traffic.Ship) -> bool: return s.id >= 0)
	var mine: Array = here.filter(func(s: Traffic.Ship) -> bool: return s.id == ship.id)
	check(mine.size() == 1 and mine[0].name == ship.name and mine[0].state == Traffic.State.PARKED, "your ship is on a pad at the station")
	check(here.all(func(s: Traffic.Ship) -> bool: return market.ships.has(s.id)), "and every other ship there is a real one")
	for i in 900:
		main.docking.traffic.step(0.1)
	check(mine[0].state == Traffic.State.PARKED, "it stays until it really leaves")
	market._set_off(ship, home, "kestrel", far, market._port0(far))
	main._sync_port()
	check(mine[0].state == Traffic.State.LEAVING, "and then you watch it go")
	for i in 900:
		main.docking.traffic.step(0.1)
	main._sync_port()
	ship.started = market.clock - 1.0
	ship.sys = far
	market._set_off(ship, far, market._port0(far), home, "kestrel")
	ship.started = market.clock - ship.duration + 20.0
	main._sync_port()
	var back: Array = main.docking.traffic.ships.filter(func(s: Traffic.Ship) -> bool: return s.id == ship.id)
	check(back.size() == 1 and back[0].state == Traffic.State.ARRIVING, "and come in again")
	var pilot := Combat.Pirate.new()
	pilot.civil = back[0]
	pilot.faction = ship.faction
	main._shot_down(pilot)
	check(ship.gone, "shooting it down loses the real ship")

	# Warships: the guard at a capital, and fleets passing through.
	var capital: int = main.history.sim.factions[0].capital
	var rows: Array = main.history.present(capital, atlas)
	check(rows.any(func(r: Dictionary) -> bool: return r.power == 0 and r.next == -1), "a capital has its navy standing guard")
	main.combat.set_fleets([{"at": Vector3.ZERO, "heading": Vector3.RIGHT, "faction": 1, "force": [9, 3, 2]}])
	check(main.combat.hulls.size() == 7, "drawn as hulls, as many as a phone can take")
	main.combat.open_battle(Vector3.ZERO, Vector3.RIGHT, [1, 2], [[0, 1, 0], [0, 1, 0]])
	check(main.combat.hulls.is_empty() and main.combat.war_ships().size() == 2, "a battle clears them away")
	main.combat.close_battle()
	main.combat.set_fleets([{"at": Vector3.ZERO, "heading": Vector3.FORWARD, "round": 2000.0, "faction": 1, "force": [2, 1, 1]}])
	var first: Vector3 = main.combat.hulls[0].position
	for i in 100:
		main.combat.patrol(0.1)
	check(main.combat.hulls[0].position.distance_to(first) > 300.0, "the guard goes on its rounds, and never lies still")
	var nearest := INF
	for i in 3000:
		main.combat.patrol(0.1)
		for h: Dictionary in main.combat.hulls:
			nearest = minf(nearest, Vector2(h.position.x, h.position.z).length())
	check(nearest > 1700.0, "and keeps its distance from what it guards")
	main.combat.set_fleets([])
	main.docking.traffic.ships.clear()      ## as it was found


func _tap_art(c: Controls, r: Rect2) -> void:
	c.press(7, c.to_canvas(r.get_center()))
	c.release(7)


## Flies the drive until it stops or the time runs out; returns the seconds taken.
func _cruise_for(main: Node, seconds: float) -> float:
	for i in int(seconds * 60):
		main._physics_process(1.0 / 60.0)
		if not main.cruise.active():
			return i / 60.0
	return seconds


func _free_at(main: Node, at: Vector3, facing: Vector3) -> void:
	main.docked = false
	main.hangar.close()
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.docking.leaving = false
	main.docking.cleared = false
	main.combat.leave()
	main.controls.active = true
	main.controls.set_armed(false)
	main.cruise.stop()
	main._ambush_due = false
	main.flight.position = at
	main.flight.basis = Basis.looking_at((facing - at).normalized())
	main.flight.velocity = Vector3.ZERO
	main.flight.throttle = 0.0


## Measures from Kestrel again, with the clock back at the start.
func _home(main: Node) -> void:
	main.economy.clock = 0.0
	main.sky_time = DAY
	main.docking.system.time = DAY
	main.docking.system.reframe("kestrel")
	main.docking.host = "kestrel"
	main.docking.rock = "picket"


func _test_orbits() -> void:
	var sys := StarSystem.new()
	var au := StarSystem.AU
	check(absf(sys.offset_between("planet", "sun").length() - 0.92 * au) < 0.1 * au, "Tallow is as far from its sun as a real world")
	check(sys.radius("sun") > 3.0e8 and sys.radius("planet") > 3.0e6 and sys.radius("moon") > 5.0e5, "suns, planets and moons are full size")
	var apart := sys.offset_between("picket", "kestrel").length()
	check(apart > 0.5 * au, "the stations are %d light seconds apart" % roundi(apart / StarSystem.LS))
	var kestrel := sys.offset_between("kestrel", "planet")
	sys.time = 300.0
	check(absf(sys.offset_between("kestrel", "planet").length() - kestrel.length()) < kestrel.length() * 0.03
		and sys.offset_between("kestrel", "planet").distance_to(kestrel) > 50000.0, "Kestrel circles the planet")
	# Measuring from somewhere else does not move anything, however far it is.
	sys.reframe("kestrel")
	var before := sys.local("picket")
	var shift := sys.reframe("moon")
	check(sys.local("picket").distance_to(before + shift) < before.length() * 1.0e-6 and sys.local("moon") == Vector3.ZERO,
		"changing the measuring point moves nothing")
	sys.reframe("picket")
	check(sys.local("picket") == Vector3.ZERO and absf(sys.local("moon").length() - 2.2e6) < 2.2e6 * 0.013, "and close by, it is exact")


func _test_cruise(main: Node, c: Controls) -> void:
	main.restart()
	await process_frame
	main.docking.traffic.ships.clear()
	_home(main)
	var far: float = main.docking.picket().distance_to(main.docking.mouth())
	check(far > 0.1 * StarSystem.AU, "the stations are far apart (%dLS)" % roundi(far / StarSystem.LS))

	_free_at(main, main.docking.mouth() + Vector3(0, 0, -200), main.docking.picket())
	_tap_art(c, Cockpit.CRUISE_HIT)
	check(not main.cruise.active(), "no cruising right by a station")

	_free_at(main, main.docking.mouth() + Vector3(0, 0, -900), main.docking.picket())
	main.economy.port = "kestrel"
	_tap_art(c, Cockpit.CRUISE_HIT)
	check(main.cruise.state == Cruise.State.SPOOL and main.cruise.target == "picket", "CRUISE spools the drive up")
	_tap_art(c, Cockpit.ARM_HIT)
	check(not c.armed, "no arming in cruise")
	_tap_art(c, Cockpit.DOCK_HIT)
	check(main.cruise.autopilot, "AUTOPILOT takes the stick")
	var took: float = _cruise_for(main, 500.0)
	print("autopilot to Picket: %.0fs" % took)
	check(not main.cruise.active() and took > 90.0 and took < 270.0, "and takes a few minutes (%ds)" % roundi(took))
	var short: float = main.flight.position.distance_to(main.docking.picket())
	check(absf(short - 500.0) < 20.0 and main.flight.velocity.length() <= Docking.DOCK_SPEED, "dropping out short of it, slow enough to dock")
	check(main.flight.forward().angle_to(main.docking.picket() - main.flight.position) < 0.2, "facing the outpost")
	main._physics_process(1.0 / 60.0)
	check(main.docking.system.anchor == "picket" and main.docking.picket() == Vector3.ZERO, "and the outpost holds still when you are there")

	# Home again: the autopilot lines up with the door.
	_free_at(main, main.docking.picket() + Vector3(0, 100, 600), main.docking.mouth())
	main.economy.port = "picket"
	_tap_art(c, Cockpit.CRUISE_HIT)
	_tap_art(c, Cockpit.DOCK_HIT)
	took = _cruise_for(main, 500.0)
	print("autopilot to Kestrel: %.0fs" % took)
	var off: Vector3 = main.flight.position - main.docking.mouth()
	print("arrived at ", off, " facing ", main.flight.forward())
	check(took < 270.0 and off.z < -400.0 and main.flight.forward().z > 0.85, "arriving in front of Kestrel's door")

	# Even from behind the station it goes round, not through.
	_home(main)
	_free_at(main, main.docking.mouth() + Vector3(0, 50, 9000), main.docking.picket())
	main.cruise.engage(main.flight, "kestrel")
	main.cruise.target = "kestrel"
	main.cruise.autopilot = true
	_cruise_for(main, 120.0)
	off = main.flight.position - main.docking.mouth()
	print("from behind ended at ", off, main.cruise.active())
	check(off.z < -400.0, "from behind, the autopilot goes round to the front")

	# No top speed: keep the throttle up with nothing ahead and it keeps gaining.
	_home(main)
	_free_at(main, Vector3(0, 0, -5000), Vector3(0, 100000000, 0))
	main.cruise.engage(main.flight, "picket")
	_cruise_for(main, 13.0)
	var ten: float = main.cruise.speed
	check(main.cruise.doing == "ACCELERATING", "and the dashboard says it is accelerating")
	_cruise_for(main, 30.0)
	var forty: float = main.cruise.speed
	check(ten > 9000.0 and forty > ten + 25000.0, "there is no top speed (%d then %d M/S)" % [roundi(ten), roundi(forty)])
	c.press(2, c.to_canvas(Vector2(57, 732)))
	_cruise_for(main, 1.0)
	var held: float = main.cruise.speed
	_cruise_for(main, 3.0)
	check(absf(main.cruise.speed - held) < 1.0 and main.cruise.doing == "HOLDING", "throttle in the middle holds the speed")
	c.drag(2, c.to_canvas(Vector2(40, 778)))
	_cruise_for(main, 5.0)
	check(main.cruise.speed < held - 5000.0, "throttle down brakes")
	c.release(2)

	# By hand at the three quarter mark, the drive comes in and stops at the station.
	_home(main)
	_free_at(main, main.docking.mouth() + Vector3(0, 0, -200000), main.docking.mouth())
	main.economy.port = "picket"
	main.cruise.engage(main.flight, "kestrel")
	_cruise_for(main, 4.0)
	main.flight.throttle = Cruise.SWEET
	took = _cruise_for(main, 300.0)
	check(absf(main.cruise.clear_of("kestrel", main.flight.position)) < 5.0, "flying by hand, the drive stops at the station (%.0fs)" % took)

	# The same for every kind of world, from a long way out at full throttle.
	for body in ["planet", "moon", "giant", "sun"]:
		_home(main)
		var system: StarSystem = main.docking.system
		var radius := system.radius(body)
		_free_at(main, system.local(body) + Vector3(0.3, 1.0, 0.2).normalized() * radius * 4.0, Vector3.ZERO)
		var shift: Vector3 = system.keep(main.flight.position)
		main._shift(shift)
		main.flight.basis = Basis.looking_at((system.local(body) - main.flight.position).normalized())
		main.economy.port = "picket" if body == "moon" else "kestrel"
		main.cruise.engage(main.flight, "kestrel" if body == "moon" else "picket")
		check(main.cruise.target == body, "pointing at %s aims the drive at it" % StarSystem.NAMES[body])
		main.cruise.autopilot = body == "planet"
		var took_down := _cruise_for(main, 300.0)
		var lock: float = main.cruise.lock_of(body)
		var off_by: float = absf(main.flight.position.distance_to(system.local(body)) - lock)
		check(not main.cruise.active() and off_by < maxf(radius * 0.001, 50.0),
			"flying up to %s, you come out %s above it (%.0fs)" % [StarSystem.NAMES[body], Controls.far(lock - radius), took_down])
		main.flight.throttle = 1.0
		main.flight.velocity = main.flight.forward() * main.flight.top_speed
		main.flight.position = system.local(body) + (main.flight.position - system.local(body)).normalized() * (radius + system.floor_of(body) + 100.0)
		main.flight.basis = Basis.looking_at((system.local(body) - main.flight.position).normalized())
		for i in 600:
			main._physics_process(1.0 / 60.0)
		var height: float = main.flight.position.distance_to(system.local(body)) - radius
		# A solid world can be flown right down to: its ground stops you instead.
		if Surface.solid(system.places[body]):
			check(main.space.landfall.active() and main.space.landfall.above_ground() >= Landfall.CLEAR - 1.0,
				"and can fly on down, but not into the ground")
		else:
			check(height >= system.floor_of(body) - radius * 1.0e-6 - 2.0, "and cannot fly into it")

	_home(main)
	_free_at(main, Vector3(0, 0, -5000), main.docking.picket())
	main.cruise.engage(main.flight, "picket")
	main.cruise.autopilot = true
	_cruise_for(main, 4.0)
	c.press(0, c.to_canvas(Vector2(160, 740)))
	c.drag(0, c.to_canvas(Vector2(160, 740)) + Vector2(150, 0))
	main._physics_process(1.0 / 60.0)
	check(main.cruise.cruising() and not main.cruise.autopilot, "a drag takes the ship back from the autopilot")
	c.release(0)
	_tap_art(c, Cockpit.CRUISE_HIT)
	check(not main.cruise.active() and main.flight.velocity.length() <= Docking.DOCK_SPEED, "DROP OUT returns to ordinary flight")

	# Pirates on the way pull the ship out.
	_home(main)
	main.economy.port = "kestrel"
	# No cry for help on the way, or the drive would go to that instead.
	for hauler in main.economy.trade.haulers:
		hauler.state = Trade.State.ROUTE
	main._unmark()
	_free_at(main, Vector3(0, 0, -5000), main.docking.picket())
	main.cruise.engage(main.flight, "picket")
	main.cruise.autopilot = true
	main._ambush_due = true
	main._ambush_at = 0.3
	for s in range(1, 200):
		main.rng.seed = s
		if main.rng.randf() < main.ambush_chance(main.economy.cargo_value()):
			main.rng.seed = s
			break
	_cruise_for(main, 200.0)
	check(not main.cruise.active() and main.combat.ambush > 0 and main.flight.velocity.length() < 100.0, "pirates pull you out of cruise")
	_tap_art(c, Cockpit.CRUISE_HIT)
	check(not main.cruise.active(), "and the drive stays off while they are close")
	main.combat.leave()

	# A whole run from the pad to the outpost's deck, on autopilot.
	main.restart()
	await process_frame
	_home(main)
	main.docking.traffic.ships.clear()
	main.launch()
	var time := 0.0
	var engaged := false
	main._ambush_due = false
	while time < 500.0 and not (main.docked and main.economy.port == "picket"):
		main._physics_process(1.0 / 60.0)
		time += 1.0 / 60.0
		if main.docking.phase == Docking.Phase.FREE and not main.cruise.active():
			main.flight.throttle = 1.0 if not engaged else 0.35
			if not engaged and c.cruise_blocked() == "" and not main.docking.inside:
				engaged = true
				_tap_art(c, Cockpit.CRUISE_HIT)
				_tap_art(c, Cockpit.DOCK_HIT)
			elif engaged and main.docking.can_hail(main.flight):
				main.docking.hail(main.flight)
	print("pad to pad: %.0fs" % time)
	check(main.docked and time < 320.0, "a whole run to Picket Rock takes a few minutes (%ds)" % roundi(time))


## Every ship you can see is one of the station's: solid, shot-proof cover, and
## gone only by flying off far enough to light its drive.
func _test_real_ships(main: Node) -> void:
	var t := Traffic.new(5)
	var seen_far := false
	var popped := false
	var last := {}
	for i in 15 * 60 * 10:
		t.step(1.0 / 15.0)
		for k in t.ships.size():
			var ship := t.ships[k]
			seen_far = seen_far or ship.state != Traffic.State.AWAY and ship.position.z < -2000.0
			if last.has(k) and (last[k] == Traffic.State.AWAY) != (ship.state == Traffic.State.AWAY):
				popped = popped or ship.position.z > -Traffic.JUMP_NEAR + 1.0
			last[k] = ship.state
	check(seen_far, "ships fly far out from the station")
	check(not popped, "no ship appears or vanishes close to the station")

	var d := Docking.new()
	var f := Flight.new()
	var flyer: Traffic.Ship = d.traffic.ships[0]
	flyer.state = Traffic.State.LEAVING
	flyer.path = PackedVector3Array([Vector3(0, 0, -900), Vector3(0, 0, -901)])
	flyer.leg = 1
	flyer.speed = 0.0
	d.traffic.put(flyer, Vector3(0, 0, -900))
	f.position = d.mouth() + flyer.position + Vector3(2, 0, 0)
	check(d.step(0.0, f) == "bumped", "you cannot fly through another ship")

	var k := Combat.new()
	f.position = d.mouth() + flyer.position + Vector3(0, 0, -200)
	f.basis = Basis.looking_at(Vector3.BACK)
	k.watch(d.traffic, d.mouth(), 1.0 / 60.0)
	var seen: Array = k.civilians.filter(func(p: Combat.Pirate) -> bool: return p.civil == flyer)
	check(seen.size() == 1 and k.aim(f).is_equal_approx(f.forward()), "a passing ship can be seen, and aim assist leaves it alone")
	k.target = seen[0]
	var full: float = seen[0].shield
	for i in 30:
		k.step(1.0 / 60.0, f, true, [2, 2, 2])
	check(seen[0].shield < full, "and shots hurt it")
	check(k.events.is_empty() == false and k.events.any(func(e: Array) -> bool: return e[0] == "struck"), "which the law hears about")

	var w := Combat.new()
	var row := {"at": Vector3.ZERO, "heading": Vector3.FORWARD, "round": 500.0, "faction": 0, "force": [0, 0, 0],
		"ships": [{"id": 7, "power": 0, "size": 1, "key": "a"}, {"id": 8, "power": 0, "size": 2, "key": "b"}]}
	w.set_fleets([row])
	check(w.hulls.is_empty() and w.guards.size() == 2 and w.everyone().size() == 2, "big ships on guard are ships you can fight")
	var guard: Combat.Pirate = w.guards[0]
	var hull: float = guard.parts["HULL"]
	w.hit(guard, 500.0, guard.position, "HULL", true)
	w.set_fleets([row])
	check(w.guards[0] == guard and guard.parts["HULL"] < hull, "and stay hurt")
	f.position = guard.position + Vector3(0, 100, 0)
	for i in 120:
		w.step(1.0 / 60.0, f, false, [2, 2, 2])
	check(w.shots.is_empty(), "they hold their fire until you are charged")
	guard.charged = true
	var fired := false
	for i in 600:
		w.invulnerable = true
		f.position = guard.position + Vector3(0, 100, 0)
		w.step(1.0 / 60.0, f, false, [2, 2, 2])
		fired = fired or not w.shots.is_empty()
	check(fired, "then their turrets open up")
	guard.parts["HULL"] = 0.0
	w.step(1.0 / 60.0, f, false, [2, 2, 2])
	check(w.guards.size() == 1 and w.wrecks.size() == 1 \
		and w.events.any(func(e: Array) -> bool: return e[0] == "boom" and e[2] == guard), "and one destroyed leaves a wreck")


## A ship of Kestrel's traffic, held still out in front of the door.
func _bystander(main: Node, kind: int) -> Traffic.Ship:
	var t: Traffic = main.docking.traffic
	var ship: Traffic.Ship = t.ships[kind]
	main.port_real = false      ## a stand-in, not one of the market's ships
	t.real = false
	ship.id = -1
	ship.faction = Traffic.CALLERS[kind]
	for other in t.ships:
		other.state = Traffic.State.AWAY
		other.wait = 10000.0
	ship.state = Traffic.State.LEAVING
	ship.fleeing = false
	t.put(ship, Vector3(0, 0, -600))
	ship.path = PackedVector3Array([ship.at, Vector3(0, 0, -20000)])
	ship.leg = 1
	ship.speed = 0.0
	return ship


func _test_law(main: Node, c: Controls) -> void:
	main.restart()
	await process_frame
	main.docking.traffic = Traffic.new(3)
	_home(main)
	main.docking.traffic.use(main.docking.shape())
	var e: Economy = main.economy
	var law: Law = e.law
	check(not law.wanted() and law.standing[Law.LAWGIVER] == 0.0, "a new pilot owes nobody")

	var ship := _bystander(main, 3)
	_free_at(main, main.docking.mouth() + Vector3(0, 0, -900), main.docking.mouth() + ship.position)
	main._physics_process(1.0 / 60.0)
	check(main.combat.civilians.size() == 1, "the hauler outside is on the scope")
	var hauler: Combat.Pirate = main.combat.civilians[0]
	hauler.hits = 5.0
	main.combat.events.append(["struck", hauler.position, hauler])
	main._feel()
	check(not law.wanted() and ship.fleeing, "one stray shot gets a warning, and it runs")
	hauler.hits = 30.0
	main.combat.events.append(["struck", hauler.position, hauler])
	main._feel()
	check(law.fine == Law.ASSAULT_FINE and law.standing[ship.faction] < 0.0, "keep shooting and there is a bounty")
	for i in int((main.PATROL_AFTER + 0.5) * 60):
		main._physics_process(1.0 / 60.0)
	check(main.combat.patrolled() and main.combat.hold_fire and c.card_shown(), "the patrol comes and asks for the money first")
	var shield: float = main.combat.shield
	for i in 60 * 5:
		main._physics_process(1.0 / 60.0)
	check(main.combat.shield == shield, "they hold their fire while you think")
	var money: int = e.credits
	_tap_art(c, c.pay_rect())
	check(not law.wanted() and e.credits == money - Law.ASSAULT_FINE and not main.combat.patrolled(), "paying sends them home")
	check(not hauler.charged, "and attacking the same ship again is a new offence")

	# Destroying a ship.
	ship = _bystander(main, 2)
	_free_at(main, main.docking.mouth() + Vector3(0, 0, -900), main.docking.mouth() + ship.position)
	main._physics_process(1.0 / 60.0)
	var freighter: Combat.Pirate = main.combat.civilians[0]
	main.combat.hurt(freighter, 1000.0, "HULL")
	main.combat._bury()
	main._feel()
	check(ship.state == Traffic.State.AWAY and law.fine == Law.KILL_FINE, "a destroyed ship is gone, and costs far more")
	check(law.distrusted("kestrel") == false, "one freighter does not make Kestrel cold")
	for i in int((main.PATROL_AFTER + main.ANSWER_TIME + 8.0) * 60):
		main.combat.shield = 100.0
		main.combat.hull = 100.0
		main._physics_process(1.0 / 60.0)
	check(main.combat.patrolled() and not main.combat.hold_fire, "ignore them and they open fire")
	main.flight.position = main.docking.mouth() + Vector3(0, 0, -6000)
	main._physics_process(1.0 / 60.0)
	check(not main.combat.patrolled() and law.wanted(), "you can run, but the bounty stays")

	_free_at(main, main.docking.mouth() + Vector3(0, 0, -200), main.docking.mouth())
	_tap_art(c, Cockpit.DOCK_HIT)
	check(not main.docking.cleared and c.card_shown(), "Kestrel will not take you with a bounty, and offers to settle")
	e.credits = 100
	e.cargo[0] = 4
	_tap_art(c, c.pay_rect())
	check(e.credits == 0 and e.cargo[0] == 0 and not law.wanted(), "short of money, the cargo goes too")
	_tap_art(c, Cockpit.DOCK_HIT)
	check(main.docking.cleared, "and then the door opens again")

	law.like(Law.LAWGIVER, -100.0)
	check(law.distrusted("kestrel") and not law.distrusted("picket") and e.take(0) != "", "a bad name at Kestrel closes its job board")
	e.law.fine = 77
	e.save("user://test_law.cfg")
	var again := Economy.new(2)
	again.load_save("user://test_law.cfg")
	check(again.law.fine == 77 and again.law.standing[Law.LAWGIVER] == law.standing[Law.LAWGIVER], "standing and bounty are saved")
	main.restart()
	await process_frame
	check(not main.economy.law.wanted() and main.economy.law.standing[Law.LAWGIVER] == 0.0, "starting over wipes the slate")


## A freighter of this system, set half way from the station to the outpost.
func _runner(e: Economy) -> Market.Ship:
	for h: Market.Ship in e.market.ships.values():
		if h.job == Market.Job.FREIGHTER and h.home == e.system and h.state == Trade.State.PORT:
			e.market._set_off(h, e.system, "kestrel", e.system, "picket")
			h.started = e.market.clock - h.duration * 0.5
			e.trade.look(e)
			return h
	return null


## A freighter part of the way along, with pirates on it.
func _jumped(main: Node) -> Market.Ship:
	var e: Economy = main.economy
	var h := _runner(e)
	h.good = 0
	h.load = 16
	e.trade.attack(h, e)
	main._physics_process(1.0 / 60.0)
	return h


func _test_trade(main: Node, c: Controls) -> void:
	var e := Economy.new(4)
	var m: Market = e.market
	check(m.ships.values().any(func(h: Market.Ship) -> bool: return h.job == Market.Job.MINER)
		and m.ships.values().any(func(h: Market.Ship) -> bool: return h.job == Market.Job.FREIGHTER), "there are miners and freighters")
	check(m.ships.values().all(func(h: Market.Ship) -> bool: return h.name != "" and h.faction >= 0), "each with a name and an owner")
	# Half empty shelves give them something to do.
	for p in Economy.PORTS:
		for good in Industry.COUNT:
			if m.place(-1, p).make[good] <= 0.0 or good == Industry.ORE:
				e.stock[p][good] *= 0.4
	for i in 1200:
		e.tick(1.0)
	var moved := 0.0
	for good in Industry.COUNT:
		moved += m.delivered[good]
	check(moved > 100.0 and m.delivered[Industry.ORE] > 0.0, "they carry goods, ore and all (%.0f crates in 20 minutes)" % moved)

	# What a ship is carrying never arrives if it is lost.
	var got: Array[float] = []
	for robbed: bool in [false, true]:
		var one := Economy.new(5)
		var h: Market.Ship = one.market.ships.values().filter(func(s: Market.Ship) -> bool: return s.job == Market.Job.FREIGHTER)[0]
		one.market.ships = {h.id: h}
		one.market._queue.clear()
		one.market._set_off(h, -1, "kestrel", -1, "picket")
		h.good = Industry.FOOD
		h.load = 16
		one.stock["picket"][Industry.FOOD] = 20.0
		if robbed:
			one.trade.lose(h, one)
		one.market._rng.seed = 3
		one.market._fly(h.duration + 4.0)
		got.append(one.stock["picket"][Industry.FOOD])
		if robbed:
			check(one.market.ships.is_empty(), "a lost ship is gone")
			one.market._fly(Market.REPLACE)
			check(one.market.ships.size() == 1, "until its owner has another")
	check(got[0] == 36.0 and got[1] == 20.0, "its load arrives, or never does (%.0f, %.0f)" % [got[0], got[1]])

	main.restart()
	await process_frame
	main.docking.traffic.ships.clear()
	_home(main)
	var t: Trade = main.economy.trade
	for i in 60 * 120:
		t.tick(1.0, main.economy)
	check(t.mayday() == null and not main.docking.system.marked, "no distress call comes up without a raid")
	var war := Economy.new(6)
	war.market.raided[war.system] = 0
	var called: Market.Ship = null
	for i in 3600:
		war.tick(1.0)
		if war.trade.mayday() != null:
			called = war.trade.mayday()
			break
	check(called != null and war.market.ships.get(called.id) == called and war.market.visible(war.system).has(called),
		"a real raid on a ship in your system sends a mayday")
	if called != null:
		check(called.progress > 0.0 and called.progress < 1.0, "from where it was caught, part of the way along")
		war.market.listening = false
		for i in int(Trade.RAID_TIME) + 5:
			war.trade.tick(1.0, war)
		check(called.gone or called.state != Trade.State.ATTACKED, "and unanswered it is lost or gets away")
	_free_at(main, Vector3(0, 0, -5000), main.docking.picket())
	var h := _jumped(main)
	var system: StarSystem = main.docking.system
	check(system.marked and main.combat.message == "MAYDAY FROM %s" % h.name, "a hauler in trouble calls, and is marked")
	var far: float = system.local("distress").distance_to(main.flight.position)
	check(far > 50000.0 and main.combat.convoy == null, "far off, out on the run")
	main.flight.basis = Basis.looking_at((system.local("distress") - main.flight.position).normalized())
	_tap_art(c, Cockpit.CRUISE_HIT)
	check(main.cruise.target == "distress", "pointing at the red mark aims the drive at it")
	_tap_art(c, Cockpit.DOCK_HIT)
	_cruise_for(main, 200.0)
	main._physics_process(1.0 / 60.0)
	check(main.combat.convoy != null and main.combat.raiding() and main.flight.position.distance_to(main.combat.convoy.position) < 900.0,
		"arriving, you find the hauler and the pirates")
	var left: float = h.wait
	for i in 60 * 12:
		main._physics_process(1.0 / 60.0)
	check(main.combat.convoy.shield < main.combat.convoy.full_shield and main.combat.shield == 100.0, "they are after the hauler, not you")
	check(h.wait == left, "and its clock waits for you")
	var money: int = main.economy.credits
	for p in main.combat.pirates:
		main.combat.hurt(p, 1000.0, "HULL")
	main.combat._bury()
	main._feel()
	main._physics_process(1.0 / 60.0)
	check(h.state == Trade.State.ROUTE and main.economy.credits > money and not system.marked, "beat them and it pays you")
	check(main.combat.countdown < 0.0, "no further waves follow")

	# Turning on it yourself: nobody sees, and some of the load is yours.
	var hauler: Combat.Pirate = main.combat.convoy
	hauler.hits = hauler.full_hull
	main.combat.hurt(hauler, 1000.0, "HULL")
	main.combat._bury()
	main._feel()
	main._physics_process(1.0 / 60.0)
	check(main.economy.cargo[0] == 8 and not main.economy.law.wanted() and main.combat.convoy == null, "rob one in deep space and there is no bounty")

	# One that gets away tells on you.
	_free_at(main, Vector3(0, 0, -5000), main.docking.picket())
	h = _runner(main.economy)
	h.grudge = true
	main.economy.market._set_off(h, main.economy.system, "kestrel", main.economy.system, "picket")
	h.duration = 0.5
	main.economy.market._wake(h, main.economy.market.clock + 0.5)
	# Ships falling due take turns over the next ticks, so give this one its turn.
	for i in 600:
		main._physics_process(1.0 / 60.0)
		if h.state != Trade.State.ROUTE:
			break
	check(main.economy.law.fine == Law.ASSAULT_FINE, "a hauler you only shot reports you when it gets in")

	# Too late.
	main.economy.law.fine = 0
	h = _jumped(main)
	h.wait = 0.01
	var losses: int = main.economy.market.lost
	for i in 5:
		main._physics_process(1.0 / 60.0)
	check(h.state != Trade.State.ATTACKED and not system.marked, "ignore the call and it is decided without you")
	check(h.gone == (main.economy.market.lost > losses), "it gets away, or is lost with its load")

	h = _jumped(main)
	main.economy.save("user://test_trade.cfg")
	var again := Economy.new(9)
	again.load_save("user://test_trade.cfg")
	again.system = main.economy.system
	again.join(Market.new(main.atlas))
	var same := again.market.ships.values().filter(func(o: Market.Ship) -> bool: return o.name == h.name and o.home == h.home and o.load == 16)
	check(again.market.ships.size() == main.economy.market.ships.size() and same.size() >= 1, "every ship is saved, load and all")
	main.restart()
	await process_frame


func _test_galaxy(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var home: int = atlas.home()
	var settled := 0
	for star in atlas.stars:
		if atlas.settled(star.id):
			settled += 1
	check(atlas.stars.size() == 600 and settled == 300, "six hundred systems, three hundred of them settled")
	var hubs := 0
	var specials := 0
	var stations := 0
	var rocks := 0
	var cities := 0
	var camps := 0
	var apart := true
	var named: Dictionary = StarSystem.NAMES
	for star in atlas.stars:
		if not atlas.settled(star.id):
			continue
		var lay := StarSystem.new()
		lay.build(atlas.layout(star.id))
		for port: Dictionary in atlas.ports(star.id):
			apart = apart and lay.places.has(port.id)
			if port.has("on"):
				cities += int(port.city)
				camps += int(not port.city)
			elif port.hub:
				hubs += 1
			elif StarSystem.outpost(port.id):
				rocks += 1
			elif Industry.special(port.id):
				specials += 1
			else:
				stations += 1
		for place: String in lay.places:
			# Cities and camps are on the ground on purpose.
			if lay.places[place].kind == "station" and not lay.on_ground(place):
				for body: String in lay.bodies():
					apart = apart and lay.offset_between(place, body).length() > lay.radius(body) * 1.05
	StarSystem.NAMES = named
	check(hubs == Atlas.HUBS and stations > 450 and stations < 560 and rocks > 360 and rocks < 440,
		"eight hubs, about five hundred stations and four hundred outposts (%d, %d, %d)" % [hubs, stations, rocks])
	check(specials > 120 and specials < 260, "and a couple of hundred stations with one job (%d)" % specials)
	check(apart, "every one of them is in its system, clear of the ground")
	check(cities > 40 and cities < camps and camps < 300,
		"cities are rare and camps common (%d cities, %d camps)" % [cities, camps])
	var bare := []
	var kinds := {}
	for star in atlas.stars:
		for p: Dictionary in atlas.layout(star.id):
			if p.radius > 0.0 and p.kind != "star":
				if not p.has("look") or (p.kind == "moon") != (p.look in [Worlds.ICE_MOON, Worlds.VOLCANIC, Worlds.CRATERED, Worlds.LUMP]) and not p.has("map"):
					bare.append("%s %s" % [star.name, p.label])
				else:
					kinds[p.look] = true
				if p.has("map"):
					check_map(p.map)
		if star.name == "Sol":
			var ours := StarSystem.new()
			ours.build(atlas.layout(star.id))
			ours.belt = atlas.belt(star.id)
			ours.set_belt(77)
			check(ours.belt > 2.0 * StarSystem.AU and ours.sites.has("belt"), "Sol has its asteroid belt to fly to")
			ours.set_rings()
			check(ours.sites.has("ring:p6") and ours.sites.has("ring:p7"), "and rings round Saturn and Uranus")
			ours.reframe("ring:p6")
			var ring := ours.ring_at(Vector3.ZERO)
			check(ring.get("world", "") == "p6" and absf(ring.h - 60.0) < 1.0 and absf(ring.out - 1.62) < 0.001,
				"the place in the rings lies just over the rocks")
			ours.keep(Vector3.ZERO + ring.a * 30000.0)
			check(ours.anchor == "p6", "in a ring you go round with its planet")
			ours.reframe("ring:p6")
			check(ours.ring_at(ring.up * 20000.0).is_empty(), "well above the ring there are no rocks")
			var paint := Sky3D.new()
			paint.build(Vector3.UP)
			check(paint.ring_density(1.6) > 0.1 and paint.ring_density(1.94) < paint.ring_density(1.85) and paint.ring_density(2.5) == 0.0,
				"the rocks thin out where the painted ring does")
			ours.reframe("belt")
			check(ours.in_belt(Vector3.ZERO) and not ours.in_belt(Vector3(0, 0.1 * StarSystem.AU, 0)), "and you know when you are in it")
	check(bare.is_empty(), "every planet and moon has a look that suits it %s" % [bare.slice(0, 5)])
	for kind in range(Worlds.LUMP + 1):
		if not kinds.has(kind):
			check(false, "no world anywhere has look %d" % kind)
	StarSystem.NAMES = named
	check(main.economy.system == home and Economy.PORT_SHORT.kestrel == "KESTREL", "a new pilot starts at Kestrel")
	var sol: GalaxyMap.Star
	var sirius: GalaxyMap.Star
	for star in atlas.stars:
		if star.name == "Sol":
			sol = star
		elif star.name == "Sirius":
			sirius = star
	check(absf(atlas.at(sol.id).distance_to(atlas.at(sirius.id)) - 8.6) < 0.2, "real stars sit where they are")
	var reachable := true
	for star in atlas.stars:
		if atlas.settled(star.id) and star.id != home and atlas.route(home, star.id).is_empty():
			reachable = false
	check(reachable, "gates join every settled system")

	# The map: open it from the button, pick a neighbour and set a course.
	var map: StarMap = main.star_map
	var next: int = atlas.gates(home)[0]
	map.touch(0, map.button_rect().get_center())
	check(map.shown and c.map_open, "the MAP button opens the galaxy")
	map.selected = next
	map.touch(0, map.course_rect().get_center())
	check(main.economy.course == next, "SET COURSE takes it")
	map.zoom = 6.0
	map.focus = atlas.at(next)
	map.selected = home
	map.touch(1, map.project(atlas.at(next)))
	map.lift(1)
	check(map.selected == next, "tapping a star picks it")
	var turned: float = map.yaw
	map.touch(2, map.view_rect().get_center())
	map.slide(2, map.view_rect().get_center() + Vector2(60, 0))
	map.lift(2)
	check(map.yaw != turned and map.selected == next, "dragging turns the hologram")
	map.touch(0, map.close_rect().get_center())
	check(not map.shown and not c.map_open, "CLOSE shuts it")

	# Through the gate.
	main.economy.stock["kestrel"][Industry.FOOD] = 7.0
	var ring := "gate:%d" % next
	check(main.docking.system.gates().size() == atlas.gates(home).size(), "one gate for each system linked to")
	main.set_course(-1)
	main._shift(main.docking.system.reframe(ring))  # exact numbers need measuring from close by
	_free_at(main, main.docking.system.local(ring) + Vector3(0, 0, 300), main.docking.system.local(ring))
	main.flight.throttle = 0.5
	for i in 1200:
		main._physics_process(1.0 / 60.0)
		if main.jumping > 0.0:
			break
	check(main.jumping > 0.0, "flying into the ring starts the jump")
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(main.economy.system == next, "and you come out where that gate leads")
	check(main.economy.market.shelf(home, "kestrel")[Industry.FOOD] < 30.0, "the shelves you left stay as you left them")
	check(Economy.PORT_SHORT.kestrel != "KESTREL", "with its own station")
	check(main.flight.position.distance_to(main.docking.system.local("gate:%d" % home)) < 400.0, "beside the gate back")
	check(Law.LAWGIVER == atlas.owner(next), "and its own law")
	main.save()
	var again := Economy.new(3)
	again.load_save(main.save_path)
	check(again.system == next and again.galaxy_seed == main.economy.galaxy_seed, "where you are is saved")

	main.set_course(home)
	main.start_jump()
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(main.economy.system == home and Economy.PORT_SHORT.kestrel == "KESTREL", "the gate leads back")
	main.dock("picket")
	check(main.docking.picket() == Vector3.ZERO and main.flight.position.length() < 500.0, "a game saved at the outpost comes back on its deck")
	await main.restart()
	check(main.economy.system == main.atlas.home(), "a restart begins at home")


func _test_system_map(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var e: Economy = main.economy
	var home: int = e.system
	var map: StarMap = main.star_map
	var view: SystemMap = main.system_map
	map.touch(0, map.button_rect().get_center())
	map.touch(0, map.system_rect().get_center())
	check(view.shown and view.viewing == home, "SYSTEM MAP opens the system picked on the star map")
	var whole := true
	for p: Dictionary in atlas.layout(home):
		whole = whole and view.nodes.has(p.name)
	check(whole, "it shows every planet, moon, station and gate")
	var apart := true
	for a: String in view.nodes:
		for b: String in view.nodes:
			apart = apart and (a == b or view.nodes[a].at.distance_to(view.nodes[b].at) >= 24.0)
	check(apart, "with room to tap each one")
	check(view.nodes.sun.at.x < view.nodes.planet.at.x and view.nodes.planet.at.x < view.nodes.giant.at.x, "the sun on the left and the planets going out")
	check(view.nodes.moon.at.y > view.nodes.giant.at.y and absf(view.nodes.moon.at.x - view.nodes.giant.at.x) < 1.0, "a moon hangs below its planet")
	check(view.nodes.picket.at.x > view.nodes.moon.at.x and absf(view.nodes.picket.at.y - view.nodes.moon.at.y) < 1.0, "a station sits beside what it circles")
	var was: Vector2 = view.scroll
	view.touch(1, Vector2(250, 300))
	view.slide(1, Vector2(100, 300))
	view.lift(1)
	check(view.scroll.x < was.x, "dragging looks along the line")
	_tap_node(view, "moon")
	check(e.picked == "moon" and view.gps() == "moon" and view.shown, "a tap sets the GPS")
	view.touch(0, view.back_rect().get_center())
	check(not view.shown and map.shown, "STAR MAP goes back")
	map.touch(0, map.system_rect().get_center())
	view.touch(0, view.close_rect().get_center())
	check(not view.shown and not map.shown and not c.map_open, "CLOSE goes back to the cockpit")

	# A place in the next system.
	var next: int = atlas.gates(home)[0]
	map.touch(0, map.button_rect().get_center())
	map.selected = next
	map.touch(0, map.system_rect().get_center())
	_tap_node(view, "planet")
	check(e.course == next and e.picked == "" and e.usual_course() == "gate:%d" % next, "a place elsewhere sends the GPS to the gate")
	check(view.gps() == "planet", "and the far map shows what was picked")
	main.save()
	var again := Economy.new(3)
	again.load_save(main.save_path)
	check(again.goal_system == next and again.goal_place == "planet", "the far GPS is saved")
	view.touch(0, view.close_rect().get_center())
	main.start_jump()
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(e.system == next and e.picked == "planet" and e.usual_course() == "planet", "on arrival the GPS leads to it")
	main.set_course(home)
	check(e.picked == "" and e.goal_system == -1, "a new course takes over")
	await main.restart()


func _tap_node(view: SystemMap, name: String) -> void:
	view.scroll = Vector2.ZERO
	var at: Vector2 = view.nodes[name].at
	view.scroll = Vector2(minf(180.0 - at.x, 0.0), minf(300.0 - at.y, 0.0))
	view._hold_scroll()
	view.touch(3, view.on_glass(name))
	view.lift(3)


## Takes the next leg of the course: through a ring, or by lining up and running the drive.
## Super cruise through a gate and out the other side, and a jump to a star without leaving it.
func _test_through(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var home: int = main.economy.system
	var next: int = atlas.gates(home)[0]
	var ring := "gate:%d" % next
	_home(main)
	main.docking.traffic.ships.clear()

	for steering: bool in [true, false]:
		var name := "the autopilot" if steering else "flying by hand"
		await main.restart()
		_home(main)
		main.docking.traffic.ships.clear()
		main.set_course(next)
		var system: StarSystem = main.docking.system
		main._shift(system.reframe(ring))
		var start: Vector3 = system.local(ring) + (system.local("kestrel") - system.local(ring)).normalized() * 400000.0
		_free_at(main, start, system.local(ring))
		main._shift(system.reframe(ring))
		_free_at(main, system.local(ring) + (system.local("kestrel") - system.local(ring)).normalized() * 400000.0, system.local(ring))
		main.cruise.engage(main.flight, main.economy.usual_course())
		main.cruise.autopilot = steering
		check(main.cruise.target == ring, "%s: the drive makes for the gate" % name)
		var slowest := INF
		var dropped := false
		var fast := false
		for i in 60 * 600:
			main._physics_process(1.0 / 60.0)
			main.combat.countdown = -1.0
			fast = fast or main.cruise.speed > 2000.0
			if fast and main.jumping <= 0.0:
				slowest = minf(slowest, main.cruise.speed)
				dropped = dropped or not main.cruise.active()
			if main.jumping > 0.0:
				break
		check(main.jumping > 0.0 and not dropped, "%s: flown through the ring without dropping out" % name)
		check(slowest >= Cruise.GATE_SPEED - 1.0, "%s: it only slows to %d" % [name, roundi(slowest)])
		for i in int(Main.JUMP_TIME * 60) + 2:
			main._physics_process(1.0 / 60.0)
		check(main.economy.system == next and main.cruise.cruising() and main.cruise.autopilot == steering, "%s: still in super cruise on the other side" % name)
		var after := INF
		for i in 180:
			main._physics_process(1.0 / 60.0)
			after = minf(after, main.cruise.speed)
		check(main.cruise.cruising() and main.jumping <= 0.0, "%s: and it stays on" % name)
		check(after >= Cruise.GATE_SPEED - 1.0, "%s: without braking for the ring behind (%d)" % [name, roundi(after)])

	# A jump by drive, from super cruise.
	var from := -1
	var to := -1
	for a in atlas.stars:
		if atlas.settled(a.id) or a.id == home:
			continue
		if from < 0:
			from = a.id
		elif atlas.distance(from, a.id) < Atlas.JUMP_MAX and atlas.distance(from, a.id) > 1.0 and not atlas.gates(from).has(a.id):
			to = a.id
			break
	check(to >= 0, "two stars a jump apart")
	await main.restart()
	main.jump_to = from
	main._by_gate = false
	main._come_out()
	main.economy.fuel = Economy.TANK
	main.set_course(to)
	var out := Vector3(0, 3.0e10, 0)
	_free_at(main, out, out + c.jump_aim * 100.0)
	main.cruise.engage(main.flight, "planet")
	for i in 400:
		main._physics_process(1.0 / 60.0)
	check(main.cruise.cruising() and c.jump_shown(), "JUMP is there in super cruise")
	main.flight.basis = Basis.looking_at(c.jump_aim)
	_tap_art(c, Cockpit.CRUISE_JUMP_HIT)
	check(main.charging > 0.0 and main.cruise.cruising(), "the drive spools up in super cruise")
	for i in int(Main.CHARGE_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(main.jumping > 0.0, "and fires")
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(main.economy.system == to and not main.cruise.active(), "out of super cruise at the other star")


## Coming in Elite's way: three quarters throttle arrives, flat out flies past.
func _test_overshoot(main: Node) -> void:
	await main.restart()
	await process_frame
	_home(main)
	main.docking.traffic.ships.clear()
	var cruise: Cruise = main.cruise
	for throttle: float in [Cruise.SWEET, 1.0]:
		var door: Vector3 = cruise.centre("kestrel")
		_free_at(main, door + Vector3(0, 0, -200000), door)
		main._shift(main.docking.system.reframe("kestrel"))
		_free_at(main, cruise.centre("kestrel") + Vector3(0, 0, -200000), cruise.centre("kestrel"))
		cruise.stop()
		cruise.engage(main.flight, "kestrel")
		cruise.target = "kestrel"
		var missed := 0.0
		for i in 60 * 400:
			if cruise.cruising():
				main.flight.throttle = throttle
				if cruise.passing == "" and missed == 0.0:
					main.flight.basis = Basis.looking_at(cruise.centre("kestrel") - main.flight.position)
			main._physics_process(1.0 / 60.0)
			main.combat.countdown = -1.0
			if cruise.passing == "kestrel" and missed == 0.0:
				missed = cruise.speed
			if not cruise.active() or missed > 0.0:
				break
		if throttle == Cruise.SWEET:
			check(missed == 0.0 and not cruise.active() and absf(cruise.clear_of("kestrel", main.flight.position)) < 5.0, "three quarters throttle arrives cleanly")
		else:
			check(missed > Cruise.DROP_MAX and missed < 5000.0 and cruise.cruising(), "full throttle flies past (%d m/s)" % roundi(missed))
	# Slowing down after a miss, you can still come round and stop.
	for i in 60 * 300:
		if not cruise.active():
			break
		main.flight.throttle = 0.5 if cruise.speed < Cruise.DROP_MAX else 0.2
		main.flight.basis = Basis.looking_at(cruise.centre("kestrel") - main.flight.position)
		main._physics_process(1.0 / 60.0)
		main.combat.countdown = -1.0
	check(not cruise.active(), "and you can come round and arrive")
	# Gravity: slow beside a world, free far from it.
	var body: String = main.docking.system.bodies().filter(func(b: String) -> bool: return b != "sun")[0]
	var radius: float = main.docking.system.radius(body)
	var near: float = cruise.gravity_limit(cruise.centre(body) + Vector3(radius * 1.1, 0, 0))
	var wide: float = cruise.gravity_limit(cruise.centre(body) + Vector3(radius * 20.0, 0, 0))
	check(near < wide / 20.0, "a world holds the drive down beside it (%d, %d m/s)" % [roundi(near), roundi(wide)])


func _jump(main: Node, by_gate: bool) -> void:
	if not by_gate:
		var at := Vector3(0, 0, -30000)
		_free_at(main, at, at + main.controls.jump_aim * 100.0)
		main.flight.throttle = 0.0
	main.start_jump(by_gate)
	if not by_gate:
		for i in int(Main.CHARGE_TIME * 60) + 2:
			main.flight.velocity = Vector3.ZERO
			main._physics_process(1.0 / 60.0)
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)


func _test_jumps(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var e: Economy = main.economy
	var home: int = e.system
	# The nearest unsettled star within a jump of somewhere settled, and that somewhere.
	var from := -1
	var to := -1
	var best := INF
	for a in atlas.stars:
		if not atlas.settled(a.id):
			continue
		for b in atlas.stars:
			if not atlas.settled(b.id) and atlas.distance(a.id, b.id) < best:
				best = atlas.distance(a.id, b.id)
				from = a.id
				to = b.id
	check(best < Atlas.JUMP_MAX and not atlas.plot(home, to).is_empty(), "there is a way to the wild from home")
	var tries := 0
	while e.system != from and tries < 40:
		tries += 1
		main.set_course(from)
		var by_gate: bool = e.by_gate
		if not by_gate:
			e.fuel = Economy.TANK
		_jump(main, by_gate)
	main.set_course(to)
	check(not e.by_gate and c.jump_ly > 0.0, "beyond the gates the course needs a jump")
	var from_here := Vector3(0, 0, -30000)
	_free_at(main, from_here, from_here + c.jump_aim.rotated(c.jump_aim.cross(Vector3.RIGHT).normalized(), 1.0) * 100.0)
	main.flight.throttle = 0.0
	e.fuel = Economy.TANK
	_tap_art(c, Cockpit.JUMP_HIT)
	check(main.charging <= 0.0 and c.jump_blocked() == "LINE UP WITH THE STAR", "the drive wants the nose on the star")
	_free_at(main, from_here, from_here + c.jump_aim * 100.0)
	e.fuel = 1.0
	_tap_art(c, Cockpit.JUMP_HIT)
	check(main.charging <= 0.0 and main.jumping <= 0.0, "no jump without the fuel")
	e.fuel = Economy.TANK
	main._physics_process(1.0 / 60.0)
	_tap_art(c, Cockpit.JUMP_HIT)
	check(main.charging == Main.CHARGE_TIME and main.jumping <= 0.0 and e.fuel == Economy.TANK, "lined up, JUMP starts the drive")
	for i in 300:
		main._physics_process(1.0 / 60.0)
	check(main.charging > 0.0 and main.jumping <= 0.0, "it takes its ten seconds")
	_tap_art(c, Cockpit.JUMP_HIT)
	check(main.charging <= 0.0 and e.fuel == Economy.TANK, "a second tap stops it and costs nothing")
	_tap_art(c, Cockpit.JUMP_HIT)
	main.flight.basis = Basis(main.flight.basis.y.normalized(), 0.6) * main.flight.basis
	main._physics_process(1.0 / 60.0)
	check(main.charging <= 0.0 and main.jumping <= 0.0, "turning off the star stops it")
	_free_at(main, from_here, from_here + c.jump_aim * 100.0)
	_tap_art(c, Cockpit.JUMP_HIT)
	for i in int(Main.CHARGE_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(main.jumping > 0.0 and e.fuel < Economy.TANK, "the drive fires, burns fuel and goes")
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	var system: StarSystem = main.docking.system
	check(e.system == to and e.wild and system.wild, "out to an unsettled star")
	var sun: Vector3 = system.local("sun")
	check(absf(main.flight.position.distance_to(sun) - main.cruise.lock_of("sun")) < 2000.0, "you arrive beside its sun")
	check(not main.space.station.visible and not main.space.gate.visible, "no station and no gate out here")
	check(not main.cruise.places().has("kestrel") and main.cruise.places().has("sun"), "the drive knows only what is there")
	for i in 120:
		main._physics_process(1.0 / 60.0)
	e.fuel = 10.0
	var before := e.fuel
	e.scoopable = true
	main.flight.position = system.local("sun") + Vector3(0, 0, system.radius("sun") * 1.6)
	main.flight.velocity = Vector3.ZERO
	main.flight.throttle = 0.0
	for i in 60:
		main._physics_process(1.0 / 60.0)
	check(e.fuel > before + 2.0, "close to the sun you scoop fuel")
	# Fly from the sun to the planet.
	_free_at(main, system.local("sun") + (system.local("planet") - system.local("sun")).normalized() * main.cruise.lock_of("sun") * 1.001, system.local("planet"))
	main.cruise.engage(main.flight, "planet")
	main.cruise.autopilot = true
	var took := _cruise_for(main, 500.0)
	check(main.cruise.clear_of("planet", main.flight.position) < 2000.0 and took < 300.0, "the autopilot reaches the planet (%ds)" % roundi(took))
	main.save()
	var again := Economy.new(2)
	again.load_save(main.save_path)
	check(again.system == to and is_equal_approx(again.fuel, e.fuel), "fuel and place are saved")
	# A tug back.
	var money := e.credits
	main.star_map.stranded = true
	main.rescue()
	check(main.docked and atlas.settled(e.system) and e.fuel == Economy.TANK and e.credits <= money, "a tug brings you in")
	# The mechanic fills the tank.
	main.hangar.page = ""
	e.fuel = 10.0
	e.credits = 500
	main.hangar._choose("MECHANIC")
	check(e.fuel == Economy.TANK and e.credits < 500, "the mechanic sells fuel")
	await main.restart()
	check(main.economy.fuel == Economy.TANK and not main.economy.wild, "a restart is at home with a full tank")


func _test_sway(main: Node, c: Controls) -> void:
	var s := Sway.new()
	var f := Flight.new()
	var fly := func(seconds: float) -> Vector2:
		var furthest := Vector2.ZERO
		for i in int(seconds * 60):
			f.step(1.0 / 60.0)
			s.tick(1.0 / 60.0, f.basis)
			if s.offset.length() > furthest.length():
				furthest = s.offset
		return furthest
	fly.call(1.0)
	check(s.offset == Vector2.ZERO, "flying straight, the cockpit is still")
	f.stick = Vector2(1, 0)
	fly.call(1.0)
	check(s.offset.x > 4.0 and s.offset.x < 9.0, "turning right leans it right (%.1f)" % s.offset.x)
	f.stick = Vector2(-1, 0)
	fly.call(1.0)
	check(s.offset.x < -4.0, "and turning left leans it left")
	f.stick = Vector2.ZERO
	fly.call(3.0)
	check(s.offset == Vector2.ZERO, "then it settles back")
	f.stick = Vector2(0, 1)
	var up: Vector2 = fly.call(0.5)
	check(up.y < -2.0, "pulling up lifts it (%.1f)" % up.y)
	# Wild turning and slow frames never carry it past the mirrored edge.
	var most := 0.0
	for i in 2000:
		f.stick = Vector2(1 if i % 40 < 20 else -1, 1 if i % 54 < 27 else -1)
		f.drifting = true
		f.step(0.05)
		s.tick(0.05, f.basis)
		most = maxf(most, maxf(absf(s.offset.x), absf(s.offset.y)))
	check(most + Damage.MAX_JOLT < Controls.EDGE, "it never leaves the edge bare (%.1f)" % most)
	s.clear()
	s.tick(1.0 / 60.0, Basis.IDENTITY)
	s.tick(1.0 / 60.0, Basis(Vector3.UP, 2.0))
	check(s.offset == Vector2.ZERO, "a jump elsewhere is not a turn")
	main.dock()
	c.sway.offset = Vector2(5, 0)
	main._physics_process(1.0 / 60.0)
	check(c.sway.offset == Vector2.ZERO, "parked, it sits square")


func _test_debug(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var atlas: Atlas = main.atlas
	await _war_fleets(main)
	await _war_work(main)
	await _test_march(main)
	# That played its own game: start another for what follows.
	await main.restart()
	await process_frame
	e = main.economy
	atlas = main.atlas
	var menu: DebugMenu = main.debug
	var home: int = e.system
	menu.press(menu.button_rect().get_center())
	check(menu.shown and c.map_open and main.hangar.map_open, "DEBUG opens over the station and takes the taps")
	var had := e.credits
	menu.press(DebugMenu.money_rect(1).get_center())
	check(e.credits == had + 10000, "money is added")
	e.fuel = 3.0
	main.combat.hull = 20.0
	menu.press(DebugMenu.fill_rect().get_center())
	check(e.fuel == Economy.TANK and main.combat.hull == 100.0 and e.hull == 100.0, "fill up repairs and refuels")
	menu.press(DebugMenu.armour_rect().get_center())
	main.combat.hurt_player(500.0)
	check(main.combat.invulnerable and main.combat.hull == 100.0 and main.combat.lost <= 0.0, "no damage means none")
	menu.press(DebugMenu.armour_rect().get_center())
	menu.press(DebugMenu.upgrades_rect().get_center())
	check(e.levels["HOLD"] == 2 and e.hold() == 30 and main.combat.gun_power == Economy.GUN_POWER[2], "all upgrades are fitted")
	e.law.fine = 400
	menu.press(DebugMenu.bounty_rect().get_center())
	check(not e.law.wanted(), "bounties are cleared")
	menu.press(DebugMenu.frames_rect().get_center())
	check(menu.frames, "the frame counter can be switched on")
	menu.press(DebugMenu.close_rect().get_center())
	await process_frame
	check(menu.frames and not menu.shown, "and stays on with the menu shut")
	menu.press(menu.button_rect().get_center())
	menu.press(DebugMenu.frames_rect().get_center())
	check(not menu.frames, "and off again")

	# The sky runs fast, a day can be skipped, and today comes back.
	var system: StarSystem = main.docking.system
	menu.press(DebugMenu.sky_rect(3).get_center())
	var was: float = main.sky_time
	var moon := system.offset_between("moon", "giant")
	for i in 60:
		main._physics_process(1.0 / 60.0)
	check(main.sky_time - was > 9000.0 and system.offset_between("moon", "giant").distance_to(moon) > 1.0e6, "the sky speeds up and moons move")
	menu.press(DebugMenu.day_rect().get_center())
	check(menu.ahead().begins_with("THE SKY IS AHEAD BY 1D"), "a day is skipped (%s)" % menu.ahead())
	menu.press(DebugMenu.today_rect().get_center())
	check(main.sky_rate == 1.0 and main.sky_time == main.today.call(), "back to today")
	menu.press(DebugMenu.game_rect(1).get_center())
	check(Engine.time_scale == 2.0, "the whole game can run faster")
	menu.press(DebugMenu.game_rect(0).get_center())

	# To a place here: from the pad, out into space.
	menu.press(DebugMenu.place_rect().get_center())
	var list: PlaceList = main.place_list
	check(not menu.shown and list.shown and list.teleporting, "TO A PLACE HERE lists the system")
	for place: String in system.calls() + system.bodies():
		main.debug.teleport_to(place)
		main._physics_process(1.0 / 60.0)
		var off: Vector3 = main.cruise.centre(place) - main.flight.position
		var good: bool = main.flight.forward().angle_to(off) < 0.05 and off.length() >= main.cruise.lock_of(place) * 0.99 \
			and off.length() < main.cruise.lock_of(place) * 4.0 and main.docking.phase == Docking.Phase.FREE and not main.docked
		# A city or camp is not drifted past from afar: you are put a short flight out from it.
		if system.on_ground(place):
			off = system.local(place) - main.flight.position
			good = main.flight.forward().angle_to(off) < 0.05 and off.length() < Docking.PAD_HAIL \
				and main.docking.phase == Docking.Phase.FREE and not main.docked
		check(good, "teleport to %s, facing it (%s)" % [place, Controls.far(off.length())])
	list.press(list.row_rect(list._rows.find("giant")).get_center())
	check(not list.shown and not c.map_open and main.flight.position.distance_to(system.local("giant")) < system.radius("giant") * 3.1, "a tap in the list goes there")

	# To another system, settled and not.
	var next: int = atlas.gates(home)[0]
	menu.open()
	menu.press(DebugMenu.system_rect().get_center())
	var map: StarMap = main.star_map
	check(map.shown and map.teleporting, "TO A SYSTEM opens the star map")
	map.selected = next
	map.touch(0, map.course_rect().get_center())
	main._physics_process(1.0 / 60.0)
	check(e.system == next and not map.shown and not c.map_open and main.flight.position.distance_to(main.docking.mouth()) < 3000.0, "TELEPORT HERE arrives at its station")
	var wild := -1
	for a in atlas.stars:
		if not atlas.settled(a.id):
			wild = a.id
			break
	main.debug.teleport(wild)
	main._physics_process(1.0 / 60.0)
	check(e.system == wild and e.wild and main.flight.position.distance_to(system.local("sun")) < system.radius("sun") * 4.0, "an unsettled star is reached beside its sun")
	main.debug.teleport(home)
	main._physics_process(1.0 / 60.0)
	check(e.system == home and not e.wild, "and home again")
	map.touch(0, map.button_rect().get_center())
	check(map.shown and not map.teleporting, "the ordinary star map is as before")
	map.close()
	# The whole galaxy can be put back to day one, after asking.
	e = main.economy
	e.credits = 99999
	main.save()
	main.history.skip(12, e.clock)
	main._galaxy_step()
	main.save()
	main.debug.teleport(wild)
	menu.open()
	menu.press(DebugMenu.reset_rect().get_center())
	check(menu.confirming and main.economy.credits == 99999, "RESET GALAXY asks first")
	menu.press(DebugMenu.reset_rect().get_center())
	check(menu.shown and main.economy.credits == 99999, "a second tap in the same spot does nothing")
	menu.press(DebugMenu.cancel_rect().get_center())
	check(menu.shown and not menu.confirming and main.economy.credits == 99999 and main.atlas.sim.month > 0, "NO keeps the game")
	var seed_was: int = main.economy.galaxy_seed
	menu.press(DebugMenu.sky_rect(3).get_center())
	menu.press(DebugMenu.game_rect(1).get_center())
	menu.press(DebugMenu.armour_rect().get_center())
	menu.press(DebugMenu.reset_rect().get_center())
	menu.press(DebugMenu.confirm_rect().get_center())
	main._physics_process(1.0 / 60.0)
	check(not menu.shown and not c.map_open and main.docked and main.economy.system == main.atlas.home(), "YES starts again, parked at home")
	check(main.economy.credits == Economy.START_CREDITS and main.economy.jobs.is_empty() and main.economy.levels["HOLD"] == 0, "with a new pilot's ship and money")
	check(main.atlas.sim.month == 1 and main.economy.galaxy_seed != seed_was and main.economy.star_seed == Atlas.STARS and main.atlas.star_seed == Atlas.STARS,
		"the same stars, with a new history just begun")
	check(main.sky_rate == 1.0 and Engine.time_scale == 1.0 and not main.combat.invulnerable, "and every test switch off")
	var saved := Economy.new(5)
	saved.load_save(main.save_path)
	check(saved.credits == Economy.START_CREDITS, "the fresh game is what is saved")
	await main.restart()


## Borders move, wars are fought, and the news of it has to travel to you.
func _test_fixed_stars() -> void:
	var a := Atlas.new(5, Atlas.STARS)
	var b := Atlas.new(6, Atlas.STARS)
	var same := true
	for i in a.stars.size():
		same = same and a.stars[i].name == b.stars[i].name and a.stars[i].pos == b.stars[i].pos \
				and a.gates(i) == b.gates(i) if a.settled(i) else same
	check(same and a.stars.size() == b.stars.size(), "every game has the same stars")
	check(str(a.look(0)) == str(b.look(0)), "and the same worlds round them")
	var homes := func(x: Atlas) -> Array: return x.sim.factions.map(func(f: Faction) -> int: return f.capital)
	check(a.home() == b.home(), "a new pilot starts at the same home")
	var moved := false
	for seed in range(7, 12):
		moved = moved or homes.call(Atlas.new(seed, Atlas.STARS)) != homes.call(a)
	check(moved, "but the other powers change places")
	var lone := Atlas.new(11)
	check(lone.star_seed == 11 and lone.stars[100].pos == a.stars[100].pos, "the stars are the real ones, whatever the seed")
	var sirius: Array = a.stars.filter(func(s: GalaxyMap.Star) -> bool: return s.name == "Sirius")
	check(sirius.size() == 1 and absf(a.at(sirius[0].id).length() - 8.6) < 0.2, "Sirius is 8.6 light years from Sol")


func _test_milky_way(main: Node, c: Controls) -> void:
	var galaxy := MilkyWay.new()
	var here := MilkyWay.density(Vector3.ZERO)
	check(here > 0.0035 and here < 0.0047, "stars round Sol are as thick as they really are")
	# Count the whole disc, bulge and bar, in rings.
	var total := 0.0
	for i in 100:
		var r := 250.0 + i * 500.0
		for j in 32:
			var a := TAU * j / 32.0
			var at := MilkyWay.CENTRE + Vector3(cos(a) * r, 0, sin(a) * r)
			var up := 0.0
			for k in 40:
				up += MilkyWay.density(at + Vector3(0, 100.0 + k * 200.0, 0)) * 200.0 * 2.0
			total += up * TAU / 32.0 * r * 500.0
	check(total > 5.0e10 and total < 4.0e11, "the galaxy holds %d thousand million stars" % roundi(total / 1.0e9))
	check(MilkyWay.density(MilkyWay.CENTRE) > 20.0 * here, "they crowd into the middle")
	check(MilkyWay.density(Vector3(-30000, 0, 0)) < 1.0e-12, "and end at the rim")
	var key := Vector3i(500, 0, -200)
	var ids := galaxy.cube(key)
	var other := MilkyWay.new()
	check(not ids.is_empty() and other.cube(key) == ids and other.star(ids[0]).name == galaxy.star(ids[0]).name
		and MilkyWay.new().star(ids[-1]).pos == galaxy.star(ids[-1]).pos, "a star is the same whenever it is made")
	var names := {}
	var placed := true
	for id: int in ids:
		var s := galaxy.star(id)
		names[s.name] = true
		placed = placed and MilkyWay.cube_of(Vector3(s.pos.x, s.height, s.pos.y)) == key
	check(placed and names.size() == ids.size(), "each in its own place with its own number")

	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var e: Economy = main.economy
	var home: int = e.system
	var betelgeuse := -1
	for id: int in atlas.near(Vector3(-463, -78, -167), 3.0):
		if atlas.star(id).name == "Betelgeuse":
			betelgeuse = id
	check(betelgeuse >= 0 and absf(atlas.at(betelgeuse).length() - 498.0) < 40.0 and atlas.look(betelgeuse)["class"] == "RED DWARF",
		"Betelgeuse is where it really is")
	# Three jumps and more out from the settled systems, one after another.
	var far: int = main.debug.far_star(Vector3(230, 0, 40))
	var path := atlas.plot(home, far)
	check(not path.is_empty() and path[-1] == far, "a course out into the Milky Way (%d legs)" % path.size())
	var from := home
	var fair := true
	for to: int in path:
		fair = fair and (atlas.gates(from).has(to) or atlas.distance(from, to) <= Atlas.JUMP_MAX)
		from = to
	check(fair, "by gates and jumps a ship can make")
	main.set_course(far)
	var legs := 0
	while e.system != far and legs < 60:
		e.fuel = Economy.TANK
		_jump(main, e.by_gate)
		main.combat.leave()
		legs += 1
	check(e.system == far and e.wild, "and flying it gets there")
	var system: StarSystem = main.docking.system
	check(system.places.has("sun") and system.places.has("planet") and system.gates().is_empty(), "with worlds round its sun and no gates")
	check(e.market.systems.keys().filter(func(id: int) -> bool: return id >= atlas.stars.size()) == [far] and e.elsewhere.keys().filter(func(id: int) -> bool: return id >= atlas.stars.size()).is_empty(),
		"nothing is kept about the stars passed through")
	main.star_map.open(e.system, e.course)
	await process_frame
	check(main.star_map.wild().size() > 20 and main.star_map.pick(main.star_map.project(atlas.at(far))) == far, "the star map shows the stars round you")
	main.star_map.close()
	main.save()
	var again := Economy.new(2)
	again.load_save(main.save_path)
	check(again.system == far, "where you are is saved")
	await main._begin(Economy.new())
	check(main.economy.system == far and main.atlas.star(far).name == atlas.star(far).name, "and it is the same star when you come back")
	var centre: int = main.debug.far_star(Vector3(26590, 0, 0))
	main.debug.teleport(centre)
	check(main.economy.system == centre and main.economy.wild, "all the way to the centre")
	var next: Array = main.atlas.near(main.atlas.at(centre), 8.0)
	main.set_course(next[0] if next[0] != centre else next[1])
	check(not main.atlas.plot(centre, main.economy.course).is_empty(), "and a course from there")
	main.debug.teleport(main.atlas.home())
	await main.restart()


func _test_nebulae() -> void:
	var listed := Landmarks.ROWS.filter(func(r: Array) -> bool: return r[1] == "NEBULA")
	check(listed.size() == Nebulae.LOOKS.size() and listed.all(func(r: Array) -> bool: return Nebulae.LOOKS.has(r[0])), "every nebula on the map has a look")
	var orion := Landmarks.at("ORION NEBULA")
	var found := func(from: float) -> Dictionary:
		for n: Dictionary in Nebulae.seen(orion * (1.0 - from / orion.length())):
			if n.name == "ORION NEBULA":
				return n
		return {}
	var far: Dictionary = found.call(1000.0)
	var near: Dictionary = found.call(60.0)
	var inside: Dictionary = found.call(5.0)
	check(not far.is_empty() and far.wide < 0.03 and far.strength < 0.3, "from far off a nebula is small and faint")
	check(near.wide > far.wide * 10.0 and near.strength > far.strength, "it grows and brightens as you close in")
	check(inside.wide > PI / 2.0, "and inside it is all round you")
	check(far.way.dot(orion.normalized()) > 0.999, "it lies where it really is")
	check(Nebulae.seen(Vector3.ZERO).size() <= Nebulae.MOST, "only so many are painted at once")


func _test_black_holes(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var e: Economy = main.economy
	var listed := Landmarks.ROWS.filter(func(r: Array) -> bool: return r[1] == "BLACK HOLE")
	check(listed.size() == BlackHoles.ROWS.size(), "every black hole is on the map")
	var id := BlackHoles.id_of("CYGNUS X-1")
	var mapped := Landmarks.at("CYGNUS X-1")
	check(atlas.at(id).distance_to(mapped) < 1.0 and atlas.nearest(mapped) == id, "and is a place where the map says")
	check(atlas.nearest(MilkyWay.CENTRE) == BlackHoles.id_of("SAGITTARIUS A*"), "the big one sits at the centre")
	check(not atlas.fuel_star(id), "a black hole gives no fuel")
	main.debug.teleport(id)
	var system: StarSystem = main.docking.system
	check(e.system == id and system.hole and e.wild, "you can get there")
	var sun: Vector3 = system.local("sun")
	check(is_equal_approx(main.cruise.lock_of("sun"), system.radius("sun") * BlackHoles.LOCK), "cruise stops well short of it")
	var wrecks := system.sites.keys().filter(func(n: String) -> bool: return n.begins_with("wreck"))
	check(wrecks.size() == BlackHoles.WRECKS.size() and wrecks.all(func(n: String) -> bool:
		return system.local(n).distance_to(system.local("sun")) > system.radius("sun") * BlackHoles.LOCK),
		"wrecks hang where cruise can reach them")
	var at := func(radii: float) -> void:
		var hole: Vector3 = main.docking.system.local("sun")
		var out := Vector3(0.4, 0.2, 0.9).normalized()
		_free_at(main, hole + out * main.docking.system.radius("sun") * radii, hole)
		main.flight.throttle = 0.0
	at.call(40.0)
	var before: float = main.hole_distance()
	main._black_hole(1.0)
	check(is_equal_approx(main.hole_distance(), before), "far out there is no pull")
	at.call(20.0)
	main._black_hole(1.0)
	check(main.hole_distance() < 19.99 and main.combat.hull == 100.0, "closer in it drags you")
	at.call(5.0)
	main._black_hole(1.0)
	check(main.combat.hull == 100.0 and main.combat.shield == 100.0, "even very close it does no harm")
	check(main.space.rocks.all(func(r: Node3D) -> bool: return not r.visible) if not main.space.rocks.is_empty() else true,
		"and no loose rocks fly about a hole")
	e.loot.clear()
	at.call(14.0)
	for i in int(BlackHoles.SCAN_TIME) + 1:
		at.call(14.0)
		main._black_hole(1.0)
	check(e.scanned.has(id) and e.loot == ["CYGNUS X-1 DATA"], "holding your nose on it reads it, once")
	check(Economy.loot_price("CYGNUS X-1 DATA") > Economy.loot_price("GAIA BH1 DATA"), "data from further out is worth more")
	var wreck: Vector3 = system.local("wreck0")
	_free_at(main, wreck + Vector3(0, 0, 420), wreck)
	main._black_hole(1.0 / 60.0)
	check(e.loot.size() == 2 and not system.sites.has("wreck0"), "a wreck gives up a rare find")
	main.debug.teleport(atlas.home())
	main.debug.teleport(id)
	check(not main.docking.system.sites.has("wreck0") and main.docking.system.sites.has("wreck1"), "and stays stripped")
	main.set_course(atlas.home())
	at.call(14.0)
	main.controls.hole_at = main.hole_distance()
	check(c.slinging() and c.sling_ly > 200.0, "deep in its pull the drive offers a slingshot")
	var left: float = atlas.at(id).length()
	var fuel := e.fuel
	main._jump(false, main.sling_to(), true)
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(left - atlas.at(e.system).length() > 250.0 and is_equal_approx(e.fuel, fuel - Atlas.JUMP_MAX),
		"which throws you much further than a jump")

	# Swallowed: out somewhere else, with nothing lost.
	main.debug.teleport(id)
	fuel = e.fuel
	var money := e.credits
	var held := e.loot.duplicate()
	at.call(1.9)
	main._black_hole(1.0 / 60.0)
	var to: int = main.jump_to
	check(main.jumping > 0.0 and to != id and atlas.distance(id, to) <= BlackHoles.SPAT_LY and not BlackHoles.is_hole(to),
		"swallowed, you come out at another system within 300 light years")
	for i in int(Main.JUMP_TIME * 60) + 2:
		main._physics_process(1.0 / 60.0)
	check(e.system == to and main.combat.hull == 100.0 and main.combat.lost <= 0.0, "unharmed")
	check(is_equal_approx(e.fuel, fuel) and e.credits == money and e.loot == held, "and it costs nothing")
	for name: String in ["GAIA BH1", "XTE J1118+480", "SAGITTARIUS A*", "GRS 1915+105"]:
		main.debug.teleport(BlackHoles.id_of(name))
		var out: int = main.spat_to()
		check(out != e.system and atlas.distance(e.system, out) <= BlackHoles.SPAT_LY, "%s spits you out nearby" % name)
	main.debug.teleport(atlas.home())


func _test_star_map(main: Node) -> void:
	await main.restart()
	await process_frame
	var map: StarMap = main.star_map
	var atlas: Atlas = main.atlas
	var e: Economy = main.economy
	map.open(e.system, -1)
	var press := func(r: Rect2) -> void:
		map.touch(5, r.get_center())
		map.lift(5)
	for i in StarMap.LEVELS.size():
		press.call(map.level_rect(i))
		check(map.level() == i, "the ladder goes to %s" % StarMap.LEVELS[i][0])
		for n in 90:
			map._process(1.0 / 30.0)
		map.queue_redraw()
		await process_frame
	# The whole galaxy: a tap anywhere on it picks a star there.
	press.call(map.level_rect(0))
	for n in 90:
		map._process(1.0 / 30.0)
	var out := Vector3(30000, 0, 8000)
	check(map.unproject(map.project(out)).distance_to(out) < 100.0, "a point of the glass is a place in the galaxy")
	map.touch(5, map.project(out))
	map.lift(5)
	check(atlas.at(map.selected).distance_to(out) < 1500.0 and map.selected >= atlas.stars.size(), "a tap far out picks a star there")
	check(map.can_set() and map._way().contains("REFUELS"), "and a long course can be set to it: %s" % map._way())
	press.call(map.course_rect())
	var goal: int = map.selected
	check(e.course == goal, "SET COURSE")
	var path := atlas.plot(e.system, goal)
	check(not path.is_empty() and atlas.distance(path[-1], goal) < atlas.distance(e.system, goal) - 60.0, "the first stretch of it leads that way (%d legs)" % path.size())
	var before := atlas.distance(e.system, goal)
	map.close()
	var hops := 0
	while hops < 40 and atlas.distance(e.system, goal) > before - 200.0:
		e.fuel = Economy.TANK
		_jump(main, e.by_gate)
		main.combat.leave()
		hops += 1
	check(atlas.distance(e.system, goal) <= before - 200.0 and e.course == goal, "jumping on carries it further (%d jumps)" % hops)
	main.debug.teleport(atlas.home())
	main.set_course(-1)
	# Search.
	map.open(e.system, -1)
	press.call(map.search_rect())
	for key: String in ["O", "R", "I"]:
		for row in StarMap.KEYS.size():
			var at: int = (StarMap.KEYS[row] as String).find(key)
			if at >= 0:
				press.call(map.key_rect(row, at))
	var names: Array = map.found.map(func(f: Array) -> String: return f[2])
	check(map.query == "ORI" and names.has("ORION NEBULA") and names.has("ORION ARM"), "typing finds places: %s" % str(names))
	map.queue_redraw()
	await process_frame
	press.call(map.row_rect(names.find("ORION NEBULA")))
	check(map.page == "" and map.mark == "ORION NEBULA" and atlas.at(map.selected).distance_to(Landmarks.at("ORION NEBULA")) < 60.0, "a result takes you there")
	var far: int = map.selected
	press.call(map.keep_rect())
	check(e.bookmarks.size() == 1 and map.kept() == 0, "and can be kept")
	map.search("RIGEL")
	check(not map.found.is_empty() and atlas.star(map.found[0][0]).name == "Rigel", "real stars are found by name")
	map.search(atlas.star(far).name.to_upper())
	check(atlas.star(far).name.begins_with("NG ") == false or (not map.found.is_empty() and map.found[0][0] == far), "a catalogue number finds its star")
	main.save()
	var again := Economy.new(2)
	again.load_save(main.save_path)
	check(again.bookmarks == e.bookmarks, "bookmarks are saved")
	map.close()
	map.open(e.system, -1)
	press.call(map.marks_rect())
	check(map.page == "MARKS" and map.bookmarks().size() == 4, "HOME, SOL, the centre and yours")
	map.queue_redraw()
	await process_frame
	press.call(map.mark_rect(3))
	check(map.selected == far and map.mark == "ORION NEBULA", "a bookmark takes you back")
	press.call(map.marks_rect())
	press.call(map.drop_rect(3))
	check(e.bookmarks.is_empty(), "and can be dropped")
	map.close()
	await main.restart()


func _test_history(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var atlas: Atlas = main.atlas
	var h: History = main.history
	var e: Economy = main.economy
	var sim := atlas.sim
	var home: int = atlas.home()
	check(sim.month == 1 and not sim.expands, "a new game starts at the first turn")
	h.hear(home, e.clock)
	check(h.news.is_empty() and h.war_pairs().is_empty() and h.taken.is_empty() and h.known == h.held
		and sim.factions.all(func(f: Faction) -> bool: return f.wars.is_empty() and f.truce.is_empty()),
		"with no wars, no news and no system taken")
	var settled := sim.map.stars.filter(func(s: GalaxyMap.Star) -> bool: return s.owner >= 0).map(
		func(s: GalaxyMap.Star) -> int: return s.id)
	var stations := str(atlas.ports(home))

	# A change far off is true at once, but known only when the news gets here.
	var far := home
	for id: int in settled:
		if h.hops(home, id) > h.hops(home, far):
			far = id
	var was: int = h.known[far]
	var now := (was + 1) % 5
	h.pending = h.pending.filter(func(p: Dictionary) -> bool: return not p.has("text"))
	h.pending.append({"t": e.clock, "at": far, "date": h.now(e.clock), "star": far, "owner": now, "done": true})
	h.pending.append({"t": e.clock, "at": far, "date": h.now(e.clock), "text": "A TEST OF THE NEWS.", "weight": 2, "done": true})
	var wait := h.hops(home, far) * History.HOP
	check(h.hear(home, e.clock + wait - 1.0) == 0 and h.known[far] != now, "far news is not here yet")
	check(h.hear(home, e.clock + wait + 1.0) == 1 and h.known[far] == now and h.unread() >= 1,
		"and then it is (%d gates)" % h.hops(home, far))
	check(h.lately(far).from == was, "the map remembers who held it before")

	# The months go by while you play, and the stations stay where they are.
	var month := sim.month
	e.clock = h.next + 1.0
	main._galaxy_step()
	check(sim.month == month + 1 and History.MONTH == 36000.0 and h.turn_length() == 1800.0,
		"a galaxy month takes ten hours of play, and the factions move every half hour")

	# The month's news does not all come at once: it happens as the hours go by.
	var start := h.next - h.turn_length()
	h.pending = h.pending.filter(func(p: Dictionary) -> bool: return not p.has("text"))
	h.news.clear()
	h.next_small = start - 6.0 * 3600.0
	for i in 6 * 20:
		e.clock = start + (i + 1) * 14.9
		h.advance(e.clock)
	var small := h.pending.filter(func(p: Dictionary) -> bool: return p.get("weight", -1) == 0)
	check(small.size() >= 20 and small.all(func(p: Dictionary) -> bool: return p.done and p.t <= e.clock),
		"small news keeps coming in between (%d)" % small.size())
	h.hear(home, e.clock + 1.0e4)
	check(h.unread() >= 20 and sim.month == month + 1, "and is read at stations, with no turn gone by")
	h.skip(12, e.clock)
	var after := sim.map.stars.filter(func(s: GalaxyMap.Star) -> bool: return s.owner >= 0).map(
		func(s: GalaxyMap.Star) -> int: return s.id)
	check(settled.all(func(id: int) -> bool: return after.has(id)) and not sim.tharn_awake, "twenty years on nobody has moved out")
	check(after.size() > settled.size() and atlas.colonies.size() > 0,
		"and settlers have pushed the border out (%d new systems)" % atlas.colonies.size())
	check(atlas.colonies.keys().all(func(id: int) -> bool: return atlas.settled(id) and not atlas.route(home, id).is_empty()),
		"with a way there by the gates")
	check(str(atlas.ports(home)) == stations and atlas.home() == home, "and every station is where it was")
	var stale := 0
	for id: int in settled:
		stale += int(h.held[id] != h.known[id])
	h.hear(home, e.clock)
	var wrong := 0
	for id: int in settled:
		if id != far:
			wrong += int(h.held[id] != h.known[id] or h.held[id] != sim.map.stars[id].owner)
	check(wrong == 0 and stale > 0 and not h.news.is_empty(), "heard in the end, the map is right (%d were out of date)" % stale)
	check(h.news.size() <= History.KEPT and h.news[0].date >= h.news[-1].date, "the newest headline comes first")

	# Saved and loaded, the galaxy carries on exactly as it would have.
	main.save()
	var again := Atlas.new(e.galaxy_seed, e.star_seed)
	var copy := History.new(again)
	var loaded := Economy.new(3)
	loaded.load_save(main.save_path)
	copy.unpack(loaded.history, e.clock, float(loaded.history.at))
	check(again.sim.month == sim.month and copy.known == h.known and copy.news.size() == h.news.size()
		and copy.war_pairs().size() == h.war_pairs().size(), "what you know is saved")
	sim.events.clear()
	# Neither has a market here, and both know what stands where.
	sim.yards_outside = false
	again.sim.value = sim.value.duplicate()
	sim.run(3)
	again.sim.run(3)
	var same := true
	for id: int in settled:
		same = same and again.stars[id].owner == atlas.stars[id].owner
	check(same and str(again.sim.events) == str(sim.events), "and the same things happen after loading")

	# The galaxy goes on with the game closed, for eight hours at the most.
	var before: int = loaded.history.sim.month
	var data: Dictionary = loaded.history.duplicate(true)
	data["next"] = 1000.0
	data["pending"] = []
	copy.unpack(data, e.clock, float(data.at) + 30.0 * 86400.0)
	check(copy.sim.month == before + 16 and is_equal_approx(copy.next - e.clock, 1000.0),
		"a month away counts as eight hours")
	var old: Dictionary = loaded.history.duplicate(true)
	for key: String in ["length", "held", "small"]:
		old.erase(key)
	for item: Dictionary in old.pending + old.news + old.taken.values():
		item["month"] = int(item.date * History.TURNS)
		item.erase("date")
	old["next"] = 60.0
	copy.unpack(old, e.clock, float(old.at))
	check(is_equal_approx(copy.next - e.clock, copy.turn_length() / 2.0) and copy.held[home] >= 0, "a 0.29 save keeps its place in the turn")

	# The debug menu switches the pace, keeping how far the month has got.
	var left := h.next - e.clock
	main.debug.open()
	main.debug.press(DebugMenu.month_rect().get_center())
	check(h.month_length == 600.0 and is_equal_approx(h.next - e.clock, left * 600.0 / History.MONTH), "the debug menu speeds the months up")
	main.debug.press(DebugMenu.month_rect().get_center())
	main.debug.press(DebugMenu.month_rect().get_center())
	check(h.month_length == History.MONTH and is_equal_approx(h.next - e.clock, left), "and back to the release pace")
	main.debug.close()

	# The news page on the station.
	var menu: StationMenu = main.hangar
	main.dock("kestrel")
	var month_now := sim.month
	main.debug.open()
	main.debug.press(DebugMenu.news_rect().get_center())
	check(sim.month == month_now + 12 * History.TURNS, "the debug menu can pass a year of news")
	main.debug.close()
	h.news.push_front({"date": sim.month + 100.0, "at": far, "text": "ANOTHER TEST.", "weight": 2, "new": true})
	menu.press(menu.to_canvas(StationMenu.button_rect(StationMenu.BUTTONS.find("GALAXY NEWS")).get_center()))
	check(menu.page == "GALAXY NEWS" and h.unread() == 0, "GALAXY NEWS opens and is read")
	var rows := menu.news_rows()
	var first := -1
	for i in rows.size():
		if first < 0 and rows[i].has("item"):
			first = i
	var at := Vector2.ZERO
	menu.scroll = 0.0
	menu.scroll = maxf(menu.row_rect(first).end.y - StationMenu.LIST.end.y, 0.0)
	at = menu.to_canvas(menu.row_rect(first).get_center())
	menu.press(at)
	menu.release(at)
	check(main.star_map.shown and main.star_map.selected == far, "tapping a headline shows the place on the map")
	main.star_map.close()
	menu.press(menu.to_canvas(StationMenu.LAUNCH_HIT.get_center()))
	check(menu.page == "", "BACK returns to the menu")

	# The system you are in changes hands under you.
	h.pending.append({"t": e.clock, "at": home, "date": h.now(e.clock), "star": home, "owner": Faction.Culture.MANDATE})
	main._holder = Faction.Culture.COMBINE
	sim.factions[0].capital = home
	main._galaxy_step()
	check(Law.LAWGIVER == atlas.owner(home) and atlas.home() == home, "the law is the new holder's")
	await main.restart()
	check(main.history.sim.month == 1 and main.history.news.is_empty() and main.history.war_pairs().is_empty(), "starting over starts the galaxy over")


## Out flying, to where the main fight is.
func _to_fight(main: Node) -> void:
	_free_at(main, Vector3(0, 0, -30000), main.docking.mouth())
	main._war_grace = 0.0
	main._shift(main.docking.system.reframe("front"))
	main.flight.position = main.docking.system.local("front") + Vector3(0, 0, 500)
	main.flight.basis = Basis.IDENTITY
	main.flight.velocity = Vector3.ZERO
	main.flight.throttle = 0.0
	for i in 30:
		main._physics_process(1.0 / 60.0)


## Every enemy ship in the fight destroyed.
func _sink_all(main: Node) -> void:
	var k: Combat = main.combat
	main._account()
	# Those still waiting to jump in as well.
	if k.battle and k.joined != 0:
		k.fight.queue[2 - k.joined] = [0, 0, 0]
	for p in k.pirates:
		p.parts["HULL"] = 0.0
	k._bury()
	main._feel()
	# And any still in the hangars with them.
	for i in 5:
		main._physics_process(1.0 / 60.0)


func _fly_out(main: Node) -> void:
	main.flight.position += Vector3(0, 0, 9000)
	main._war_grace = 30.0
	for i in 3:
		main._physics_process(1.0 / 60.0)


## War: find the fighting, pick a side, win, get paid.
func _war_fleets(main: Node) -> void:
	# Every ship there from the start, so that a fight can be cleared at once.
	main.combat.grand_entry = false
	main.restart()
	await process_frame
	_home(main)
	main.docking.traffic.ships.clear()
	var e: Economy = main.economy
	var h: History = main.history
	var home: int = e.system
	for p: String in e.boards:
		e.boards[p].fill(e.boards[p][0])
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()
	var calm := e.price("kestrel", 3)
	check(main.front.is_empty() and e.war == 0.0 and not main.docking.system.sites.has("front"), "in peace there are no war fleets")
	check(h.stage_war(home, e.clock), "a war can be staged here")
	main._update_war()
	check(not main.front.is_empty() and main.docking.system.sites.has("front") and main.docking.system.local("front").length() < 1.0e12,
		"war fleets gather in the system, at a place you can fly to")
	check(e.war == 1.0 and e.price("kestrel", 3) > calm * 1.3, "war makes medicine dear")
	check(e.contracts.size() > 0 and e.contracts[0].kind == "WAR", "the station offers a contract")
	var menu: StationMenu = main.hangar
	check(menu.job_rows().any(func(r: Dictionary) -> bool: return r.get("slot", 0) == -2), "and it is on the job board")
	var saved: Dictionary = h.sim.to_state()
	var fleet_count := h.sim.fleets.size()
	h.sim.from_state(saved)
	check(h.sim.fleets.size() == fleet_count and h.sim.fleets[-1].id > 0, "fleets survive being saved")
	var zone: Dictionary = main.war_zone.here()
	var kinds: Array = main.war_zone.actions().map(func(x: Dictionary) -> String: return x.kind)
	check(main.war_zone.besieged() and kinds.has("clash") and kinds.has("raid"), "the system is under siege, fighting already going on")
	check(main.docking.system.sites.keys().filter(WarZone.war_site).size() == main.war_zone.actions().size(), "every fight is a place in the system")
	var job: Economy.Job = e.contracts[0]
	check(e.enlist(job) == "" and e.jobs.has(job), "sign up")

	var k: Combat = main.combat
	main.combat.invulnerable = true
	_to_fight(main)
	check(k.battle and k.joined != 0 and k.pirates.size() >= 1, "flying to a fight finds its ships, and your contract puts you on a side")
	check(zone.side == job.size, "and they remember which")
	var enemy: int = main.fighting_for.def if k.joined == 1 else main.fighting_for.att
	var enemy_had: int = h.navy(enemy)[Warship.Kind.CORVETTE]
	var enemy_flying := 0
	for p in k.pirates:
		enemy_flying += p.aboard + (1 if p.size == 0 else 0)
	var money: int = e.credits
	var first: int = main.fighting_for.action
	_sink_all(main)
	var flown := Economy.BOUNTY[0] * enemy_flying
	check(e.credits >= money and e.credits <= money + flown * h.sim.factions[enemy].wars.size() + 2000 and e.jobs.has(job),
		"winning one fight pays bounties, not yet the siege contract")
	check(main.war_zone.action(first).is_empty() and not main.war_zone.here().is_empty(), "and the war goes on")
	check(h.navy(enemy)[Warship.Kind.CORVETTE] == maxi(enemy_had - enemy_flying, 0),
		"the fighters lost are gone from their navy (%d corvettes, %d lost, then %d)" % [enemy_had, enemy_flying, h.navy(enemy)[0]])
	_fly_out(main)

	# Nobody there: fights come and go by the numbers.
	main._shift(main.docking.system.reframe("sun"))
	main.flight.position = Vector3(0, 5.0e6, 0)
	var seen: int = zone.no
	for i in 600:
		main._war_step(1.0)
		if main.war_zone.here().is_empty():
			break
	check(zone.no > seen, "new fights break out without you (%d)" % (zone.no - seen))

	# The siege comes to a head.
	if main.war_zone.here().is_empty():
		h.stage_war(home, e.clock)
		main._update_war()
		main.war_zone.here()["side"] = job.size
		job.serial = main.war_zone.here().fleet
		if not e.jobs.has(job):
			e.jobs.append(job)
	zone = main.war_zone.here()
	if not e.jobs.has(job):
		job.serial = zone.fleet
		e.jobs.append(job)
	zone.balance = 1.0
	main._war_step(0.1)
	var storm: Dictionary = main.war_zone.main_action()
	check(storm.get("kind", "") == "storm" and storm.place == "kestrel", "driven far enough, the fleets storm the station")
	check(main.docking.system.sites.has("front") and main.docking.system.offset_between("front", "kestrel").length() < 3500.0,
		"right outside it")
	var big: int = storm.att[1] + storm.att[2] + storm.def[1] + storm.def[2]
	_to_fight(main)
	var bigs := k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.size > 0)
	var waiting: int = k.fight.queue[0][1] + k.fight.queue[0][2] + k.fight.queue[1][1] + k.fight.queue[1][2]
	check(k.battle and main.fighting_for.kind == "storm" and bigs.size() + waiting == big and big > 0, "with every big ship of both sides, here or waiting (%d)" % big)
	check(k.fight.bombarding, "and the station is under fire")
	for i in 240:
		main._physics_process(1.0 / 60.0)
	check(k.shots.any(func(x: Combat.Shot) -> bool: return x.bombard) or k.fight.decided != 0, "shells fly at it")
	money = e.credits
	var winner_side := k.joined
	var standing: float = e.law.standing[h.sim.factions[job.size].culture]
	var holder: int = main.atlas.holder(home)
	_sink_all(main)
	check(e.credits >= money + job.pay and not e.jobs.has(job), "winning the storm pays the contract")
	var paid: int = e.credits
	for i in 120:
		main._physics_process(1.0 / 60.0)
	check(e.credits == paid, "and pays only once")
	check(e.law.standing[h.sim.factions[job.size].culture] > standing and not e.law.wanted(), "and earns their thanks, not a bounty")
	check(h._fleet(job.serial) == null and main.war_zone.here().is_empty(), "that settles the siege")
	if winner_side == 1:
		check(main.atlas.holder(home) != holder and main.atlas.holder(home) == job.size, "and the system changes hands while you watch")
	else:
		check(main.atlas.holder(home) == holder, "and the station is held")
	check(not k.fighting() and k.countdown < 0.0, "no pirates follow")
	check(not k.wrecks.is_empty(), "the big ships leave wrecks")
	e.cargo.fill(0)
	var wreck: Dictionary = k.wrecks[0]
	var loads: int = wreck.loads
	main.flight.position = wreck.position + Vector3(0, 45, 0)
	main._salvage()
	check(e.used() > 0 and wreck.loads == loads - 1, "which can be stripped")
	e.cargo.fill(0)
	for i in 60 * 30:
		main._physics_process(1.0 / 30.0)
		if not k.battle:
			break
	check(not k.battle and k.war_ships().is_empty(), "the winners jump away too, and nothing is left shooting")
	main.flight.position += Vector3(0, 0, 9000)
	for i in 3:
		main._physics_process(1.0 / 60.0)
	check(k.wrecks.is_empty(), "fly off and the wrecks are left behind")
	k.invulnerable = false

	# A fleet that takes the system, with nobody there to stop it.
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()
	h.stage_war(home, e.clock)
	main._update_war()
	holder = main.atlas.holder(home)
	var attacker: int = main.war_zone.here().att
	main.war_zone.finish(main.war_zone.main_action().id, 1)
	main.war_zone.here().balance = 1.0
	main._war_step(0.1)
	main.war_zone.finish(main.war_zone.main_action().id, 1)
	main._galaxy_step()
	check(main.atlas.holder(home) == attacker and attacker != holder, "a lost storm hands the system to the attackers")

	# The war survives saving.
	h.stage_war(home, e.clock)
	main._update_war()
	var balance: float = main.war_zone.here().get("balance", -1.0)
	var count: int = main.war_zone.actions().size()
	main.save()
	var again := Economy.new()
	check(again.load_save(main.save_path) and again.war_zones.get(home, {}).get("balance", -2.0) == balance
		and again.war_zones[home].actions.size() == count, "and it is all saved")
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()

	# A volunteer chooses on the spot.
	h.sim.fleets.clear()
	e.jobs.clear()
	h.stage_war(home, e.clock)
	main._update_war()
	# Measured from the fleets: out by the far worlds a metre is too fine for the
	# numbers that measure from the sun.
	main._shift(main.docking.system.reframe("front"))
	main.flight.position = main.docking.system.local("front") + Vector3(0, 0, 500)
	main._war_grace = 0.0
	for i in 5:
		main._physics_process(1.0 / 60.0)
	check(k.battle and k.joined == 0 and main.war_sides().size() == 2 and k.pirates.is_empty(), "without one, you are asked")
	k.provoke()
	check(k.countdown < 0.0, "arming among the fleets brings no pirates")
	main.controls.queue_redraw()
	_tap_art(main.controls, main.controls.side_rect(2))
	check(k.joined == 2 and not k.pirates.is_empty(), "tapping a side joins it")
	main.dock("kestrel")
	check(not k.battle and k.pirates.is_empty(), "docking leaves the fight")
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()
	check(e.war == 0.0 and e.contracts.is_empty() and not main.docking.system.sites.has("front"), "peace puts it all away")
	main.debug.open()
	main.debug.press(DebugMenu.war_rect().get_center())
	check(not main.front.is_empty(), "the debug menu can bring a war here")
	main.debug.close()
	main.debug.open()
	main.debug.press(DebugMenu.reset_rect().get_center())
	main.debug.press(DebugMenu.confirm_rect().get_center())
	await process_frame
	check(not main.combat.battle and main.economy.contracts.all(func(j: Economy.Job) -> bool: return main.history.fronts(main.economy.clock).any(
		func(f: Dictionary) -> bool: return f.id == j.serial)) and not main.economy.jobs.any(func(j: Economy.Job) -> bool: return j.kind == "WAR"),
		"resetting the galaxy leaves no old war behind")


## War fleets have to travel: nothing happens until they get there, help comes from
## next door, the beaten fly home, and firing on one brings its ships after you.
func _test_march(main: Node) -> void:
	main.restart()
	await process_frame
	_home(main)
	var e: Economy = main.economy
	var h: History = main.history
	var home: int = e.system
	var holder: int = main.atlas.holder(home)
	h.sim.fleets.clear()
	h.sim.columns.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()
	var def: Faction = h.sim.factions[holder]
	var there := h.sim.posted(def, home).size()
	check(there > 0 and def.navy.all(func(s: Warship) -> bool: return s.post >= 0 and h.sim.map.stars[s.post].owner == holder),
		"every ship at home is posted to a system its power holds (%d here)" % there)

	check(h.stage_war(home, e.clock, 1000.0), "a fleet can be sent on its way")
	var fleet: GalaxySim.Fleet = h.sim.fleets[-1]
	main._galaxy_step()
	check(main.front.is_empty() and main.war_zone.here().is_empty() and not main.docking.system.sites.has("front"),
		"nothing happens here until it arrives")
	check(h.massing(e.clock).any(func(f: Dictionary) -> bool: return f.id == fleet.id and not f.landed), "but it is known to be coming")
	var helping := h.sim.columns.filter(func(c: GalaxySim.Fleet) -> bool: return c.helps == fleet.id)
	var away: int = 0
	for c: GalaxySim.Fleet in helping:
		away += c.hulls.size()
		check(c.from != home and c.land > e.clock, "help sets out from somewhere else and takes time")
	check(away > 0, "help is sent (%d ships)" % away)

	# Half way through its flight it is in one of the systems on its way.
	var seen := {}
	var start := e.clock
	while e.clock < fleet.land - 1.0:
		var at := h.campaign.where(fleet, e.clock)
		seen[at.system] = true
		e.clock += 30.0
	check(seen.has(fleet.from) and seen.has(home), "it flies out of its base and in through this system's gate")
	e.clock = fleet.land - 60.0
	main._galaxy_step()
	main._update_war()
	var name := "fleet:%d" % fleet.id
	check(main.docking.system.sites.has(name), "in this system it is a place you can fly to")
	check(main.combat.guards.any(func(p: Combat.Pirate) -> bool: return p.march == fleet.id), "its ships are real ones")

	# Fire on it: it comes after you, and what you destroy never arrives.
	var count := fleet.hulls.size()
	var victim: Combat.Pirate = main.combat.guards.filter(func(p: Combat.Pirate) -> bool: return p.march == fleet.id)[0]
	victim.hits = Law.WARNING + 1.0
	main._offence(victim)
	var hunters := h.campaign.hunters()
	check(fleet.hunts and hunters != null and hunters.hulls.size() > 0, "fired on, the fleet sends ships after you and remembers")
	check(fleet.hulls.size() + (0 if hunters == null else hunters.hulls.size()) == count, "and they are ships out of the fleet")
	count = fleet.hulls.size()
	victim.parts["HULL"] = 0.0
	victim.by_you = victim.full_hull
	main._shot_down(victim)
	check(fleet.hulls.size() == count - 1, "a ship destroyed on the way is gone from the fleet")
	main.docked = false
	main.combat.pirates.clear()
	main._hunt_wait = 0.0
	main._hunt_step(0.1)
	check(main.combat.pirates.any(func(p: Combat.Pirate) -> bool: return p.march == hunters.id), "the hunters turn up")
	main.combat.pirates.clear()
	main.dock("kestrel")
	check(h.campaign.hunters() == null, "docking shakes them off")

	# It lands: now there is a siege, and help that was sent arrives and is posted.
	e.clock = fleet.land + 1.0
	main._galaxy_step()
	main._update_war()
	check(fleet.landed and not main.front.is_empty() and main.war_zone.besieged(), "when it arrives the system is besieged")
	var due := e.clock
	for c: GalaxySim.Fleet in h.sim.columns:
		due = maxf(due, c.land)
	var posted := h.sim.posted(def, home).size()
	e.clock = due + 1.0
	h.campaign.step(e.clock)
	check(h.sim.posted(def, home).size() > posted, "help that arrives is there to defend (%d, was %d)" % [h.sim.posted(def, home).size(), posted])

	# Saved and picked up again, everything is still on its way.
	var state: Dictionary = h.sim.to_state()
	var posts := def.navy.map(func(s: Warship) -> int: return s.post)
	h.sim.from_state(state)
	check(h.sim.factions[holder].navy.map(func(s: Warship) -> int: return s.post) == posts and h.sim.fleets[-1].land == fleet.land,
		"posts and fleet clocks are saved")

	# Beaten, it has to fly home.
	var attacker: int = fleet.faction
	var left: int = h.sim.fleets[-1].hulls.size()
	h.settle(h.sim.fleets[-1].id, false)
	check(h.sim.fleets.is_empty() and h.sim.columns.any(func(c: GalaxySim.Fleet) -> bool:
		return c.kind == GalaxySim.RETURN and c.faction == attacker and c.hulls.size() == left),
		"the beaten fleet does not vanish: it flies back")
	h.campaign.step(e.clock)
	e.clock += 7200.0
	h.campaign.step(e.clock)
	check(not h.sim.columns.any(func(c: GalaxySim.Fleet) -> bool: return c.faction == attacker), "and gets there")

	# Nobody watching, a landed fleet is fought by the numbers after a while.
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	check(h.stage_war(home, e.clock, 100.0), "another")
	h.player_at = -1
	e.clock += 100.0 + Campaign.SIEGE + 10.0
	h.campaign.step(e.clock)
	h.campaign.step(e.clock)
	check(h.sim.fleets.is_empty(), "settled without you")
	h.sim.fleets.clear()
	h.sim.columns.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()


## War contracts pay for the work asked; bounties are paid to anyone.
func _war_work(main: Node) -> void:
	main.restart()
	await process_frame
	_home(main)
	var e: Economy = main.economy
	var h: History = main.history
	var home: int = e.system
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()
	check(h.stage_war(home, e.clock), "a war to hire for")
	main._update_war()
	var holder: int = main.atlas.holder(home)
	var foe: int = h.sim.factions[holder].wars.keys()[0]
	for kind: String in ["SHIPS", "CONVOY", "STATION"]:
		check(e.contracts.any(func(j: Economy.Job) -> bool: return j.kind == kind and j.good == foe and j.band == holder),
			"the station offers a %s contract" % kind)

	var money: int = e.credits
	var pay: int = Economy.BOUNTY[0] * h.sim.factions[foe].wars.size()
	main._bounty(foe, 0)
	check(e.credits == money + pay, "destroying an enemy ship with no contract pays the bounty only")
	var ships: Economy.Job = e.contracts.filter(func(j: Economy.Job) -> bool: return j.kind == "SHIPS" and j.good == foe)[0]
	check(e.enlist(ships) == "" and ships.size == Economy.SHIPS_WANTED, "take the ship contract")
	money = e.credits
	for i in Economy.SHIPS_WANTED - 1:
		main._bounty(foe, 0)
	check(e.jobs.has(ships) and ships.size == 1, "it counts them")
	main._bounty(foe, 0)
	check(not e.jobs.has(ships) and e.credits == money + pay * Economy.SHIPS_WANTED + ships.pay, "and pays contract and bounties both")

	var convoy: Economy.Job = e.contracts.filter(func(j: Economy.Job) -> bool: return j.kind == "CONVOY" and j.good == foe)[0]
	e.enlist(convoy)
	e.war_progress("CONVOY", foe, foe)
	check(convoy.size == Economy.FIGHTS_WANTED, "a fight won for the other side does not count")
	for i in Economy.FIGHTS_WANTED:
		e.war_progress("CONVOY", foe, holder)
	check(not e.jobs.has(convoy), "two convoy fights won finish the contract")

	var station: Economy.Job = e.contracts.filter(func(j: Economy.Job) -> bool: return j.kind == "STATION" and j.good == foe)[0]
	e.enlist(station)
	var row := Economy._row(station)
	var back := Economy._job(row)
	check(back.kind == "STATION" and back.good == foe and back.band == holder and back.size == station.size, "a war contract survives being saved")
	h.sim.fleets.clear()
	for f in h.sim.factions:
		f.wars.clear()
	main._update_war()
	check(not e.jobs.has(station) and e.contracts.is_empty(), "peace ends the contracts")


## Jobs answer real shortages, and pirates are real ships of real bands.
func _test_real_work(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var market: Market = e.market
	var pirates: Pirates = market.pirates
	var home: int = e.system
	var slot := range(3).filter(func(i: int) -> bool: return e.boards["kestrel"][i].courier())
	check(not slot.is_empty(), "a new universe already has somewhere running short")
	var job: Economy.Job = e.boards["kestrel"][slot[0]]
	var there := market.place(job.system, job.to)
	var here := market.place(home, "kestrel")
	check(there.want[job.good] - there.stock[job.good] >= job.size, "a haul answers a real shortage (%d %s)" % [job.size, Economy.GOODS[job.good][0]])
	var shelf: float = here.stock[job.good]
	check(e.take(slot[0]) == "" and here.stock[job.good] == shelf - job.size, "its crates come off the shelf here")
	var kept := Economy._job(Economy._row(job))
	check(kept.good == job.good and kept.posted == home and kept.system == job.system, "and the job is saved whole")
	var wanted: float = there.stock[job.good]
	var at_home := job.system == home
	if not at_home:
		e.system = job.system
	e.arrive(job.to)
	check(not e.complete(job).is_empty() and there.stock[job.good] == wanted + job.size, "and reach the shelf that was short")
	e.system = home
	e.port = "kestrel"
	for sys: Market.Sys in market.systems.values():
		for p: Market.Place in sys.places:
			for good in Industry.COUNT:
				p.stock[good] = p.want[good]
	e.tick(1.1)
	check(e.boards["kestrel"].all(func(j: Economy.Job) -> bool: return not j.courier() or j.kind == ""), "with nothing short, nobody posts a haul")

	var band := pirates.strongest(home)
	check(band != null and band.ships.size() == 3, "a band of pirates works the home system")
	var hunt: Economy.Job = null
	var at := -1
	for i in e.boards["kestrel"].size():
		var offer: Economy.Job = e.boards["kestrel"][i]
		if offer.kind == "HUNT" and offer.band == band.id:
			hunt = offer
			at = i
	if hunt == null:
		e.post_boards(main._job_targets())
		at = 4
		hunt = e._offer("kestrel", at)
		e.boards["kestrel"][at] = hunt
	check(hunt.band == band.id and hunt.size == 3, "and there is a price on it")
	check(e.take(at) == "", "which can be taken")
	e.killed(band.id + 1000, 1)
	check(hunt.size == 3, "other pirates do not count towards it")
	main.combat.lie_in_wait(2, band)
	main.combat.spawn_wave(main.flight)
	check(main.combat.pirates.size() == 2 and main.combat.pirates[0].name == band.ship(band.ships[0]), "the ambush is flown by its ships")
	var first: int = main.combat.pirates[0].number
	e.killed(band.id, first)
	check(hunt.size == 2 and not band.ships.has(first), "a ship destroyed is gone from the band")
	var saved := pirates.pack(market.clock)
	var again := Pirates.new(market)
	again.unpack(saved, market.clock)
	check(again.bands[band.id].ships == band.ships, "and stays gone after saving")
	for n: int in band.ships.duplicate():
		e.killed(band.id, n)
	check(hunt.done and pirates.strongest(home) == null and e.can_complete(hunt), "destroy the band and the hunt is done")
	main.combat.leave()
	e.jobs.clear()
	market.step(Pirates.REPLACE + 1.0)
	check(band.ships.size() == 3, "the band gets new ships in time")

	# A hunt in another system is paid where it was posted.
	var away := Economy.Job.new()
	away.kind = "HUNT"
	away.posted = home
	away.system = main.atlas.gates(home)[0]
	away.done = true
	check(away.pay_system() == home and away.where() == home, "a far hunt is handed in where it was posted")
	await main.restart()
	await process_frame


## Down to a world and back: the ship goes round with its ground and cannot fly into it.
func _test_landfall(main: Node, c: Controls) -> void:
	check(Surface.solid({"radius": 6.0e6, "kind": "planet", "look": Worlds.EARTHLIKE}), "a rocky world has ground")
	check(not Surface.solid({"radius": 6.0e7, "kind": "giant", "look": Worlds.GAS}), "a gas giant has none")
	_home(main)
	_free_at(main, main.flight.position, main.docking.mouth())
	var system: StarSystem = main.docking.system
	var land: Landfall = main.space.landfall
	var radius := system.radius("planet")
	var out := system.offset_between("sun", "planet").normalized()
	main._shift(system.reframe("planet", out * radius * 1.04))
	main.flight.position = Vector3.ZERO
	var side := out.cross(Vector3.UP).normalized()
	main.flight.basis = Basis.looking_at((side - out * 0.8).normalized(), out)
	main._physics_process(1.0 / 60.0)
	check(land.active() and land.body == "planet", "close to a world you go round with it")
	var began := land.altitude()
	var lowest := INF
	main.flight.throttle = 1.0
	for i in 60 * 90:
		var up := land.up()
		var ahead: Vector3 = main.flight.forward()
		var flat := (ahead - up * ahead.dot(up)).normalized()
		main.flight.basis = Basis.looking_at((flat - up * 0.8).normalized(), up)
		main._physics_process(1.0 / 60.0)
		lowest = minf(lowest, land.above_ground())
	check(began > 200000.0 and land.above_ground() < 100.0, "you can fly down from high above in a minute and a half")
	check(lowest >= Landfall.CLEAR - 1.0, "the ground stops the ship")
	check(main.space.on_ground() and main.space.ground.ready_to_show, "and the ground is there to see")
	check(main.flight.position == Vector3.ZERO and system.anchor == "planet", "positions are measured from the ship")
	check(c.cruise_blocked().ends_with("CLIMB FIRST"), "the drive will not catch down among the hills")
	main.flight.throttle = 0.0
	for i in 120:
		main._physics_process(1.0 / 60.0)
	var held := land.fixed.duplicate()
	var was: float = main.today.call()
	main.today = func() -> float: return was + 3600.0
	main._physics_process(1.0 / 60.0)
	var drifted := Vector3(land.fixed[0] - held[0], land.fixed[1] - held[1], land.fixed[2] - held[2]).length()
	check(drifted < 5.0, "an hour later you are over the same spot of ground")
	main.today = func() -> float: return DAY
	main.flight.throttle = 1.0
	for i in 60 * 90:
		if not land.active():
			break
		main.flight.basis = Basis.looking_at(land.up(), main.flight.basis.y)
		main._physics_process(1.0 / 60.0)
	check(not land.active() and main.flight.reach == 1.0, "and climbing lets go of the world again")
	main._physics_process(1.0 / 60.0)
	check(not main.space.on_ground(), "with the planet back in the sky")
	main._shift(system.reframe("planet", out * radius * 1.01))
	main.flight.position = Vector3.ZERO
	main._physics_process(1.0 / 60.0)
	check(land.active(), "it takes hold again on the way back")
	main._shift(system.reframe("kestrel", Vector3(0, 0, -3000)))
	main.flight.position = Vector3.ZERO
	main._physics_process(1.0 / 60.0)
	check(not land.active(), "being moved somewhere else lets go")
	_home(main)


## Cities and camps: places in the economy that stand on a world, where you set down.
func _test_towns(main: Node, c: Controls) -> void:
	_home(main)
	var system: StarSystem = main.docking.system
	var docking: Docking = main.docking
	var land: Landfall = main.space.landfall
	check(Economy.PORTS.has("picket_city") and Economy.PORTS.has("picket_camp"), "home has a city and a camp")
	check(Economy.PORT_NAMES.picket_city.ends_with(" CITY") and system.on_ground("picket_city") and system.on_ground("picket_camp"),
		"and they stand on the ground")
	check(main.atlas.ports(main.economy.system).filter(func(p: Dictionary) -> bool: return p.has("on")).size() == 2, "the market has them too")
	check(main.economy.stock.has("picket_city") and main.economy.boards.has("picket_camp"), "with shelves and jobs of their own")
	for name: String in ["picket_city", "picket_camp"]:
		_free_at(main, Vector3.ZERO, Vector3.FORWARD)
		main.debug.teleport_to(name)
		main._physics_process(1.0 / 60.0)
		var body: String = system.places[name].parent
		check(land.active() and land.body == body and land.above_ground() > 100.0, "you can be put just outside " + name)
		check(not docking.can_hail(main.flight) or main.flight.position.distance_to(system.local(name)) < Docking.PAD_HAIL,
			"a pad is only offered close by")
		for i in 60 * 60:
			var up := land.up()
			var to: Vector3 = system.local(name) + up * 120.0 - main.flight.position
			main.flight.basis = Basis.looking_at(to.normalized(), up)
			main.flight.throttle = 1.0 if to.length() > 1200.0 else (0.12 if to.length() > 80.0 else 0.0)
			main._physics_process(1.0 / 60.0)
			if not docking.cleared and docking.can_hail(main.flight):
				check(docking.hail(main.flight) and docking.cleared_for == name, "REQUEST DOCK asks for a pad there")
			if docking.phase != Docking.Phase.FREE:
				break
		check(docking.phase == Docking.Phase.INBOUND and docking.port == name, "come close and slow, and it takes the ship")
		for i in 60 * 12:
			main._physics_process(1.0 / 60.0)
		check(docking.phase == Docking.Phase.PARKED and main.docked and main.economy.port == name and main.hangar.visible,
			"sets it down and opens the menu")
		check(absf(land.altitude() - (system.places[name].distance - land.surface.radius) - Docking.PARK_HEIGHT) < 1.0, "on the pad")
		var held := land.fixed.duplicate()
		var was: float = main.today.call()
		main.today = func() -> float: return was + 7200.0
		for i in 3:
			main._physics_process(1.0 / 60.0)
		check(Vector3(land.fixed[0] - held[0], land.fixed[1] - held[1], land.fixed[2] - held[2]).length() < 0.1, "and it stays there as the world turns")
		main.today = func() -> float: return DAY
		main.hangar.close()
		docking.release(main.flight)
		for i in int(Docking.LIFT_TIME * 60) + 5:
			main.docked = false
			main._physics_process(1.0 / 60.0)
		check(docking.phase == Docking.Phase.FREE and land.active() and land.above_ground() > 60.0, "and lifts off again")
	# Loading a game saved on a pad puts you back on it.
	main.dock("picket_city")
	main._physics_process(1.0 / 60.0)
	check(main.docked and land.active() and main.economy.port == "picket_city", "a game saved on a pad starts there")
	var over := land.fixed.duplicate()
	var town: Dictionary = land.surface.towns.filter(func(t: Dictionary) -> bool: return t.name == "picket_city")[0]
	var box: Array = town.boxes[0]
	var spot: Vector3 = (town.frame as Basis) * (box[0] as Vector3) + (town.dir as Vector3) * (land.surface.radius + town.height)
	over = PackedFloat64Array([spot.x, spot.y, spot.z])
	check(land.surface.floor_under(over) > town.height + (box[1] as Vector3).y, "a building holds a ship off its roof")
	_home(main)


## Sites in the wild: read a world to find them, hop to one and search it.
func _test_wild(main: Node, c: Controls) -> void:
	_home(main)
	var system: StarSystem = main.docking.system
	var docking: Docking = main.docking
	var land: Landfall = main.space.landfall
	var economy: Economy = main.economy
	economy.surveyed = {}
	economy.stripped = {}
	economy.jobs.clear()
	economy.picked = ""
	economy.cargo.fill(0)
	economy.loot.clear()
	main._dress_system()
	check(not system.sites.keys().any(func(n: String) -> bool: return n.begins_with("wild:")), "no site is known before a world is read")
	var radius := system.radius("planet")
	_free_at(main, Vector3.ZERO, Vector3.FORWARD)
	var out := system.offset_between("sun", "planet").normalized()
	main._shift(system.reframe("planet", out * radius * 1.2))
	main.flight.position = Vector3.ZERO
	main.flight.basis = Basis.looking_at(-out)
	for i in 60 * 7:
		main._physics_process(1.0 / 60.0)
	var found: Array = system.sites.keys().filter(func(n: String) -> bool: return n.begins_with("wild:planet:"))
	check(economy.surveyed.size() == 1 and found.size() >= 2, "holding the nose on a world finds what is down there (%d)" % found.size())
	check(economy.picked in found and system.on_ground(economy.picked) and system.world_of(economy.picked) == "planet",
		"and the course is set for the nearest")
	var name: String = economy.picked
	var before := system.absolute(name)
	var day: float = main.today.call()
	main.today = func() -> float: return day + 3600.0
	main._physics_process(1.0 / 60.0)
	check(system.absolute(name) != before, "a site goes round with its world")
	main.today = func() -> float: return DAY
	# Down near the ground, far round from it.
	var way := system.turn("planet") * system.ground_way(name)
	var off := way.rotated(way.cross(Vector3.UP).normalized(), 0.6)
	main._shift(system.reframe("planet", off * radius * 1.02))
	main.flight.position = Vector3.ZERO
	for i in 3:
		main._physics_process(1.0 / 60.0)
	check(land.active() and main.hop_target() == name, "far round the world, a hop is offered")
	c._press_cruise()
	check(main.hop.active, "the cruise button starts it")
	var held := true
	var lowest := INF
	var ticks := 0
	while main.hop.active and ticks < 60 * 30:
		main._physics_process(1.0 / 60.0)
		held = held and land.active()
		lowest = minf(lowest, land.above_ground())
		ticks += 1
	var high := system.ground_high(name)
	var apart := land.up_fixed().angle_to(system.ground_way(name)) * land.surface.radius
	check(not main.hop.active and held and lowest > 0.0, "it climbs over and comes down again in %d s" % (ticks / 60))
	check(apart < 2000.0 and absf(land.altitude() - (high - land.surface.radius) - Hop.ABOVE) < 200.0, "just short of the site (%dM)" % roundi(apart))
	check(main.flight.forward().angle_to(system.local(name) - main.flight.position) < 0.2, "facing it")
	# Low and slow over it.
	var spot := system.local(name) + land.up() * 60.0
	main._shift(system.reframe("planet", system.turn("planet") * Vector3(land.fixed[0], land.fixed[1], land.fixed[2]) + spot))
	main.flight.position = Vector3.ZERO
	main.flight.velocity = Vector3.ZERO
	main.flight.throttle = 0.0
	var had := economy.credits + economy.used() + economy.loot.size() * 1000
	for i in 60 * 7:
		main.combat.leave()
		main._physics_process(1.0 / 60.0)
	check(not system.sites.has(name) and economy.stripped.size() == 1, "staying over a site searches it")
	check(economy.credits + economy.used() + economy.loot.size() * 1000 > had, "and brings something aboard")
	main._dress_system()
	check(not system.sites.has(name) and system.sites.keys().any(func(n: String) -> bool: return n.begins_with("wild:planet:")),
		"what is taken stays taken, and the rest stay known")
	economy.cargo.fill(economy.hold())
	check(economy.search("ORE", 1) == "", "with a full hold the ore stays where it is")
	economy.cargo.fill(0)
	economy.surveyed = {}
	economy.stripped = {}
	economy.picked = ""
	_home(main)


## Titles in the four careers, the work they open and the gear they sell.
func _test_ranks(main: Node, c: Controls) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var h: StationMenu = main.hangar
	check(e.rank("MINE") == 0 and Ranks.title("FIGHT", 0) == "RECRUIT" and Ranks.title("FIGHT", 40) == "ACE", "titles come with what you have done")
	var board: Array = e.boards["kestrel"]
	check(board.size() == Economy.BOARD_SIZE, "the board has its lines")
	var ranked: Economy.Job = null
	var at := -1
	var mine: Economy.Job = null
	var chart: Economy.Job = null
	for i in board.size():
		var job: Economy.Job = board[i]
		if job.tier > 0 and ranked == null:
			ranked = job
			at = i
		if job.kind == "MINE" and job.tier == 0:
			mine = job
		if job.kind == "CHART" and job.tier == 0:
			chart = job
	check(ranked != null and e.locked(ranked), "some work asks for a rank you do not have")
	check(e.take(at).begins_with("THEY WANT A"), "and they will not give it to you")
	check(mine != null and chart != null, "there is mining and charting work for anyone %s" % [board.map(func(j: Economy.Job) -> Array: return [j.kind, j.tier])])
	# A miner's order: only your own digging fills it.
	var slot := board.find(mine)
	check(e.take(slot) == "" and e.heading(mine) == mine.target, "a mining order points to rocks (%s)" % mine.target)
	e.cargo[mine.good] = mine.size
	e.check_mined()
	check(not mine.done and not e.can_complete(mine), "bought crates do not fill it")
	e.cargo[mine.good] = 0
	for i in mine.size:
		e.cargo[mine.good] += 1
		e.dug(mine.good)
	check(mine.done and e.can_complete(mine) and e.career["MINE"] == mine.size * int(Economy.GOODS[mine.good][1]), "your own crates do, and count towards your rank")
	var had := e.credits
	e.complete(mine)
	check(e.credits == had + mine.pay and e.cargo[mine.good] == 0 and e.mined[mine.good] == 0, "and are handed over for the pay")
	# A chart job is met by scanning its system.
	check(e.take(board.find(chart)) == "" and not main.atlas.settled(chart.system) and e.heading(chart) == "sun", "a chart job sends you out to the wild")
	e.charts[chart.system] = {"best": [], "done": []}
	e.check_chart(chart.system)
	check(chart.done and chart.pay_system() == e.system, "scanning the system meets it, to be paid back here")
	# Trading counts what you gained, not what you moved.
	e.cargo.fill(0)
	e.bought.fill(0)
	e.credits = 100000
	var food := Economy.good_index("FOOD")
	e.stock["kestrel"][food] = 100.0
	e.buy(food, 4)
	e.sell(food, 4)
	check(e.career["TRADE"] == 0, "selling back what you just bought earns no standing as a trader")
	var paid := e.spent.duplicate()
	e.buy(food, 4)
	e.stock["kestrel"][food] = 5.0
	var before := e.credits
	e.sell(food, 4)
	check(e.career["TRADE"] > 0 and e.career["TRADE"] <= e.credits - before, "selling dearer does (%d)" % e.career["TRADE"])
	# Gear: only for the ranked.
	check(e.buy_gear("MINE").begins_with("ONLY SOLD TO"), "the deep core laser is not sold to a picker")
	e.earn("MINE", 5000)
	check(e.rank("MINE") == 2 and not e.promotions.is_empty(), "a new title is noted")
	main._promote()
	check(h.lines.any(func(l: String) -> bool: return "PROSPECTOR" in l), "and the dock chief says so")
	e.promotions.clear()
	e.port = "kestrel"
	h.page = "YOUR SHIP"
	h.press(h.to_canvas(StationMenu.RANKS_HIT.get_center()))
	check(h.page == "RANKS", "YOUR SHIP leads to the ranks")
	had = e.credits
	h.press(h.to_canvas(StationMenu.gear_rect(Ranks.TRACKS.find("MINE")).get_center()))
	check(e.gear.has("MINE") and e.credits == had - Ranks.GEAR["MINE"].price, "where a prospector buys the laser")
	var hold := e.hold()
	var power: float = e.ship_stats().power
	e.gear["TRADE"] = true
	e.gear["FIGHT"] = true
	check(e.hold() == hold + Ranks.HOLD_EXTRA and e.ship_stats().power > power, "the hidden hold and the cannon go with you")
	h.press(h.to_canvas(StationMenu.LAUNCH_HIT.get_center()))
	check(h.page == "YOUR SHIP", "BACK leaves the ranks")
	var path := "user://test_ranks.cfg"
	e.save(path)
	var again := Economy.new()
	again.load_save(path)
	check(again.career["MINE"] == e.career["MINE"] and again.gear.has("MINE"), "ranks and gear are saved")
	DirAccess.remove_absolute(path)
	# A ranked job opens up.
	for track: String in Ranks.TRACKS:
		e.career[track] = Ranks.NEEDS[track][4]
	check(board.all(func(j: Economy.Job) -> bool: return j.kind == "" or not e.locked(j)), "a legend is turned away from nothing")
	await main.restart()


## Scanning a system nobody has settled, then its best worlds, and selling what you learn.
func _test_exploring(main: Node, c: Controls) -> void:
	_home(main)
	var system: StarSystem = main.docking.system
	var economy: Economy = main.economy
	var atlas: Atlas = main.atlas
	c.release_all()
	c.set_armed(false)
	economy.jobs.clear()
	economy.charts = {}
	economy.data = []
	economy.firsts = {}
	economy.picked = ""
	check(not main.can_scan_system(), "a settled system is charted already")
	var wilds := range(atlas.stars.size()).filter(func(n: int) -> bool:
		return not atlas.settled(n) and not BlackHoles.is_hole(n) and Explore.worlds_of(atlas, n) >= 3)
	var there: int = wilds[0]
	main.debug.teleport(there)
	main.combat.leave()
	main._physics_process(1.0 / 60.0)
	check(main.can_scan_system() and c.system_scan_shown(), "out in the wild there is SCAN SYSTEM")
	_tap_art(c, Cockpit.SYSTEM_SCAN_HIT)
	check(main.scanning > 0.0, "tapping it starts the scan")
	for i in int(Explore.SCAN_TIME * 60) + 3:
		main._physics_process(1.0 / 60.0)
	var best: Array = main.to_study()
	check(economy.data.size() == 1 and economy.data[0].first and economy.data[0].pay > 0, "the scan is data aboard (%d CR)" % economy.data_value())
	check(not best.is_empty() and economy.picked == best[0] and not c.system_scan_shown(), "and points at the best world (%s)" % str(best))
	var name: String = best[0]
	# Up close to it, nose on it.
	main.debug.teleport_to(name)
	var out := system.offset_between("sun", name).normalized()
	main._shift(system.reframe(name, out * main.cruise.lock_of(name)))
	main.flight.position = Vector3.ZERO
	for i in int(Explore.LOOK_TIME * 60) + 10:
		main.combat.leave()
		main.flight.velocity = Vector3.ZERO
		main.flight.basis = Basis.looking_at(main.cruise.centre(name) - main.flight.position)
		main._physics_process(1.0 / 60.0)
	check(economy.data.size() == 2 and not main.to_study().has(name), "holding the nose on it up close adds its data")
	var worth := economy.data_value()
	var path := "user://test_explore.cfg"
	economy.save(path)
	var again := Economy.new()
	again.load_save(path)
	check(again.data.size() == 2 and again.charts.has(there), "and the data and charts are saved")
	DirAccess.remove_absolute(path)
	# Hand it in.
	main.debug.teleport(atlas.home())
	main.dock("kestrel")
	var h: StationMenu = main.hangar
	h.page = "MARKET"
	economy.pilot = ""
	var had := economy.credits
	h.press(h.to_canvas(StationMenu.loot_rect(0).get_center()))
	check(economy.credits == had + worth and economy.data.is_empty() and economy.firsts.has(there), "a station's market buys it (%d CR)" % worth)
	h.set_pilot("star_gazer 7")
	check(economy.pilot == "STARGAZER 7", "your name goes on the charts (%s)" % economy.pilot)
	# Lost with the ship, it can be gathered again.
	economy.charts[wilds[1]] = {"best": [], "done": []}
	economy.data = [{"system": wilds[1], "what": "X", "pay": 10, "first": true}]
	economy.lose_ship()
	check(economy.data.is_empty() and not economy.charts.has(wilds[1]) and economy.charts.has(there), "data lost with the ship can be gathered again")
	economy.charts = {}
	economy.firsts = {}
	economy.picked = ""
	main.docking.leaving = false
	main.docked = false
	main.hangar.close()
	main.docking.phase = Docking.Phase.FREE
	_home(main)


## Scanning a belt, cutting a vein and scooping up what breaks off.
func _test_mining(main: Node, c: Controls) -> void:
	_home(main)
	var system: StarSystem = main.docking.system
	var economy: Economy = main.economy
	var m: Mining = main.space.mining
	c.release_all()
	c.set_armed(false)
	economy.jobs.clear()
	economy.cargo.fill(0)
	economy.picked = ""
	var near: Array = main.atlas.gates(main.atlas.home()).filter(func(n: int) -> bool: return main.atlas.belt(n) > 0.0)
	check(not near.is_empty(), "a gate from home there is a belt to mine")
	main.debug.teleport(near[0])
	check(system.sites.has("belt"), "and it is a place to make for")
	_free_at(main, Vector3.ZERO, Vector3.FORWARD)
	main.debug.teleport_to("belt")
	main.combat.leave()
	main._physics_process(1.0 / 60.0)
	check(m.active and c.mine_shown() and m.can_scan() and not m.can_cut(), "in the belt there is SCAN, and no laser yet")
	_tap_art(c, Cockpit.SCAN_HIT)
	check(m.scanning > 0.0, "SCAN starts a scan")
	for i in int(Mining.SCAN_TIME * 60) + 3:
		main._physics_process(1.0 / 60.0)
	check(m.can_cut() and m.rich().size() == Mining.ROCKS, "and picks out the rich rocks (%d)" % m.rich().size())
	var rock: Mining.Rock = m.rich()[0]
	var held := rock.left
	# In front of its vein, nose on it.
	var park := func() -> void:
		main.flight.position = rock.at + rock.base * (rock.size + 150.0)
		main.flight.velocity = Vector3.ZERO
		main.flight.throttle = 0.0
	var aim := func() -> void:
		var to: Vector3 = m.vein_at(rock) - main.flight.position
		main.flight.basis = Basis.looking_at(to, Vector3.UP if absf(to.normalized().y) < 0.95 else Vector3.RIGHT)
	park.call()
	c.press(6, c.to_canvas(Cockpit.FIRE_AT))
	check(c.lasing, "LASER is where FIRE is")
	var ticks := 0
	while m.pieces.is_empty() and ticks < 60 * 4:
		aim.call()
		main._physics_process(1.0 / 60.0)
		ticks += 1
	check(m.on_vein and not m.pieces.is_empty() and rock.left == held - 1, "holding it on the vein breaks a piece off")
	check(m.heat > 0.1, "and the laser heats up")
	while not m.overheated and ticks < 60 * 12:
		aim.call()
		main._physics_process(1.0 / 60.0)
		ticks += 1
	check(m.overheated and not m.cutting, "held too long it overheats and stops")
	c.release(6)
	for i in 60 * 4:
		main._physics_process(1.0 / 60.0)
	check(not m.overheated and m.heat < 0.01 and not c.lasing, "and cools once let go")
	# Off the vein nothing breaks off.
	var left := rock.left
	c.press(6, c.to_canvas(Cockpit.FIRE_AT))
	main.flight.basis = Basis.looking_at((main.flight.position - rock.at).normalized() + Vector3(0.3, 0.1, 0.0))
	for i in 60 * 3:
		main._physics_process(1.0 / 60.0)
	check(not m.on_vein and rock.left == left, "off the vein it cuts nothing")
	c.release(6)
	check(not m.pieces.is_empty(), "the pieces float where they broke off")
	var loose := m.pieces.size()
	var piece: Mining.Piece = m.pieces[0]
	main.flight.position = piece.at + rock.base * 30.0
	for i in 60 * 3:
		main.flight.velocity = Vector3.ZERO
		main._physics_process(1.0 / 60.0)
	check(m.pieces.size() < loose and economy.cargo[rock.good] >= 1, "flying up to one scoops it aboard")
	economy.cargo.fill(0)
	economy.cargo[Economy.good_index("FOOD")] = economy.hold()
	m._break_off(rock)
	main.flight.position = m.pieces[-1].at
	var had := m.pieces.size()
	main._physics_process(1.0 / 60.0)
	check(m.pieces.size() == had and economy.used() == economy.hold(), "a full hold leaves them floating")
	economy.cargo.fill(0)
	c.set_armed(true)
	check(not c.mine_shown(), "with the guns out there is no laser")
	c.set_armed(false)
	main.debug.teleport_to("kestrel")
	main._physics_process(1.0 / 60.0)
	check(not m.active and m.pieces.is_empty() and not m.can_cut(), "away from the belt it is all left behind")
	# A planet's ring holds rocks worth mining too.
	var ringed := range(main.atlas.stars.size()).filter(func(n: int) -> bool:
		return main.atlas.settled(n) and main.atlas.layout(n).any(func(p: Dictionary) -> bool: return p.has("ring")))
	main.debug.teleport(ringed[0])
	var ring: Array = system.sites.keys().filter(func(n: String) -> bool: return n.begins_with("ring:"))
	main.debug.teleport_to(ring[0])
	main.combat.leave()
	main._physics_process(1.0 / 60.0)
	check(m.active and m.can_scan(), "and so does a planet's ring")
	main.debug.teleport(main.atlas.home())
	main.debug.teleport_to("kestrel")
	_home(main)


## No two worlds alike: their own land, colours, clouds and rare sights.
func _test_variety(main: Node) -> void:
	var home := 0
	var layout: Array = main.atlas.layout(main.atlas.home())
	for p: Dictionary in layout:
		home += 1 if p.has("style") else 0
	check(home == 0, "home looks as it always has")
	var styled: Array = []
	var colours := {}
	var marks := {}
	var soil: Image = main.space.sky.soil()
	var id := 0
	while styled.size() < 60 and id < main.atlas.stars.size():
		for p: Dictionary in main.atlas.layout(id):
			if p.has("style"):
				styled.append(p)
				colours[snappedf(p.style.z, 0.05)] = true
		id += 1
	check(styled.size() >= 60 and colours.size() > 8, "worlds come in many colours (%d)" % colours.size())
	var a: Dictionary = styled[0].duplicate()
	var b: Dictionary = styled[1].duplicate()
	a.look = Worlds.EARTHLIKE
	b.look = Worlds.EARTHLIKE
	var lands: Array = [a, b].map(func(w: Dictionary) -> Surface:
		var land := Surface.new()
		land.setup(w, soil)
		return land)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var apart := 0
	for i in 400:
		var n := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		apart += 1 if (lands[0].shore(n) > 0.0) != (lands[1].shore(n) > 0.0) else 0
		if i < 100:
			for k in 2:
				var world: Dictionary = [a, b][k]
				for site: Dictionary in Wild.on(1, i, world.name, lands[k]):
					if Wild.LANDMARKS.has(site.kind):
						marks[site.kind] = true
	check(apart > 60, "two green worlds have their own seas and land (%d of 400 differ)" % apart)
	check(marks.size() == 3, "and here and there something rare to see")
	var land: Surface = lands[0]
	var dir := Vector3(0.3, 0.2, 0.9).normalized()
	var flat := land.height(dir)
	var rim := (dir + Ground.frame_at(dir).x * 800.0 / land.radius).normalized()
	var was := land.height(rim)
	land.towns.append({"shape": "VOLCANO", "dir": dir, "frame": Ground.frame_at(dir), "radius": 2000.0})
	check(land.height(rim) > was + 500.0, "a volcano stands up out of the land")
	land.towns[0].shape = "CANYON"
	check(land.height(dir) < flat - 300.0, "a canyon is cut into it")
	check(Economy.loot_price("TALLOW ARCH SURVEY") == 900 and Economy.loot_price("WICK VOLCANO SURVEY") == 700, "a survey of a landmark sells")
	var shapes := {}
	for job: int in [Industry.FOOD, Industry.ORE, Industry.GAS, Industry.CRYSTALS, Industry.METAL]:
		var camp := Town.build(false, Faction.Culture.COMBINE, 5, {"works": [job]})
		var size := 0
		for child: Node in camp.node.get_children():
			size += (child as MeshInstance3D).mesh.get_faces().size()
		shapes[size] = true
		camp.node.free()
	check(shapes.size() == 5, "a camp looks like its job")
	var whole := Town.build(true, Faction.Culture.COMBINE, 5, {"works": [1]})
	var hurt := Town.build(true, Faction.Culture.COMBINE, 5, {"works": [1, 2, 3, 4], "damage": 1.0})
	check(hurt.boxes.size() > whole.boxes.size(), "a city that grows reaches further")
	whole.node.free()
	hurt.node.free()


## Every small pyramid in a battle, whatever shape it is part of just now.
func _cells(k: Combat) -> int:
	var n: int = k.fight.queue[0][0]
	for p in k.war_ships():
		if p.side == 1 and p.alive():
			n += p.cells
	return n + k.fight.losses.filter(func(r: Array) -> bool: return r[0] == 1).size()


func _test_tharn(main: Node) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var history: History = main.history
	var atlas: Atlas = main.atlas
	var t: Tharn = history.tharn
	var clock := e.clock
	check(t.state == "asleep" and t.nest_star() >= history.sim.map.stars.size() and not atlas.settled(t.nest_star()),
		"the Tharn sleep at a nest far out (%.0f ly)" % atlas.distance(atlas.home(), t.nest_star()))
	check(t.wake_due - clock >= Tharn.WAKE_AFTER[0] and t.step(clock + 60.0).is_empty(), "and stay asleep for hours")
	t.step(clock + Tharn.HINT_AFTER + 1.0)
	check(history.pending.any(func(n: Dictionary) -> bool: return n.get("text", "").begins_with("OLD CHARTS")), "spacers speak of old warnings")

	t.wake(clock, "SOMETHING IS AWAKE.", atlas.home())
	check(t.state == "dread" and t.rumours.size() >= 3 and atlas.holder(t.target) >= 0,
		"woken, they aim at a held system and %d rumours are coming" % t.rumours.size())
	var events := t.step(clock + Tharn.DREAD * 0.5)
	var seen: Array = events.filter(func(x: Dictionary) -> bool: return x.what == "rumour")
	check(not seen.is_empty() and t.silent_at(seen[0].star), "rumours name places where wreckage can be found")
	var holder := atlas.holder(t.target)
	var f: Faction = history.sim.factions[holder]
	var before: int = history.sim.posted(f, t.target).size()
	t.recording = true
	t.warn(clock)
	var after: int = history.sim.posted(f, t.target).size()
	check(t.warned and after >= before + 25, "a recording gets the target reinforced (%d to %d ships)" % [before, after])

	var saved := history.pack(clock, 0.0)
	var other := History.new(Atlas.new(e.galaxy_seed, e.star_seed))
	other.unpack(saved, clock + 100.0, 0.0)
	check(other.tharn.state == "dread" and other.tharn.target == t.target and absf(other.tharn.strike_at - t.strike_at - 100.0) < 0.01,
		"it is all saved, and waits while the game is closed")

	events = t.step(t.strike_at + 1.0)
	check(t.state == "strike" and t.cells == Tharn.SWARM and events.any(func(x: Dictionary) -> bool: return x.what == "strike"), "then they come")
	var force := t.force()
	check(force[0] + force[1] * Tharn.LOCKED[1] + force[2] * Tharn.LOCKED[2] == t.cells, "the swarm is counted whatever shape it takes")
	t.step(t.strike_at + Tharn.SIEGE + 1.0, true)
	check(t.state == "strike", "the fight waits for a pilot who is in it")
	t.step(t.strike_at + Tharn.SIEGE + 1.0)
	check(t.state == "struck" and t.cells == 0, "and is settled by the numbers without one")

	var k := Combat.new(8)
	k.open_battle(Vector3.ZERO, Vector3.RIGHT, [Tharn.CULTURE, 1], [Tharn.fielded(90), [40, 4, 0]])
	check(_cells(k) == 90 and k.war_ships().any(func(p: Combat.Pirate) -> bool: return p.side == 1 and p.size == 1),
		"locked ships arrive with the swarm")
	var big: Combat.Pirate = k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.side == 1 and p.size == 1)[0]
	var shards := k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.side == 1 and p.size == 0).size()
	big.shield = 0.0
	big.parts["HULL"] = big.full_hull * 0.5
	_watch(k, 0.1)
	var now := k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.side == 1 and p.size == 0).size()
	check(not k.war_ships().has(big) and now >= shards + 6 and _cells(k) == 90, "hit hard, it breaks into the swarm again (%d to %d)" % [shards, now])
	var most := 0
	var right := true
	for i in 30:
		_watch(k, 1.0)
		if not k.battle:
			break
		most = maxi(most, k.war_ships().filter(func(p: Combat.Pirate) -> bool: return p.side == 1 and p.size > 0).size())
		right = right and _cells(k) == 90
	check(most >= 2, "and small ones lock together (%d locked at once)" % most)
	check(right, "without one gained or lost on the way")

	# In the game: the swarm is a place to fly to, and fighting it counts.
	t = history.tharn
	var target := t.frontier()
	main.debug.teleport(target)
	await process_frame
	t.state = "dread"
	main.debug.press(main.debug.button_rect().get_center())
	main.debug.press(DebugMenu.strike_rect().get_center())
	main.debug.press(DebugMenu.close_rect().get_center())
	var system: StarSystem = main.docking.system
	check(t.state == "strike" and system.sites.has("tharn") and t.defenders()[0] + t.defenders()[1] + t.defenders()[2] >= 20,
		"the debug menu brings them here (%s defending)" % str(t.defenders()))
	main.debug.teleport_to("kestrel")
	main._shift(system.reframe("tharn"))
	main.flight.position = system.local("tharn") + Vector3(0, 0, 300)
	main.combat.invulnerable = true
	main._war_grace = 0.0
	var cells := t.cells
	for i in 900:
		main._physics_process(1.0 / 30.0)
		if not main.combat.battle:
			break
	check(main.fighting_for.has("tharn") and main.combat.joined == 2, "flying in, you fight for the station")
	check(t.cells < cells, "every pyramid shot down is gone (%d left of %d)" % [t.cells, cells])
	var credits := e.credits
	if main.combat.battle:
		main.combat.fight.decide(2)
		main._account()
	check(t.state == "struck" and t.held_off and e.credits == credits + Tharn.BOUNTY, "breaking the swarm is paid for")
	main.combat.invulnerable = false

	# The nest, and what is in it.
	await main.restart()
	await process_frame
	e = main.economy
	t = main.history.tharn
	main.debug.teleport(t.nest_star())
	await process_frame
	system = main.docking.system
	check(system.sites.has("nest"), "old beacons hang at the nest")
	main._shift(system.reframe("nest"))
	main.flight.position = system.local("nest") + Vector3(0, 0, 1000)
	main._tharn_near()
	check(main.combat.message.begins_with("BEACONS") and t.state == "asleep", "they warn you off")
	main.flight.position = system.local("nest")
	main._tharn_near()
	check(t.state == "dread" and e.loot.has(Tharn.RELIC) and not main.combat.pirates.is_empty(), "take the relic and they wake")
	var paid := e.sell_loot(e.loot.find(Tharn.RELIC))
	check(paid == Tharn.RELIC_PRICE, "it sells for a fortune")
	main.combat.leave()


func _test_hives(main: Node) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var history: History = main.history
	var atlas: Atlas = main.atlas
	var t: Tharn = history.tharn
	var clock := e.clock
	t.wake(clock, "SOMETHING IS AWAKE.", atlas.home())
	var at := t.target
	var was := atlas.holder(at)
	t.strike(clock)
	t.finish(clock, true)
	check(t.hives.has(at) and atlas.holder(at) == -1 and t.ruined(at), "a system they win gets a hive, and nobody holds it")
	main._tharn_events([{"what": "fell", "star": at, "text": ""}])
	var sys: Market.Sys = e.market.systems.get(at)
	check(sys != null and sys.places.all(func(p: Market.Place) -> bool: return p.damage >= 1.0), "its stations are wrecked")
	e.market.step(3600.0)
	check(sys.places.all(func(p: Market.Place) -> bool: return p.damage >= 1.0), "and nobody mends them")
	var saved := history.pack(clock, 0.0)
	var other := History.new(Atlas.new(e.galaxy_seed, e.star_seed))
	other.unpack(saved, clock + 50.0, 0.0)
	check(other.tharn.hives.has(at) and other.sim.map.stars[at].consumed and absf(other.tharn.hives[at].t - clock - 50.0) < 0.01,
		"the hive is saved")

	var events := t.step(t.next_due + 1.0)
	var massed := t.next_target() >= 0
	check(massed and t.state == "dread" and t.target != at and t.target != atlas.home()
		and events.any(func(x: Dictionary) -> bool: return x.what == "massing"), "later they mass for another system, and it is news")
	check(history.sim.map.stars[at].links.has(t.target), "one gate on from the hive")
	var second := t.target
	t.step(t.strike_at + 1.0)
	check(t.state == "strike" and t.target == second, "and strike it")
	t.finish(t.strike_at + 10.0, true)
	check(t.hives.size() == 2, "so they spread")

	# Relief convoys may have been there already.
	var waiting := int(t.hives[at].saved)
	var taken := 0
	while t.rescue(at):
		taken += 1
	check(waiting > 0 and taken == waiting, "survivors can be taken off, party by party")
	check(Economy.loot_price(Tharn.SURVIVOR) == Tharn.SURVIVOR_PAY, "and are paid for at a station")
	var core: float = t.hives[at].core
	t.grind_due = clock
	t.step(clock + 1.0)
	# A power down to its last few ships keeps them at home.
	var helped := t.helper(at) >= 0 and history.sim.factions[t.helper(at)].navy.size() >= Tharn.GRIND_NAVY
	check(not helped or not t.hives.has(at) or float(t.hives[at].core) < core, "neighbouring fleets wear at a hive")
	events = t.destroy(clock + 2.0, at, true)
	check(not t.hives.has(at) and not t.ruined(at) and atlas.holder(at) >= 0 and not events.is_empty(),
		"burned out in time, the system is held again (it was %d, now %d)" % [was, atlas.holder(at)])
	events = t.step(float(t.hives[second].t) + Tharn.CONSUMES + 1.0, true)
	check(t.hives[second].dead and int(t.hives[second].saved) == 0, "left alone long enough, a hive eats the system")
	t.destroy(float(t.hives[second].t) + Tharn.CONSUMES + 2.0, second, false)
	check(t.dead.has(second) and atlas.holder(second) == -1 and t.ruined(second), "and then it stays dead")

	# The pilot's way in: to the heart, and out again.
	t.state = "struck"
	t.next_due = 0.0
	t.strike(e.clock, t.frontier())
	var third := t.target
	t.finish(e.clock, true)
	main.debug.teleport(third)
	await process_frame
	main._lay_tharn()
	check(main.docking.system.sites.has("hive") and main.docking.dead, "the hive is there to fly to, and no dock answers")
	var heart: Vector3 = main.docking.system.local("hive")
	main.flight.position = heart + Vector3(0, 0, 1500)
	main.combat.invulnerable = true
	main._open_hive(heart)
	check(not main.combat.battle or main.combat.joined == 2, "its guard comes out, with help beside you")
	main.flight.position = heart + Vector3(0, 0, 40)
	main._tharn_near()
	check(main._fuse > 0.0, "at the heart the charge is set")
	var credits := e.credits
	main.flight.position = heart + Vector3(0, 0, 3000)
	main._burn_fuse(100.0)
	check(not t.hives.has(third) and e.credits == credits + Tharn.HIVE_BOUNTY and not main.combat.battle, "and the hive burns")
	main.combat.invulnerable = false


func _test_alliance(main: Node) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var history: History = main.history
	var atlas: Atlas = main.atlas
	var t: Tharn = history.tharn
	var a: Alliance = t.alliance
	var sim: GalaxySim = history.sim
	var clock := e.clock
	check(a.stage == Alliance.NONE and a.members.is_empty() and sim.allied.is_empty(), "nobody is allied before there is a loss")
	# Two old enemies.
	sim._declare(sim.factions[0], sim.factions[1], sim.map.stars[sim.factions[1].capital], "for the test")
	t.wake(clock, "X", atlas.home())
	t.strike(clock)
	var first := atlas.holder(t.target)
	t.finish(clock, true)
	check(a.stage == Alliance.LOOSE and a.members.has(first) and a.lost == 1, "a lost system brings loose help")
	check(a.grudge(0, 1), "and old quarrels are remembered")
	var far := history.pending.filter(func(p: Dictionary) -> bool: return p.get("shared", false))
	check(not far.is_empty(), "news of the Tharn is passed on to all")
	var at: int = t.hives.keys()[0]
	a.rescue_due = clock
	a.ask_due = clock + 1.0e9
	a.feud_due = clock + 1.0e9
	a.step(clock + 1.0)
	check(t.hives[at].saved == Tharn.SURVIVORS - 1, "and convoys that take survivors off")

	a.join(clock, 0)
	a.join(clock, 1)
	check(a.stage == Alliance.LOOSE, "two members are not yet a fleet")
	a.lost = Alliance.JOINT_AT - 1
	a.on_loss(clock, 2)
	check(a.stage == Alliance.JOINT and sim.allied == a.members, "with losses mounting the fleets are joined")
	check(not sim.factions[0].wars.has(1), "and members end their wars")
	sim._declare(sim.factions[0], sim.factions[1], sim.map.stars[sim.factions[1].capital], "again")
	check(not sim.factions[0].wars.has(1), "and start no new ones with each other")

	var holder := a.members[0] as int
	var sent := a.aid(holder)
	check(sent.size() == a.members.size() - 1, "each other member sends ships")
	t.state = "struck"
	t.strike(clock, sim.factions[holder].capital)
	var def := t.defenders()
	var own := Warship.count(sim.posted(sim.factions[atlas.holder(t.target)], t.target))
	check(def[0] > own[0], "they fight beside the defenders (%d, %d of them the holder's)" % [def[0], own[0]])
	var ally: int = t.aid.keys()[0]
	var navy := sim.factions[ally].navy.size()
	t.bury([1, 0, 0])
	check(sim.factions[ally].navy.size() == navy - 1, "and their losses are their own")
	var saved := history.pack(clock, 0.0)
	var other := History.new(Atlas.new(e.galaxy_seed, e.star_seed))
	other.unpack(saved, clock + 10.0, 0.0)
	check(other.tharn.alliance.stage == Alliance.JOINT and other.sim.allied == a.members, "the alliance is saved")

	a.leave(clock, 1, 0)
	check(not a.members.has(1) and not sim.allied.has(1), "an old grudge can take one out")
	a.held = {}
	var offers: Array[Economy.Job] = []
	main._offer_appeal(a.members[0], offers)
	check(offers.size() == 1 and offers[0].kind == "ENVOY", "a member asks the pilot to carry an appeal")
	var job: Economy.Job = offers[0]
	check(e.enlist(job) == "" and e.jobs.has(job) and job.where() == job.system, "which is taken like any job")
	e.system = job.system
	e.port = job.to
	check(e.can_complete(job) and not e.complete(job).is_empty(), "and handed in at their capital")
	a.broker(clock, job.band)
	check(a.members.has(job.band) and a.held.has(job.band), "and then they come in, and stay a while")
	t.hives = {}
	a.step(clock + 10.0)
	a.step(clock + 20.0 + Alliance.QUIET)
	check(a.stage == Alliance.NONE and sim.allied.is_empty(), "long quiet stands the alliance down")


func _test_ending(main: Node) -> void:
	await main.restart()
	await process_frame
	var e: Economy = main.economy
	var history: History = main.history
	var atlas: Atlas = main.atlas
	var t: Tharn = history.tharn
	var clock := e.clock

	var ruins := 0
	for i in 500:
		ruins += 1 if t.ruin_holds(i, "wild:planet:0") else 0
	check(ruins > 60 and ruins < 140, "some old ruins hold a relic (%d in 500)" % ruins)
	t.pilot_at = atlas.home()
	var events := t.found_relic(clock)
	check(t.state == "dread" and not events.is_empty(), "carrying one out wakes them")
	var far: int = history.sim.factions[3].capital
	t.pilot_at = far
	t.carried = true
	t.strike(clock)
	check(t.target == far, "and they make for whoever holds it")
	t.finish(clock, true)
	t.carried = false
	check(t.drawn_to() == -1, "unless it is let go")

	check(t.nest_help() == [0, 0, 0], "no fleet goes out to the nest unasked")
	main.debug.teleport(t.nest_star())
	await process_frame
	main._lay_tharn()
	check(main.docking.system.sites.has("heart"), "the queen is there to be found")
	var heart: Vector3 = main.docking.system.local("heart")
	main.combat.invulnerable = true
	main.flight.position = heart + Vector3(0, 0, 40)
	main._tharn_near()
	check(main._fuse > 0.0 and main._fuse_site == "heart", "at her heart the charge is set")
	main.flight.position = heart + Vector3(0, 0, 3000)
	var credits := e.credits
	main._burn_fuse(100.0)
	check(t.queen_dead and e.credits == credits + Tharn.QUEEN_BOUNTY and t.state != "won" and t.hives.size() == 1,
		"she dies, but her hive still stands")
	var saved := history.pack(clock, 0.0)
	var other := History.new(Atlas.new(e.galaxy_seed, e.star_seed))
	other.unpack(saved, clock, 0.0)
	check(other.tharn.queen_dead, "and that is saved")
	events = t.destroy(clock, t.hives.keys()[0], true)
	check(t.state == "won" and events.any(func(x: Dictionary) -> bool: return x.what == "won"), "with the last hive, the war is won")
	check(t.step(clock + 1.0e6).is_empty() and t.strike(clock + 1.0e6, atlas.home()).is_empty() and history.sim.allied.is_empty(),
		"and they never come again")
	main.combat.invulnerable = false

	# The other way round: hives first, queen last.
	await main.restart()
	await process_frame
	t = main.history.tharn
	t.wake(clock, "X", main.atlas.home())
	t.strike(clock)
	t.finish(clock, true)
	events = t.destroy(clock, t.hives.keys()[0], true)
	check(t.state != "won" and events.any(func(x: Dictionary) -> bool: return x.text.begins_with("NO HIVE STANDS")),
		"with her alive, no hive is not the end")
	t.kill_queen(clock)
	check(t.state == "won", "and killing her then ends it")
