## Flies the autopilot many times, with the stations and moon at random points in their
## orbits, to check it always arrives, never goes through anything and how long it takes.
## Run with: godot --headless --path . -s tools/cruise/run.gd -- [runs]
extends SceneTree

const DT := 1.0 / 60.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 500
	for from in StarSystem.STATIONS:
		_legs(runs, from, Economy.other(from))
	quit()


func _legs(runs: int, from: String, to: String) -> void:
	var times := []
	var distances := []
	var failed := []
	var wrong_side := 0
	var fastest := 0.0
	for n in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = n + 1
		var cruise := Cruise.new()
		var sys := cruise.system
		sys.time = rng.randf_range(0.0, 100000.0)
		sys.reframe(from)
		var f := Flight.new()
		# Where a launch leaves you: just past the drive's lock, facing any way at all.
		var out := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if from == "kestrel":
			out = Vector3(out.x * 0.3, out.y * 0.3, -1.0).normalized()
		f.position = cruise.centre(from) + out * (Cruise.LOCK[from] + rng.randf_range(20.0, 600.0))
		var nose := Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn()).normalized()
		f.basis = Basis.looking_at(nose)
		f.velocity = nose * f.top_speed
		cruise.engage(f, to)
		cruise.target = to
		cruise.autopilot = true
		distances.append(f.position.distance_to(cruise.centre(to)) / 1000.0)
		var t := 0.0
		var through := false
		var arrived := false
		while t < 400.0:
			t += DT
			sys.time += DT
			if cruise.cruising():
				f.position += sys.keep(f.position, to)
			else:
				f.step(DT)
			var result := cruise.step(DT, f)
			fastest = maxf(fastest, cruise.speed)
			for body in StarSystem.BODIES:
				through = through or f.position.distance_to(sys.local(body)) < StarSystem.RADIUS[body]
			if result == "arrived" or (not cruise.active() and t > 4.0):
				arrived = cruise.target == to and absf(cruise.clear_of(to, f.position)) < 10.0
				break
		if arrived and not through:
			times.append(t)
			if to == "kestrel" and f.position.z > sys.local("kestrel").z + Docking.MOUTH_AT.z - 300.0:
				wrong_side += 1
		else:
			failed.append([n + 1, through, cruise.target, roundi(t)])
	times.sort()
	distances.sort()
	print("%s to %s: %d of %d arrived, %d-%dKM, seconds: %.0f typical, %.0f shortest, %.0f longest; top %dKM/S; wrong side of the door %d" % [
		from, to, times.size(), runs, roundi(distances[0]), roundi(distances[-1]), times[times.size() / 2], times[0], times[-1],
		roundi(fastest / 1000.0), wrong_side])
	if not failed.is_empty():
		print("  failed [seed, through a body, target, seconds]: ", failed.slice(0, 8))
