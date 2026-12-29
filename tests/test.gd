## Run with: godot --headless --path . -s tests/test.gd
extends SceneTree

var _failed := 0


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func run(f: Flight, seconds: float) -> void:
	for i in int(seconds * 60):
		f.step(1.0 / 60.0)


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
	var before: Vector3 = main.flight.position
	main._physics_process(1.0)
	check(main.flight.position == before, "nothing flies while docked")
	var tap := func(name: String) -> void:
		h.press(h.to_canvas(StationMenu.button_rect(StationMenu.BUTTONS.find(name)).get_center()))
	main.combat.hull = 40.0
	main.combat.ammo = 1
	tap.call("YOUR SHIP")
	check(h.speaker == "YOUR SHIP" and h.lines[0].begins_with("HULL 40"), "the menu shows the ship's state")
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
	check(not main.docking.inside and main.flight.position.z < Docking.mouth().z, "flying straight ahead takes you out of the door")
	await _test_docking(main, c)

	var art := func(p: Vector2) -> Vector2: return c.to_canvas(p)
	var drift: Vector2 = art.call(Cockpit.DRIFT_HIT.get_center())
	var arm: Vector2 = art.call(Cockpit.ARM_HIT.get_center())
	var mid: Vector2 = art.call(Vector2(180, 500))
	var start: Vector2 = art.call(Vector2(110, 720))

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
	c.press(2, art.call(Vector2(60, 570)))
	check(main.flight.throttle > 0.8, "throttle goes up")
	c.drag(2, art.call(Vector2(60, 540)))
	check(main.flight.throttle == 1.0, "throttle goes to full")
	c.drag(2, art.call(Vector2(40, 700)))
	check(main.flight.throttle == 0.0, "throttle goes to zero")
	c.release(2)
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
	c.press(2, art.call(Cockpit.on_screen(Cockpit.CENTRE) * Vector2(10, 60)))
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

	# Fly straight at the first ring.
	main.flight.position = Vector3.ZERO
	main.flight.basis = Basis.IDENTITY
	main.flight.throttle = 1.0
	for i in 240:
		main._physics_process(1.0 / 60.0)
	check(main.space.next_ring >= 1, "flying through a ring counts it")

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
	var screen: Vector2 = art.call(Cockpit.on_screen(Cockpit.LEFT) * Vector2(30, 40))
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
	_test_station_shape()
	_test_traffic()
	DirAccess.remove_absolute("user://test_tuning.cfg")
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
	var front: Vector3 = Docking.mouth() + Vector3(0, 0, -60)
	main.docking.traffic.ships.clear()
	check(not approach(main, front, 0.3, 4.0), "the door stays shut without clearance")
	check(main.flight.position.z < Docking.mouth().z, "and the ship bounces off it")
	main.flight.position = front
	c.press(5, c.to_canvas(Cockpit.DOCK_HIT.get_center()))
	c.release(5)
	check(main.docking.cleared, "REQUEST DOCK gives clearance")
	check(not approach(main, front, 1.0, 1.0) and main.flight.position.z < Docking.mouth().z, "coming in too fast is turned away")
	main.combat.spawn_wave(main.flight)
	var wave: int = main.combat.wave
	c.set_armed(true)
	check(approach(main, front, 0.33, 30.0), "a slow approach ends parked on a pad")
	var rest: Vector3 = Docking.mouth() + Docking.pad_at(main.docking.pad) + Vector3(0, Docking.PARK_HEIGHT, 0)
	check(main.flight.position.is_equal_approx(rest) and main.docking.traffic.taken(main.docking.pad), "on a pad kept for you")
	check(not c.armed and main.combat.pirates.is_empty() and main.combat.wave == wave - 1, "docking ends the fight and disarms")
	main.launch()
	check(main.docking.phase == Docking.Phase.LIFTING, "and you can launch again")
	main.docking.phase = Docking.Phase.FREE
	main.docking.inside = false
	main.flight.position = Vector3.ZERO
	main._physics_process(1.0 / 60.0)
	c.set_armed(true)
	check(main.combat.countdown > 0.0, "arming outside brings pirates again")
	c.set_armed(false)
	main.combat.leave()
	main.combat.wave = 0
	await process_frame


func _test_station_shape() -> void:
	var d := Docking.new()
	var f := Flight.new()
	d.traffic.ships.clear()
	f.position = Docking.mouth() + Vector3(180, 20, 2)
	check(d.step(0.0, f) == "bumped" and f.position.z <= Docking.mouth().z - 2.9, "the face of the station is solid")
	f.position = Docking.mouth() + Docking.HULL_AT + Vector3(Docking.HULL_RADIUS - 5.0, 0, 0)
	check(d.step(0.0, f) == "bumped" and not Docking.in_hull(f.position - Docking.mouth(), 2.9), "so is the round hull")
	f.position = Docking.mouth() + Vector3(0, Docking.RING_RADIUS + 10.0, Docking.RING_Z)
	check(d.step(0.0, f) == "bumped", "and the ring")
	f.position = Docking.mouth() + Vector3(10, 0, 1000)
	check(d.step(0.0, f) == "bumped", "and the shaft")
	d.inside = true
	f.position = Docking.mouth() + Vector3(Docking.HALL_HALF - 2.0, 0, 300)
	check(d.step(0.0, f) == "bumped" and Docking.within_hangar(f.position - Docking.mouth()), "so are the hangar walls")
	f.position = Docking.mouth() + Vector3(0, Docking.FLOOR - 1.0, 300)
	d.step(0.0, f)
	check(f.position.y - Docking.mouth().y >= Docking.FLOOR + 2.9, "and the deck")
	d.inside = false
	f.position = Docking.mouth() + Vector3(0, 0, -Docking.HAIL_RANGE - 10.0)
	check(not d.hail(f), "too far away to ask for docking")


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
			if ship.state != Traffic.State.AWAY and p.z > 0.0 and not Docking.within_hangar(p):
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
