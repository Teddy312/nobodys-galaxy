## Balance of a war skirmish: a simple pilot flies at whatever is targeted and fires.
## Run with: godot --headless --path . -s tools/war/run.gd
extends SceneTree

const DT := 1.0 / 60.0


func _initialize() -> void:
	for side in [1, 2]:
		for level in [0, 2]:
			_fight(150, side, level)
	quit()


func _fight(runs: int, side: int, level: int) -> void:
	var won := 0
	var lost := 0
	var hull := 0.0
	var time := 0.0
	var friends := 0.0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = i + 1
		var k := Combat.new(i + 1)
		k.gun_power = Economy.GUN_POWER[level]
		k.shield_power = Economy.SHIELD_POWER[level]
		var f := Flight.new()
		f.throttle = 0.5
		k.open_battle(Vector3(0, 0, -600), Vector3.RIGHT, [1, 2])
		k.join(side)
		var t := 0.0
		var wobble := Vector2.ZERO
		while t < 480.0:
			t += DT
			if k.target == null and not k.pirates.is_empty():
				k.target = k.pirates[0]
			if k.target != null:
				if rng.randf() < 0.06:
					wobble = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
				_aim(f, Combat.lead(f.position, k.target.position, k.target.velocity, Combat.SHOT_SPEED), wobble)
				if rng.randf() < 0.004:
					k.launch(f)
			f.step(DT)
			k.step(DT, f, k.target != null and f.forward().angle_to(k.target.position - f.position) < 0.2, [2, 2, 2])
			k.events.clear()
			if k.lost > 0.0:
				lost += 1
				break
			if k.won:
				won += 1
				hull += k.hull
				friends += k.allies.size()
				time += t
				break
	print("side %d, upgrades %d: won %d%%, shot down %d%%, hull left %d, friends left %.1f, %.0fs" % [side, level,
		roundi(won * 100.0 / runs), roundi(lost * 100.0 / runs), roundi(hull / maxi(won, 1)), friends / maxi(won, 1), time / maxi(won, 1)])


func _aim(f: Flight, at: Vector3, wobble: Vector2) -> void:
	var local := f.basis.inverse() * (at - f.position).normalized()
	var stick := Vector2(local.x, local.y) * 1.6 + wobble
	if local.z > 0.0:
		stick = Vector2(signf(local.x), local.y)
	f.stick = stick.limit_length(1.0)

