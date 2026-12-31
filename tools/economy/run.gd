## Runs many galaxies' economies for hours of play and reports what runs short.
## Run with: godot --headless --path . -s tools/economy/run.gd -- [galaxies] [hours] [first galaxy]
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 150
	var hours := int(args[1]) if args.size() > 1 else 6
	var first := int(args[2]) if args.size() > 2 else 0   ## so several can run at once
	var short: Array = []       ## per good: the share of demand unmet in each galaxy
	var full: Array = []        ## per good: how full the shelves ended, against what they keep
	var bare: Array = []        ## per good: the share of the shelves that need it left empty
	for good in Industry.COUNT:
		short.append([])
		full.append([])
		bare.append([])
	var wars := 0.0
	var ships := 0.0
	var stolen := 0.0
	var lost := 0.0
	var waiting := 0.0
	for n in runs:
		var atlas := Atlas.new(first + n + 1)
		var history := History.new(atlas)
		history.begin(0.0)
		var market := Market.new(atlas)
		market.history = history
		for minute in hours * 60:
			history.advance(minute * 60.0)
			market.step(60.0)
		for f in history.sim.factions:
			wars += f.wars.size() / 2.0
		ships += market.ships.size()
		stolen += market.stolen
		lost += market.lost
		waiting += market.builds.size()
		for good in Industry.COUNT:
			var asked := market.used[good] + market.unmet[good]
			short[good].append(market.unmet[good] / maxf(asked, 1.0))
			var have := 0.0
			var want := 0.0
			var needing := 0
			var empty := 0
			for sys: Market.Sys in market.systems.values():
				for p in sys.places:
					have += p.stock[good]
					want += p.want[good]
					if p.use[good] > 0.0:
						needing += 1
						empty += int(p.stock[good] < 1.0)
			full[good].append(have / want)
			bare[good].append(empty / maxf(needing, 1.0))
	print("%d galaxies, %d hours, %.1f wars going at the end" % [runs, hours, wars / runs])
	print("%d civilian ships, %d lost along the way" % [roundi(ships / runs), roundi(lost / runs)])
	print("%d crates taken by raiders" % roundi(stolen / runs))
	print("%.1f ships on order at the end" % (waiting / runs))
	for good in Industry.COUNT:
		print("%-12s unmet %s   shelves full %s   empty %s" % [Economy.GOODS[good][0],
			_spread(short[good]), _spread(full[good]), _spread(bare[good])])
	quit()


## Middle value and the worst tenth at each end, in percent.
func _spread(list: Array) -> String:
	list.sort()
	return "%3d%% (%d-%d)" % [roundi(list[list.size() / 2] * 100.0), roundi(list[list.size() / 10] * 100.0),
		roundi(list[list.size() * 9 / 10] * 100.0)]
