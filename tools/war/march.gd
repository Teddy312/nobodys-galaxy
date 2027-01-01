## How often systems change hands with fleets that have to travel, against the old
## month-by-month sim. Run with: godot --headless --path . -s tools/war/march.gd [-- turns games]
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var turns := int(args[0]) if args.size() > 0 else 240
	var games := int(args[1]) if args.size() > 1 else 5
	for marching: bool in [false, true]:
		var taken := 0.0
		var ships := 0.0
		var wars := 0.0
		for game in games:
			var atlas := Atlas.new(100 + game)
			var history := History.new(atlas)
			history._rng.seed = game
			history.campaign._rng.seed = game
			if not marching:
				history.sim.marches = false
			history.begin(0.0)
			var clock := 0.0
			for i in turns * 30:
				clock += history.turn_length() / 30.0
				history.advance(clock)
			taken += history.sim.changed_hands
			for f in history.sim.factions:
				ships += f.strength()
				wars += f.wars.size()
		print("%s: %.1f systems changed hands, %.0f strength left, %.1f wars at the end (per game, %d turns)"
			% ["fleets march" if marching else "as before", taken / games, ships / games, wars / games / 2.0, turns])
	quit()
