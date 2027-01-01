## How a lone pilot in a small ship gets on against each kind of enemy, with base
## gear and with everything bought. The pilot is a simple one: runs at the nearest,
## weaves, pulls away when close and breaks off to let the shield come back.
## Run with: godot --headless --path . -s tools/war/matchups.gd [-- runs [scenario]]
extends SceneTree

const DT := 1.0 / 30.0
const LONG := 180.0
## [name, fighters, gunships, frigates, capitals, friendly swarm]
const SCENARIOS := [
	["1 fighter", 1, 0, 0, 0, 0], ["2 fighters", 2, 0, 0, 0, 0], ["3 fighters", 3, 0, 0, 0, 0],
	["4 fighters", 4, 0, 0, 0, 0], ["6 fighters", 6, 0, 0, 0, 0], ["1 gunship", 0, 1, 0, 0, 0],
	["1 frigate", 0, 0, 1, 0, 0], ["1 capital", 0, 0, 0, 1, 0],
	["frigate, 12 friends", 0, 0, 1, 0, 12], ["capital, 20 friends", 0, 0, 0, 1, 20],
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if not args.is_empty() else 150
	for i in SCENARIOS.size():
		if args.size() > 1 and int(args[1]) != i:
			continue
		for geared in [false, true]:
			_match(SCENARIOS[i], geared, runs)
	quit()


func _match(s: Array, geared: bool, runs: int) -> void:
	var won := 0
	var died := 0
	var time := 0.0
	var first_hit := 0.0
	var mounts := 0.0
	var hull := 0.0
	for run in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = run + 1
		var k := Combat.new(run + 1)
		var f := Flight.new()
		f.throttle = 0.6
		if geared:
			k.gun_power = Economy.GUN_POWER[2]
			k.shield_power = Economy.SHIELD_POWER[2]
		var big: Combat.Pirate = null
		var big_battle: bool = s[3] + s[4] > 0
		if big_battle:
			k.open_battle(Vector3(0, 0, -900), Vector3.RIGHT, [1, 2], [[1 + s[5], 0, 0], [0, s[3], s[4]]])
			var friends := 0
			for p: Combat.Pirate in k.war_ships():
				if p.size > 0:
					big = p
					p.position = Vector3(0, 0, -700)
				elif p.side == 1:
					if friends >= s[5]:
						# One ship far off keeps the fight from being called.
						p.position = Vector3(0, 6000, 0)
						p.parts["ENGINES"] = 0.0
						p.parts["GUNS"] = 0.0
					friends += 1
			k.join(1)
		else:
			k.ambush = s[1] + s[2]
			k.spawn_wave(f)
			for j in s[2]:
				Combat.make_gunship(k.pirates[j])
		var t := 0.0
		var wobble := Vector2.ZERO
		var away := 0.0
		var down := false
		while t < LONG:
			t += DT
			if big_battle:
				if big.alive() and not big.fled:
					k.target = big
			elif k.target == null or not k.target.alive() or rng.randf() < 0.01:
				k.target = Combat.nearest_of(k.pirates, f.position)
			if k.target == null:
				break
			if k.target.size > 0:
				# Turrets first, then whatever is nearest.
				k.part = Combat.BIG_PARTS.find("GUNS") if k.target.parts["GUNS"] > 0.0 else 0
			var spot := k.aim_point(k.target, f.position)
			var far := f.position.distance_to(spot)
			if rng.randf() < 0.1:
				wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 0.7
			away -= DT
			if away <= 0.0 and (far < (160.0 if big_battle else 60.0) or k.shield < 20.0 and rng.randf() < 0.1):
				away = 5.0 if k.shield < 20.0 else 2.0
			f.throttle = 1.0 if away > 0.0 or far > 250.0 else 0.4
			var aim_at := Combat.lead(f.position, spot, k.target.velocity, Combat.SHOT_SPEED)
			if away > 0.0:
				aim_at = f.position * 2.0 - spot + Vector3(0, 60, 0)
			_aim(f, aim_at, wobble)
			if far < 500.0 and rng.randf() < 0.01:
				k.launch(f)
			f.step(DT)
			var out := k.hull_bounce(f.position)
			if out != Vector3.ZERO:
				f.position = out
			k.step(DT, f, away <= 0.0 and f.forward().angle_to(spot - f.position) < 0.2 and far < 480.0, [2, 2, 2])
			k.events.clear()
			if k.lost > 0.0:
				down = true
				break
			if big_battle and not big.alive():
				break
			if not big_battle and k.pirates.is_empty():
				break
		time += t
		if down:
			died += 1
		elif (big_battle and not big.alive()) or (not big_battle and k.pirates.is_empty()):
			won += 1
		if big != null:
			hull += 1.0 - maxf(big.parts["HULL"], 0.0) / big.full_hull
			mounts += big.mounts.filter(func(m: Battle.Mount) -> bool: return m.hp <= 0.0).size()
	var line := "%-22s %-6s won %3d%%  shot down %3d%%  ran on %3d%%  %3.0fs" % [s[0], "geared" if geared else "base",
		roundi(won * 100.0 / runs), roundi(died * 100.0 / runs), roundi((runs - won - died) * 100.0 / runs), time / runs]
	if s[3] + s[4] > 0:
		line += "  hull lost %d%%  parts knocked out %.1f" % [roundi(hull * 100.0 / runs), mounts / runs]
	print(line)


func _aim(f: Flight, at: Vector3, wobble: Vector2) -> void:
	var local := f.basis.inverse() * (at - f.position).normalized()
	var stick := Vector2(local.x, local.y) * 1.6 + wobble
	if local.z > 0.0:
		stick = Vector2(signf(local.x), local.y)
	f.stick = stick.limit_length(1.0)
