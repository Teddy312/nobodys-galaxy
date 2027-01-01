## Flies the autopilot many times, in many systems and from anywhere in the stations'
## orbits, to check it always arrives, never goes through anything and how long it takes.
## Run with: godot --headless --path . -s tools/cruise/run.gd -- [runs] [first]
extends SceneTree

const DT := 1.0 / 60.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 200
	var first := int(args[1]) if args.size() > 1 else 0
	var atlases := {}
	var times := {}
	var failed := []
	for n in range(first, first + runs):
		var rng := RandomNumberGenerator.new()
		rng.seed = n + 1
		var galaxy := 1000 + n / 10
		if not atlases.has(galaxy):
			atlases = {galaxy: Atlas.new(galaxy)}
		var atlas: Atlas = atlases[galaxy]
		var settled: Array = atlas.stars.filter(func(s: GalaxyMap.Star) -> bool: return atlas.settled(s.id))
		var id: int = atlas.home() if n % 10 == 0 else settled[rng.randi() % settled.size()].id
		var gates: Array = atlas.gates(id)
		var ring := "gate:%d" % gates[rng.randi() % gates.size()]
		var leg: Array = [["kestrel", "picket"], ["picket", "kestrel"], ["kestrel", ring], [ring, "kestrel"]][n % 4]
		var cruise := Cruise.new()
		var sys := cruise.system
		sys.build(atlas.layout(id))
		sys.time = rng.randf_range(7.0e8, 1.0e9)
		var from: String = leg[0]
		var to: String = leg[1]
		sys.reframe(from)
		var f := Flight.new()
		# Where a launch leaves you: just past the drive's lock, facing any way at all.
		var out := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if from == "kestrel":
			out = Vector3(out.x * 0.3, out.y * 0.3, -1.0).normalized()
		f.position = cruise.centre(from) + out * (cruise.lock_of(from) + rng.randf_range(20.0, 600.0))
		var nose := Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn()).normalized()
		f.basis = Basis.looking_at(nose)
		f.velocity = nose * f.top_speed
		cruise.engage(f, to)
		cruise.target = to
		cruise.autopilot = true
		var t := 0.0
		var through := false
		var arrived := false
		while t < 700.0:
			t += DT
			sys.time += DT
			if cruise.cruising():
				f.position += sys.keep(f.position, to)
			else:
				f.step(DT)
			var result := cruise.step(DT, f)
			if int(t / DT) % 6 == 0 or result != "":
				for body: String in sys.bodies():
					through = through or f.position.distance_to(sys.local(body)) < sys.radius(body) * 0.999
			# A gate is flown through rather than stopped at.
			if result == "through":
				arrived = cruise.target == to and f.position.distance_to(cruise.centre(to)) < 1.0
				break
			if result == "arrived" or (not cruise.active() and t > 4.0):
				arrived = cruise.target == to and absf(cruise.clear_of(to, f.position)) < 60.0
				break
		var kind := "%s to %s" % [from.get_slice(":", 0), to.get_slice(":", 0)]
		if arrived and not through:
			if not times.has(kind):
				times[kind] = []
			times[kind].append(t)
		else:
			failed.append([n + 1, kind, through, cruise.target, roundi(t)])
	for kind: String in times:
		var list: Array = times[kind]
		list.sort()
		print("%s: %d arrived, seconds: %d typical, %d shortest, %d longest" % [kind, list.size(),
			list[list.size() / 2], list[0], list[-1]])
	print("%d of %d trips failed %s" % [failed.size(), runs, str(failed.slice(0, 10))])
	quit()
