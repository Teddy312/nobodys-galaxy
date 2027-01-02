## godot --headless --path . -s tools/war/hives.gd -- [runs] [hours]
## How the Tharn spread with no pilot in the galaxy: hives standing hour by hour,
## how many strikes took a system, and how many hives the powers burned out.
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 150
	var hours := int(args[1]) if args.size() > 1 else 12
	var standing: Array = []
	standing.resize(hours)
	standing.fill(0.0)
	var totals := {"strike": 0, "fell": 0, "held": 0, "burned": 0, "consumed": 0}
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
				standing[int(clock) / 3600 - 1] += history.tharn.hives.size()
	print("%d runs of %d hours of play" % [runs, hours])
	for i in hours:
		print("  after %2d h: %.1f hives" % [i + 1, standing[i] / runs])
	for key: String in totals:
		print("  %s per run: %.1f" % [key, totals[key] / float(runs)])
	quit()
