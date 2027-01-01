## How sieges go when nobody takes part: how long they last, who wins, how much
## fighting there is and what it costs the navies.
## Run with: godot --headless --path . -s tools/war/siege.gd [-- runs]
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if not args.is_empty() else 150
	var times: Array = []
	var taken := 0
	var fights := {}
	var lost := [0.0, 0.0]
	var quiet := 0.0
	var total := 0.0
	for i in runs:
		var atlas := Atlas.new(100 + i / 10)
		var history := History.new(atlas)
		var at := atlas.home()
		var holder := atlas.holder(at)
		history.stage_war(at, 0.0)
		var front: Dictionary = history.fronts(0.0).filter(func(f: Dictionary) -> bool: return f.star == at)[0]
		var zone := WarZone.new(history, i + 1)
		var before := [_strength(history.navy(front.att)), _strength(history.navy(holder))]
		var events := zone.update(at, front, holder, -1, ["kestrel", "picket"], ["gate:1", "gate:2"])
		var t := 0.0
		while not zone.here().is_empty() and t < 3600.0:
			t += 1.0
			events.append_array(zone.step(1.0))
			if zone.actions().is_empty():
				quiet += 1.0
		for e: Dictionary in events:
			if e.what == "start":
				fights[e.action.kind] = fights.get(e.action.kind, 0) + 1
			elif e.what == "decided" and e.taken:
				taken += 1
		times.append(t)
		total += t
		lost[0] += 1.0 - _strength(history.navy(front.att)) / maxf(before[0], 1.0)
		lost[1] += 1.0 - _strength(history.navy(holder)) / maxf(before[1], 1.0)
	times.sort()
	print("%d sieges: system falls %d%%" % [runs, roundi(taken * 100.0 / runs)])
	print("length in minutes: shortest %.0f, tenth %.0f, middle %.0f, ninth tenth %.0f, longest %.0f" % [
		times[0] / 60.0, times[runs / 10] / 60.0, times[runs / 2] / 60.0, times[runs * 9 / 10] / 60.0, times[-1] / 60.0])
	var line := []
	for kind: String in fights:
		line.append("%.1f %s" % [fights[kind] / float(runs), kind])
	print("fights a siege: ", ", ".join(line))
	print("navy lost: attackers %d%%, defenders %d%%; no fighting %d%% of the time" % [
		roundi(lost[0] * 100.0 / runs), roundi(lost[1] * 100.0 / runs), roundi(quiet * 100.0 / total)])
	quit()


func _strength(force: Array) -> float:
	return force[0] + 3.0 * force[1] + 9.0 * force[2]
