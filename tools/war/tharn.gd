## Balance of the fight with the Tharn swarm: alone, and with a simple pilot helping.
## Run with: godot --headless --path . -s tools/war/tharn.gd [-- runs [swarm]]
extends SceneTree

const DT := 1.0 / 30.0
## What the station has: a bare watch, then a warned and reinforced one.
const DEFENDERS := [[27, 3, 0], [62, 8, 0]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if not args.is_empty() else 150
	var swarm := int(args[1]) if args.size() > 1 else Tharn.SWARM
	var only := int(args[2]) if args.size() > 2 else -1
	for def: Array in (DEFENDERS if only < 0 else [DEFENDERS[only / 2]]):
		for pilot in ([false, true] if only < 0 else [only % 2 == 1]):
			_fight(runs, pilot, def, swarm)
	quit()


func _fight(runs: int, pilot: bool, def: Array, swarm: int) -> void:
	var won := 0
	var time := 0.0
	var over := 0.0
	var left := 0
	var locks := 0
	var lost := 0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		var f := Flight.new()
		f.throttle = 0.5
		if not pilot:
			f.position = Vector3(0, 6000, 0)
			k.invulnerable = true
		k.open_battle(Vector3(0, 0, -900), Vector3.RIGHT, [Tharn.CULTURE, 1], [Tharn.fielded(swarm), def])
		if pilot:
			k.join(2)
		var t := 0.0
		var wobble := Vector2.ZERO
		var died := false
		while t < 700.0 and k.battle and k.fight.decided == 0:
			t += DT
			if pilot:
				if k.target == null or (k.target.size > 0 and rng.randf() < 0.02):
					var small: Array[Combat.Pirate] = k.pirates.filter(func(p: Combat.Pirate) -> bool: return p.size == 0)
					k.target = Combat.nearest_of(small if not small.is_empty() else k.pirates, f.position)
				if k.target != null:
					if rng.randf() < 0.12:
						wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
					var spot := k.aim_point(k.target, f.position)
					f.throttle = 0.5 if f.position.distance_to(spot) > 200.0 else 0.2
					var at := Combat.lead(f.position, spot, k.target.velocity, Combat.SHOT_SPEED)
					for p: Combat.Pirate in k.pirates:
						if p.size > 0 and f.position.distance_to(p.position) < Battle.FLAK_REACH:
							at = f.position * 2.0 - p.position
							f.throttle = 1.0
					var local := f.basis.inverse() * (at - f.position).normalized()
					f.stick = (Vector2(local.x, local.y) * 3.0 + wobble * 0.35).limit_length(1.0)
					if local.z > 0.0 and f.stick.length() < 0.5:
						f.stick = Vector2(1.0, 0.0)
			f.step(DT)
			k.step(DT, f, pilot, [2, 2, 2])
			for e: Array in k.events:
				died = died or e[0] == "lost"
				if e[0] == "arrive":
					locks += 1
			k.events.clear()
		var wins: bool = k.fight.decided == 2
		won += 1 if wins else 0
		lost += 1 if died else 0
		time += t
		over += 1 if t >= 400.0 else 0
		for p in k.war_ships():
			if p.side == 1:
				left += p.cells
	print("swarm %d vs %s %s: defenders hold %d%%, %.0fs, ran long %d%%, locks %.1f, pilot lost %d%%" % [swarm, str(def),
		"with pilot" if pilot else "alone     ", won * 100 / runs, time / runs, over * 100 / runs, float(locks) / runs, lost * 100 / runs])
