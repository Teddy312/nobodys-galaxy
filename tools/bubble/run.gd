## Balances crime and the law by playing it many times.
## Run with: godot --headless --path . -s tools/bubble/run.gd -- [runs]
extends SceneTree

const DT := 1.0 / 30.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 500
	for count in [2, 3]:
		for upgrades in [0, 1, 2]:
			_fight(runs, upgrades, count)
		_escape(runs, count)
	for kind in 4:
		_hunt(runs, kind)
	for upgrades in [0, 1, 2]:
		_raid(runs, upgrades)
	_lanes(runs)
	quit()


## A hauler is jumped. The bot drops out of cruise 500 m short and goes to help.
func _raid(runs: int, upgrades: int) -> void:
	var saved := 0
	var lived := 0
	var time := 0.0
	var hurt := 0.0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		k.gun_power = Economy.GUN_POWER[upgrades]
		k.shield_power = Economy.SHIELD_POWER[upgrades]
		var f := Flight.new()
		f.position = Vector3(0, 0, 500)
		f.throttle = 0.45
		var h := Trade.Hauler.new()
		h.name = "TEST"
		k.meet(h, Vector3.ZERO, Vector3.RIGHT, true)
		var hauler := k.convoy
		var wobble := Vector2.ZERO
		var t := 0.0
		# Arriving, arming and getting going.
		var ready := rng.randf_range(2.0, 9.0)
		while t < 150.0:
			t += DT
			if k.target != null and k.target.raid and t > ready:
				if rng.randf() < 0.06:
					wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
				_aim(f, Combat.lead(f.position, k.target.position, k.target.velocity, Combat.SHOT_SPEED), wobble)
				if rng.randf() < 0.004:
					k.launch(f)
			f.step(DT)
			hauler.position += hauler.velocity * DT
			k.step(DT, f, k.target != null and k.target.raid and t > ready and f.forward().angle_to(k.target.position - f.position) < 0.2, [2, 2, 2])
			k.events.clear()
			if k.lost > 0.0 or not hauler.alive():
				break
			if not k.raiding():
				saved += 1
				time += t
				hurt += hauler.parts["HULL"] / hauler.full_hull
				break
		lived += int(k.lost <= 0.0)
	print("help a hauler (upgrades %d): saved %d%%, player survived %d%%, %.0fs, hauler hull left %d%%" % [upgrades,
		roundi(saved * 100.0 / runs), roundi(lived * 100.0 / runs), time / maxi(saved, 1), roundi(hurt * 100.0 / maxi(saved, 1))])


## An hour of the run with nobody helping: how often haulers are attacked and lost,
## and how far that moves prices.
func _lanes(runs: int) -> void:
	var maydays := 0
	var lost := 0
	var spread := 0.0
	var samples := 0
	for i in runs:
		var e := Economy.new(i + 1)
		for s in 3600:
			e.tick(1.0)
			for event in e.trade.events:
				maydays += int(event[0] == "mayday")
				lost += int(event[0] == "lost")
			e.trade.events.clear()
			if s % 60 == 0:
				for good in 5:
					spread += absf(e.price("kestrel", good) - e.price("picket", good)) / float(Economy.GOODS[good][1])
					samples += 1
	print("an hour unaided: %.1f maydays, %.1f haulers lost; price gap between the stations %d%% of base" % [
		maydays / float(runs), lost / float(runs), roundi(spread * 100.0 / samples)])


func _aim(f: Flight, at: Vector3, wobble: Vector2) -> void:
	var local := f.basis.inverse() * (at - f.position).normalized()
	var stick := Vector2(local.x, local.y) * 1.6 + wobble
	if local.z > 0.0:
		stick = Vector2(signf(local.x), local.y)
	f.stick = stick.limit_length(1.0)


func _patrol(k: Combat, f: Flight, count: int) -> void:
	var back := f.position - f.forward() * 420.0
	var side := f.basis.x * 60.0
	k.call_patrol([back + side, back - side, back - f.forward() * 60.0].slice(0, count), f.position)


