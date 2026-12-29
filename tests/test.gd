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

	var start := c.steer_rect().get_center()
	c.press(0, start)
	c.drag(0, start + Vector2(400, -400))
	check(main.flight.stick.x > 0.6 and main.flight.stick.y > 0.6, "left thumb steers from where it lands")
	c.press(1, c.drift_center())
	check(main.flight.drifting, "drift works while steering")
	c.release(1)
	check(not main.flight.drifting and main.flight.stick.length() > 0.9, "letting go of drift keeps steering")
	c.release(0)
	check(main.flight.stick == Vector2.ZERO, "lifting the thumb stops the turn")
	var th := c.throttle_rect()
	c.press(2, Vector2(th.get_center().x, th.position.y + 1))
	check(main.flight.throttle > 0.98, "throttle goes to full")
	c.drag(2, Vector2(th.get_center().x, th.end.y + 50))
	check(main.flight.throttle == 0.0, "throttle goes to zero")
	c.release(2)
	c.press(0, c.tune_rect().get_center())
	c.press(0, c.plus_rect(0).get_center())
	check(is_equal_approx(main.flight.turn_speed, 1.8), "tuning panel changes the ship")
	c.press(0, c.tune_rect().get_center())

	# The big screen swipes between its five pages.
	var mid := c.screen_rect().get_center()
	c.press(3, mid)
	c.drag(3, mid - Vector2(200, 0))
	c.release(3)
	check(c.page == 1, "swiping left shows the next screen")
	for i in 2:
		c.press(3, mid)
		c.drag(3, mid + Vector2(200, 0))
		c.release(3)
	check(c.page == 4, "swiping right goes back and wraps round")

	# Arming is only ever by the button.
	check(not c.armed, "starts with weapons safe")
	c.press(0, c.steer_rect().get_center())
	c.drag(0, c.steer_rect().get_center() + Vector2(150, 0))
	c.press(1, c.arm_rect().get_center())
	c.release(1)
	check(c.armed, "ARM button arms")
	check(main.flight.stick.x > 0.5, "arming keeps your steering")
	c.press(1, c.fire_center())
	check(c.firing, "right thumb holds fire")
	c.press(2, c.drift_center())
	check(main.flight.drifting and c.firing, "drift and fire are separate buttons")
	c.release(1)
	c.release(2)
	c.press(2, c.missile_center())
	check(c.missile_held and not c.firing and not main.flight.drifting, "missiles have their own button")
	c.release(2)
	c.press(2, c.power_rect(0).get_center())
	c.release(2)
	check(c.power == [3, 1, 2] or c.power == [3, 2, 1], "tapping a power bar moves a pip into it")
	c.press(1, c.arm_rect().get_center())
	check(not c.armed and not c.firing, "the same button disarms")
	c.release(0)
	for tall in [1920.0, 2400.0]:
		c.size = Vector2(1080, tall)
		for mode in [false, true]:
			c.set_armed(mode)
			var buttons := [[c.drift_center(), c.drift_radius()]]
			if mode:
				buttons.append_array([[c.fire_center(), c.fire_radius()], [c.missile_center(), c.missile_radius()]])
			var clear := true
			for i in buttons.size():
				var p: Vector2 = buttons[i][0]
				var r: float = buttons[i][1]
				clear = clear and p.y + r <= tall and p.x + r <= 1080 and p.y - r >= c.steer_rect().position.y - 10
				for j in range(i + 1, buttons.size()):
					clear = clear and p.distance_to(buttons[j][0]) >= r + buttons[j][1]
			check(clear, "buttons fit and don't overlap (%d, %s)" % [tall, "combat" if mode else "flying"])
	c.set_armed(false)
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
