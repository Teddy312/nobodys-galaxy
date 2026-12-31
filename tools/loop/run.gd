## Balances the trading loop by playing it many times.
## Run with: godot --headless --path . -s tools/loop/run.gd -- [players] [fights]
extends SceneTree

const LEG := 215.0         ## seconds from one menu to the next by cruise, as measured by tests/test.gd
const MENU := 20.0         ## seconds a player spends shopping
const DT := 1.0 / 30.0

var galaxies: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var players := int(args[0]) if args.size() > 0 else 200
	var fights := int(args[1]) if args.size() > 1 else 200
	for i in 5:
		galaxies.append(Atlas.new(i + 1))
	var odds := {}
	for upgrades in [0, 2]:
		for size in [1, 2, 3]:
			odds[[upgrades, size]] = _fights(fights, size, upgrades)
	for size in [1, 2, 3]:
		_escapes(fights, size)
	for style in ["trader", "courier", "mixed", "careless"]:
		_players(players, style, odds)
	quit()


## A plain autopilot that turns to the target and holds fire. Its aim wobbles like a thumb.
func _fight(seed_value: int, size: int, upgrades: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := Combat.new(seed_value)
	k.gun_power = Economy.GUN_POWER[upgrades]
	k.shield_power = Economy.SHIELD_POWER[upgrades]
	var f := Flight.new()
	f.throttle = 0.45
	k.lie_in_wait(size)
	var wobble := Vector2.ZERO
	var time := 0.0
	# A thumb takes a while to arm and get going.
	var ready := Combat.ARRIVE_AFTER + rng.randf_range(2.0, 8.0)
	while time < 120.0:
		time += DT
		if k.target != null and time > ready:
			var goal := Combat.lead(f.position, k.target.position, k.target.velocity, Combat.SHOT_SPEED)
			var local := f.basis.inverse() * (goal - f.position).normalized()
			if rng.randf() < 0.06:
				wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			var stick := Vector2(local.x, local.y) * 1.6 + wobble
			if local.z > 0.0:
				stick = Vector2(signf(local.x), local.y)
			f.stick = stick.limit_length(1.0)
			if rng.randf() < 0.004:
				k.launch(f)
		f.step(DT)
		k.step(DT, f, k.target != null and time > ready and f.forward().angle_to(k.target.position - f.position) < 0.2, [2, 2, 2])
		k.events.clear()
		if k.lost > 0.0:
			return {"won": false, "hull": 0.0, "time": time, "missiles": Combat.MISSILES - k.ammo}
		if k.countdown < 0.0 and k.pirates.is_empty():
			return {"won": true, "hull": k.hull, "time": time, "missiles": Combat.MISSILES - k.ammo}
	return {"won": false, "hull": k.hull, "time": time, "missiles": Combat.MISSILES - k.ammo}


## Pulled out of cruise there is no station near, so running means turning tail at full
## throttle until the pirates give up and the drive can be started again.
func _escapes(count: int, size: int) -> void:
	var away := 0
	var hull := 0.0
	var time := 0.0
	for i in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		var f := Flight.new()
		f.throttle = 0.35
		k.lie_in_wait(size)
		var t := 0.0
		var ready := Combat.ARRIVE_AFTER + rng.randf_range(1.0, 5.0)
		while t < 120.0:
			t += DT
			if t > ready:
				f.throttle = 1.0
				if not k.pirates.is_empty():
					var middle := Vector3.ZERO
					for p in k.pirates:
						middle += p.position / k.pirates.size()
					var local := f.basis.inverse() * (f.position - middle).normalized()
					var stick := Vector2(local.x, local.y) * 1.6
					if local.z > 0.0:
						stick = Vector2(1.0 if local.x >= 0.0 else -1.0, local.y)
					f.stick = stick.limit_length(1.0)
			f.step(DT)
			# Power to the engines and shields, as a fleeing pilot would set it.
			f.boost = 0.7 + 0.15 * 3
			k.step(DT, f, false, [0, 3, 3])
			k.events.clear()
			if k.lost > 0.0:
				break
			if k.countdown < 0.0 and k.pirates.is_empty():
				away += 1
				hull += k.hull
				time += t
				break
	print("run: %d pirates: got away %d%%, hull left %d, %.0fs" % [size, roundi(away * 100.0 / count),
		roundi(hull / maxi(away, 1)), time / maxi(away, 1)])


func _fights(count: int, size: int, upgrades: int) -> Dictionary:
	var won := 0
	var hull := 0.0
	var time := 0.0
	var missiles := 0.0
	for i in count:
		var r := _fight(i + 1, size, upgrades)
		won += int(r.won)
		hull += r.hull if r.won else 0.0
		missiles += r.missiles
		time += r.time
	var result := {"win": won / float(count), "hull": hull / maxi(won, 1), "time": time / count, "missiles": missiles / count}
	print("fight: %d pirates, upgrades %d: won %d%%, hull left %d, %.0fs, %.1f missiles" % [size, upgrades,
		roundi(result.win * 100), roundi(result.hull), result.time, result.missiles])
	return result


## Returns where the trip goes: where the best haul on the board wants to be, or the usual run.
func _shop(e: Economy, style: String, rng: RandomNumberGenerator) -> String:
	var bound := Economy.other(e.port)
	if style != "trader":
		var slots := range(Economy.BOARD_SIZE)
		slots.sort_custom(func(a: int, b: int) -> bool: return e.boards[e.port][a].pay > e.boards[e.port][b].pay)
		for slot in slots:
			var job: Economy.Job = e.boards[e.port][slot]
			# Runs inside the system only: the autopilot does not do gates.
			if job.courier() and job.system == e.system and (e.jobs.is_empty() or job.to == bound):
				if e.take(slot) == "":
					bound = job.to
	if style == "courier":
		return bound
	var away := bound
	if style == "careless":
		e.buy(rng.randi() % Industry.COUNT, e.hold())
		return bound
	# Best profit per space first, going by the other place's usual prices.
	var order := range(Industry.COUNT).filter(func(g: int) -> bool: return g != Economy.STIMS)
	order.sort_custom(func(a: int, b: int) -> bool: return e.sell_price(away, a) - e.price(e.port, a) > e.sell_price(away, b) - e.price(e.port, b))
	for good in order:
		while e.sell_price(away, good) > e.price(e.port, good) * 1.12 and e.buy(good, 1) == 1:
			pass
	return bound


func _players(count: int, style: String, odds: Dictionary) -> void:
	var first := []
	var all := []
	var purse := {5: [], 15: [], 30: []}
	var lost := 0
	var fights := 0
	var broke := 0
	for n in count:
		var atlas: Atlas = galaxies[n % galaxies.size()]
		Economy.PORTS = atlas.ports(atlas.home()).map(func(p: Dictionary) -> String: return p.id)
		Economy.PORT_SHORT = {}
		for p: Dictionary in atlas.ports(atlas.home()):
			Economy.PORT_SHORT[p.id] = p.name
		var e := Economy.new(n + 1)
		# The shelves of a whole galaxy, as in the game, starting at home.
		e.settle_in(atlas.home())
		var market := Market.new(atlas)
		# Only the neighbourhood: nothing further off reaches these shelves in two hours.
		var near := {e.system: true}
		for i in 2:
			for id: int in near.keys():
				for other: int in atlas.gates(id):
					near[other] = true
		market.keep_only(near)
		e.join(market)
		e.open_ports()
		e.post_boards({})
		var rng := RandomNumberGenerator.new()
		rng.seed = n + 99
		var t := 0.0
		var got_first := -1.0
		var got_all := -1.0
		var marks := [5, 15, 30]
		while t < 7200.0 and got_all < 0.0:
			for good in Industry.COUNT:
				e.sell(good, 99)
			# Upgrades before cargo, keeping enough back to trade with.
			for part in ["HOLD", "ENGINE", "GUNS", "SHIELDS"]:
				if e.cost(part) > 0 and e.credits >= e.cost(part) + (250 if style != "courier" else 100):
					e.upgrade(part)
					if got_first < 0.0:
						got_first = t
			if Economy.UPGRADES.all(func(p: String) -> bool: return e.cost(p) == 0):
				got_all = t
				break
			var bound := _shop(e, style, rng)
			if e.used() == 0 and e.credits < 20:
				broke += 1
			var value := e.cargo_value()
			var away := bound
			var time := LEG + MENU
			var band := e.market.pirates.strongest(e.system)
			if band != null and rng.randf() < Main.ambush_chance(value):
				var size := mini(Main.ambush_size(value), band.ships.size())
				var level: int = mini(e.levels["GUNS"], e.levels["SHIELDS"])
				var o: Dictionary = odds[[2 if level > 0 else 0, size]]
				# Half the time a player runs for it; running costs time and a few hits.
				if rng.randf() < 0.5:
					time += 25.0
					e.pay(rng.randi_range(0, 15))
				else:
					fights += 1
					time += o.time
					if rng.randf() > o.win:
						lost += 1
						e.lose_ship()
						away = "kestrel"
					else:
						e.pay(e.repair_cost(o.hull, roundi(o.missiles)))
						for i in size:
							e.killed(band.id, band.ships[0])
			for i in int(time / 5.0):   # five seconds at a time is close enough
				e.tick(5.0)
			t += time
			e.arrive(away)
			for job: Economy.Job in e.jobs.duplicate():
				e.complete(job)
			for i in range(e.loot.size() - 1, -1, -1):
				e.sell_loot(i)
			for m in marks.duplicate():
				if t >= m * 60.0:
					var worth := e.credits + e.cargo_value()
					for part in Economy.UPGRADES:
						for l in e.levels[part]:
							worth += Economy.COSTS[part][l]
					purse[m].append(worth)
					marks.erase(m)
		first.append(got_first / 60.0 if got_first >= 0.0 else 999.0)
		all.append(got_all / 60.0 if got_all >= 0.0 else 999.0)
	first.sort()
	all.sort()
	var mid := func(a: Array) -> String:
		if a.is_empty():
			return "-"
		a.sort()
		return "%d (%d-%d)" % [a[a.size() / 2], a[a.size() / 10], a[a.size() * 9 / 10]]
	print("%s: first upgrade at %.1f min (%.1f-%.1f), all at %.0f min (%.0f-%.0f); earned after 5/15/30 min: %s / %s / %s; ships lost %.1f, fights %.1f, stuck broke %d" % [
		style, first[count / 2], first[count / 10], first[count * 9 / 10], all[count / 2], all[count / 10], all[count * 9 / 10],
		mid.call(purse[5]), mid.call(purse[15]), mid.call(purse[30]), lost / float(count), fights / float(count), broke])
