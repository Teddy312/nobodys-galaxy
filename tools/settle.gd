## Runs many galaxies with settlers, without the market, and reports how far they spread.
## Run with: godot --headless --path . -s tools/settle.gd -- [galaxies] [months]
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 150
	var months := int(args[1]) if args.size() > 1 else 24
	for settles: bool in [false, true]:
		var new_systems: Array = []
		var powers: Array = []
		var top: Array = []
		for n in runs:
			var sim := GalaxySim.new(n + 1)
			sim.expands = false
			sim.settles = settles
			sim.months_per_turn = 1.0 / History.TURNS
			sim.nest = Vector2(1.0e6, 0)
			for t in months * History.TURNS:
				sim.step()
				sim.events.clear()
			new_systems.append(sim.map.stars.filter(func(s: GalaxyMap.Star) -> bool: return s.owner >= 0).size() - GalaxySim.BUBBLE)
			powers.append(sim.standings().size())
			top.append(roundi(sim.top_share() * 100.0))
		for list: Array in [new_systems, powers, top]:
			list.sort()
		print("settlers %s, %d galaxies, %d months: new systems %d (%d-%d), powers %d (%d-%d), biggest holds %d%% (%d-%d)" % [
			"on " if settles else "off", runs, months,
			new_systems[runs / 2], new_systems[runs / 10], new_systems[runs * 9 / 10],
			powers[runs / 2], powers[runs / 10], powers[runs * 9 / 10],
			top[runs / 2], top[runs / 10], top[runs * 9 / 10]])
	quit()
