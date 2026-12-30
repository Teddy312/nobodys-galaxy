## Runs many galaxies and reports how they went.
##
##   godot --headless --path . -s tools/galaxy/run.gd -- --from=1 --count=500
##   godot --headless --path . -s tools/galaxy/run.gd -- --story=1234
##
## --years=N changes how long each galaxy runs (default 100).
extends SceneTree

const EARLY := 30          ## "early" means before this year
const WINS_ALL := 0.60     ## share of settled systems that counts as winning


func _initialize() -> void:
	var args := {from = 1000, count = 200, years = 100, story = -1, save = "", merge = "", closed = 0}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and args.has(kv[0]):
			args[kv[0]] = kv[1] if kv[0] in ["save", "merge"] else int(kv[1])
	if args.story >= 0:
		story(args.story, args.years)
	elif args.merge != "":
		# Join what several runs saved, to use more than one processor core.
		var rows: Array = []
		for path: String in args.merge.split(","):
			rows.append_array(FileAccess.open(path, FileAccess.READ).get_var())
		summarise(rows, args.years)
	else:
		var rows: Array = []
		for i in args.count:
			rows.append(measure(args.from + i, args.years, args.closed == 1))
		if args.save != "":
			FileAccess.open(args.save, FileAccess.WRITE).store_var(rows)
		else:
			summarise(rows, args.years)
	quit()


## --closed=1 runs them as the game does: no new systems and no Tharn.
func measure(seed_value: int, years: int, closed := false) -> Dictionary:
	var sim := GalaxySim.new(seed_value)
	sim.expands = not closed
	var r := {seed = seed_value, share = {}, early_winner = -1, quiet = 0,
		first_wake = -1, leaders = 0}
	var leader := -1
	var last_change := 0
	var seen := 0
	for y in range(1, years + 1):
		for m in 12:
			sim.step()
		var share := sim.top_share()
		if y in [10, 25, 50, 75, 100]:
			r.share[y] = share
		if share > WINS_ALL and y < EARLY and r.early_winner < 0 and not sim.tharn_awake:
			r.early_winner = y
		if sim.changed_hands != seen:
			seen = sim.changed_hands
			last_change = y
		r.quiet = maxi(r.quiet, y - last_change)
		var table := sim.standings()
		if not table.is_empty() and table[0][0].id != leader:
			if leader >= 0:
				r.leaders += 1
			leader = table[0][0].id
	var table := sim.standings()
	r.top_share = sim.top_share()
	r.winner = "nobody" if table.is_empty() else (
			Faction.NAMES[table[0][0].culture] + (" breakaway" if table[0][0].id >= 5 else ""))
	var five := 0
	for i in 5:
		five += int(sim.factions[i].alive)
	r.survivors = five
	r.powers = table.size()
	r.splits = sim.events.filter(func(e: Dictionary) -> bool: return e.kind == "split").size()
	r.wars = sim.events.filter(func(e: Dictionary) -> bool: return e.kind == "war").size()
	var wakes := sim.events.filter(func(e: Dictionary) -> bool: return e.kind == "tharn")
	r.first_wake = -1 if wakes.is_empty() else wakes[0].month / 12
	r.tharn_won = sim.tharn_won
	r.tharn_ended = sim.events.any(func(e: Dictionary) -> bool: return e.kind == "tharn_ended")
	r.changed = sim.changed_hands
	r.alive_five = []
	for i in 5:
		r.alive_five.append(sim.factions[i].alive)
	return r


func pct(n: int, total: int) -> String:
	return "%d (%.1f%%)" % [n, 100.0 * n / total]


func median(values: Array) -> float:
	values.sort()
	return 0.0 if values.is_empty() else float(values[values.size() / 2])


func summarise(rows: Array, years: int) -> void:
	var count := rows.size()
	var seeds := rows.map(func(r: Dictionary) -> int: return r.seed)
	print("%d galaxies, seeds %d to %d, %d years each" % [count, seeds.min(), seeds.max(), years])
	var n := func(f: Callable) -> String: return pct(rows.filter(f).size(), count)
	print("one power over %d%% before year %d:   %s" % [WINS_ALL * 100, EARLY, n.call(func(r): return r.early_winner >= 0)])
	print("one power over %d%% at the end:       %s" % [WINS_ALL * 100, n.call(func(r): return r.top_share > WINS_ALL and not r.tharn_won)])
	print("one power holds everything at end:   %s" % n.call(func(r): return r.powers == 1))
	for y in [10, 25, 50, 75, 100]:
		if y <= years:
			print("median biggest share, year %3d:      %.0f%%" % [y, 100 * median(rows.map(func(r): return r.share[y]))])
	print("lead changed at least once:          %s" % n.call(func(r): return r.leaders > 0))
	print("median splits / wars / changes:      %d / %d / %d" % [median(rows.map(func(r): return r.splits)),
		median(rows.map(func(r): return r.wars)), median(rows.map(func(r): return r.changed))])
	print("10+ years with nothing changing:     %s" % n.call(func(r): return r.quiet >= 10))
	print("all five original factions survive:  %s" % n.call(func(r): return r.survivors == 5))
	for i in 5:
		print("  %-18s gone by the end:   %s" % [Faction.NAMES[i], n.call(func(r): return not r.alive_five[i])])
	print("Tharn woken:                         %s" % n.call(func(r): return r.first_wake >= 0))
	print("Tharn woken before year %d:          %s" % [EARLY, n.call(func(r): return r.first_wake >= 0 and r.first_wake < EARLY)])
	print("Tharn win:                           %s" % n.call(func(r): return r.tharn_won))
	print("Tharn ended for good:                %s" % n.call(func(r): return r.tharn_ended))
	print("biggest power at the end, by culture (breakaways count for their parent):")
	for name: String in Faction.NAMES:
		print("  %-28s %s" % [name, n.call(func(r): return r.winner.trim_suffix(" breakaway") == name)])
	print("biggest power at the end:")
	var winners := {}
	for r in rows:
		winners[r.winner] = winners.get(r.winner, 0) + 1
	var keys := winners.keys()
	keys.sort_custom(func(a, b): return winners[a] > winners[b])
	for k in keys:
		print("  %-28s %s" % [k, pct(winners[k], count)])


func story(seed_value: int, years: int) -> void:
	var sim := GalaxySim.new(seed_value)
	sim.run(years)
	print("Galaxy %d" % seed_value)
	for e in sim.events:
		if e.weight >= 2:
			print("year %3d  [%d] %s" % [e.month / 12 + 1, e.weight, e.text])
	print("At the end of year %d:" % years)
	for row in sim.standings():
		print("  %-24s %d system%s" % [row[0].name, row[1], "" if row[1] == 1 else "s"])