## The bot turns on the patrol and holds fire, with a thumb's wobble.
func _fight(runs: int, upgrades: int, count: int) -> void:
	var won := 0
	var hull := 0.0
	var time := 0.0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		k.gun_power = Economy.GUN_POWER[upgrades]
		k.shield_power = Economy.SHIELD_POWER[upgrades]
		var f := Flight.new()
		f.throttle = 0.45
		_patrol(k, f, count)
		var wobble := Vector2.ZERO
		var t := 0.0
		var ready := rng.randf_range(2.0, 8.0)
		while t < 120.0:
			t += DT
			if k.target != null and t > ready:
				if rng.randf() < 0.06:
					wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
				_aim(f, Combat.lead(f.position, k.target.position, k.target.velocity, Combat.SHOT_SPEED), wobble)
				if rng.randf() < 0.004:
					k.launch(f)
			f.step(DT)
			k.step(DT, f, k.target != null and t > ready and f.forward().angle_to(k.target.position - f.position) < 0.2, [2, 2, 2])
			k.events.clear()
			if k.lost > 0.0:
				break
			if k.pirates.is_empty():
				won += 1
				hull += k.hull
				break
		time += t
	print("fight the patrol (%d ships, upgrades %d): won %d%%, hull left %d, %.0fs" % [count, upgrades,
		roundi(won * 100.0 / runs), roundi(hull / maxi(won, 1)), time / runs])


func _escape(runs: int, count: int) -> void:
	var away := 0
	var hull := 0.0
	var time := 0.0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		var f := Flight.new()
		f.throttle = 0.35
		_patrol(k, f, count)
		var t := 0.0
		var ready := rng.randf_range(1.0, 6.0)
		while t < 120.0:
			t += DT
			if t > ready:
				f.throttle = 1.0
				f.boost = 0.7 + 0.15 * 3
				if not k.pirates.is_empty():
					var middle := Vector3.ZERO
					for p in k.pirates:
						middle += p.position / k.pirates.size()
					_aim(f, f.position * 2.0 - middle, Vector2.ZERO)
			f.step(DT)
			k.step(DT, f, false, [0, 3, 3])
			k.events.clear()
			if k.lost > 0.0:
				break
			if k.pirates.is_empty():
				away += 1
				hull += k.hull
				time += t
				break
	print("run from the patrol: got away %d%%, hull left %d, %.0fs" % [roundi(away * 100.0 / runs),
		roundi(hull / maxi(away, 1)), time / maxi(away, 1)])


## How long a fleeing ship of each kind lasts under an unupgraded ship's guns.
func _hunt(runs: int, kind: int) -> void:
	var killed := 0
	var time := 0.0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var traffic := Traffic.new(1)
		var ship: Traffic.Ship = traffic.ships[kind]
		ship.state = Traffic.State.LEAVING
		ship.position = Vector3(0, 0, -300)
		ship.path = PackedVector3Array([ship.position, Vector3(0, 0, -20000)])
		ship.leg = 1
		ship.speed = 30.0
		var k := Combat.new(i + 1)
		var f := Flight.new()
		f.position = Vector3(rng.randf_range(-150, 150), rng.randf_range(-80, 80), 0)
		f.throttle = 0.5
		var wobble := Vector2.ZERO
		var t := 0.0
		while t < 90.0 and ship.state != Traffic.State.AWAY:
			t += DT
			traffic._move(ship, DT)
			k.watch(traffic, Vector3.ZERO, DT)
			var found: Array = k.civilians.filter(func(p: Combat.Pirate) -> bool: return p.civil == ship)
			if found.is_empty():
				break
			var p: Combat.Pirate = found[0]
			k.target = p
			if rng.randf() < 0.06:
				wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			_aim(f, Combat.lead(f.position, p.position, p.velocity, Combat.SHOT_SPEED), wobble)
			f.throttle = 1.0 if f.position.distance_to(p.position) > 200.0 else 0.3
			f.step(DT)
			k.step(DT, f, f.forward().angle_to(p.position - f.position) < 0.2 and f.position.distance_to(p.position) < 400.0, [2, 2, 2])
			if k.events.any(func(e: Array) -> bool: return e[0] == "struck"):
				traffic.flee(ship)
			k.events.clear()
			if not p.alive():
				killed += 1
				time += t
				break
	print("%s under fire: destroyed %d%%, after %.0fs" % [Traffic.LABELS[kind], roundi(killed * 100.0 / runs), time / maxi(killed, 1)])
