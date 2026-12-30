## How much of the galaxy the jump drive opens up, over many galaxies.
##
##   godot --headless --path . -s tools/jumps/run.gd -- --from=1000 --count=500
##
## --tank=N and --jump=N try other sizes in light years.
extends SceneTree


func _initialize() -> void:
	var args := {from = 1000, count = 200, tank = Economy.TANK, jump = Atlas.JUMP_MAX}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and args.has(kv[0]):
			args[kv[0]] = float(kv[1])
	var reached := 0.0
	var returned := 0.0
	var worst := 1.0
	var traps := 0.0
	for i in int(args.count):
		var atlas := Atlas.new(int(args.from) + i)
		var out := _flood(atlas, atlas.home(), args.tank, args.jump)
		var share := out.size() / float(atlas.stars.size())
		reached += share
		worst = minf(worst, share)
		# From each place got to, is there still a way to somewhere with fuel?
		var stuck := 0
		for id: int in out:
			if not _fills(atlas, id) and not _gets_out(atlas, id, out[id], args.jump):
				stuck += 1
		traps += stuck / maxf(out.size(), 1.0)
		returned += (out.size() - stuck) / float(atlas.stars.size())
	var n: float = args.count
	print("%d galaxies, tank %d ly, jump %d ly" % [int(n), roundi(args.tank), roundi(args.jump)])
	print("stars you can get to:                %.1f%% (worst galaxy %.1f%%)" % [reached / n * 100.0, worst * 100.0])
	print("and get fuel again afterwards:       %.1f%%" % (returned / n * 100.0))
	print("arrivals that would need the tug:    %.1f%%" % (traps / n * 100.0))
	quit()


func _fills(atlas: Atlas, id: int) -> bool:
	return atlas.settled(id) or atlas.scoopable(id)


## Every star you can get to, with the most fuel you can arrive with.
func _flood(atlas: Atlas, start: int, tank: float, jump: float) -> Dictionary:
	var best := {start: tank}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		var have: float = tank if _fills(atlas, at) else best[at]
		var linked: Array = atlas.gates(at)
		for star in atlas.stars:
			var ly := 0.0 if linked.has(star.id) else atlas.distance(at, star.id)
			if ly > minf(jump, have) or star.id == at:
				continue
			if have - ly > best.get(star.id, -1.0):
				best[star.id] = have - ly
				todo.append(star.id)
	return best


func _gets_out(atlas: Atlas, start: int, fuel: float, jump: float) -> bool:
	var best := {start: fuel}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for star in atlas.stars:
			var ly := atlas.distance(at, star.id)
			if star.id == at or ly > minf(jump, best[at]):
				continue
			if _fills(atlas, star.id):
				return true
			if best[at] - ly > best.get(star.id, -1.0):
				best[star.id] = best[at] - ly
				todo.append(star.id)
	return false
