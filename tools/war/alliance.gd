## godot --headless --path . -s tools/war/alliance.gd -- [runs] [hours]
## The Tharn and the alliance with no pilot in the galaxy: hives standing hour by hour,
## and how far the factions have come together.
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 150
	var hours := int(args[1]) if args.size() > 1 else 12
	var hives: Array = []
	var joint: Array = []
	var members: Array = []
	for list: Array in [hives, joint, members]:
		list.resize(hours)
		list.fill(0.0)
	var totals := {"fell": 0, "held": 0, "burned": 0}
	for run in runs:
		var history := History.new(Atlas.new(1000 + run, 7))
		history.sim.post_ships(history.sim.factions[0])
		var clock := 0.0
		history.begin(clock)
		history.tharn.wake(clock, "AWAKE", history.atlas.home())
		while clock < hours * 3600.0:
			clock += 60.0
			history.advance(clock)
			for e: Dictionary in history.tharn.step(clock):
				if totals.has(e.what):
					totals[e.what] += 1
			if int(clock) % 3600 == 0:
				var h := int(clock) / 3600 - 1
				hives[h] += history.tharn.hives.size()
				joint[h] += 1.0 if history.tharn.alliance.stage == Alliance.JOINT else 0.0
				members[h] += history.tharn.alliance.members.size()
	print("%d runs of %d hours of play" % [runs, hours])
	for i in hours:
		print("  after %2d h: %.1f hives, %.1f members, joint in %d%%" % [i + 1, hives[i] / runs, members[i] / runs, roundi(joint[i] * 100.0 / runs)])
	for key: String in totals:
		print("  %s per run: %.1f" % [key, totals[key] / float(runs)])
	quit()
