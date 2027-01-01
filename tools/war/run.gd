## Balance of a war battle: a simple pilot goes for whatever is nearest and fires,
## or nobody takes part at all.
## Run with: godot --headless --path . -s tools/war/run.gd [-- runs [clever]]
## "clever" keeps the pilot away from enemy big ships.
extends SceneTree

const DT := 1.0 / 30.0
var clever := false
## [attackers, defenders] as [corvettes, frigates, capital ships].
const SIZES := [[[12, 3, 2], [12, 3, 2]], [[6, 1, 0], [6, 1, 0]], [[45, 14, 9], [45, 14, 9]]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if not args.is_empty() else 150
	clever = args.size() > 1
	for size: Array in SIZES:
		for side in [0, 1, 2]:
			# The huge battle is slow to run; a few are enough to see that it ends.
			_fight(runs if size[0][0] < 20 else maxi(runs / 30, 3), side, size)
	quit()


func _fight(runs: int, side: int, size: Array) -> void:
	var won := 0
	var lost := 0
	var attacker := 0
	var time := 0.0
	var over := 0.0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		var f := Flight.new()
		f.throttle = 0.5
		k.open_battle(Vector3(0, 0, -900), Vector3.RIGHT, [1, 2], size)
		if side > 0:
			k.join(side)
		var t := 0.0
		var wobble := Vector2.ZERO
		var decided := 0.0
		while t < 700.0 and k.battle:
			t += DT
			if side > 0:
				# Fighters first, the nearest; the big ones when there are none.
				if k.target == null or (k.target.size > 0 and rng.randf() < 0.02):
					var small: Array[Combat.Pirate] = k.pirates.filter(func(p: Combat.Pirate) -> bool: return p.size == 0)
					k.target = Combat.nearest_of(small if not small.is_empty() else k.pirates, f.position)
				if k.target != null:
					if rng.randf() < 0.12:
						wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
					var spot := k.aim_point(k.target, f.position)
					f.throttle = 0.5 if f.position.distance_to(spot) > 200.0 else 0.2
					var at := Combat.lead(f.position, spot, k.target.velocity, Combat.SHOT_SPEED)
					# A sensible pilot keeps out from under the big ships' turrets.
					if clever:
						for p: Combat.Pirate in k.pirates:
							if p.size > 0 and f.position.distance_to(p.position) < Battle.FLAK_REACH + 60.0:
								at = f.position * 2.0 - p.position
								f.throttle = 1.0
					_aim(f, at, wobble)
					if rng.randf() < 0.008:
						k.launch(f)
			f.step(DT)
			var out := k.hull_bounce(f.position)
			if out != Vector3.ZERO:
				f.position = out
			k.step(DT, f, k.target != null and f.forward().angle_to(k.aim_point(k.target, f.position) - f.position) < 0.2, [2, 2, 2])
			k.events.clear()
			if decided == 0.0 and k.fight.decided != 0:
				decided = t
				attacker += 1 if k.fight.decided == 1 else 0
				if k.fight.decided == side:
					won += 1
			if k.lost > 0.0:
				lost += 1
				break
		time += decided
		over += t
	print("%d v %d ships, %s: attackers win %d%%, you win %d%%, shot down %d%%, decided at %.0fs, empty at %.0fs" % [
		size[0][0] + size[0][1] + size[0][2], size[1][0] + size[1][1] + size[1][2], ["watched only", "you attack", "you defend"][side],
		roundi(attacker * 100.0 / runs), roundi(won * 100.0 / runs), roundi(lost * 100.0 / runs), time / runs, over / runs])


func _aim(f: Flight, at: Vector3, wobble: Vector2) -> void:
	var local := f.basis.inverse() * (at - f.position).normalized()
	var stick := Vector2(local.x, local.y) * 1.6 + wobble
	if local.z > 0.0:
		stick = Vector2(signf(local.x), local.y)
	f.stick = stick.limit_length(1.0)
