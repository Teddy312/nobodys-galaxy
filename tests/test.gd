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
	c.release(2)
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

	DirAccess.remove_absolute("user://test_tuning.cfg")
	print("%d failed" % _failed)
	quit(1 if _failed else 0)
