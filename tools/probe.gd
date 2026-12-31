extends SceneTree
func _initialize() -> void:
	for seed in [1, 2]:
		var atlas := Atlas.new(seed)
		Economy.PORTS = atlas.ports(atlas.home()).map(func(p: Dictionary) -> String: return p.id)
		var e := Economy.new(seed)
		e.settle_in(atlas.home())
		e.join(Market.new(atlas))
		e.open_ports()
		e.post_boards({})
		var t := 0.0
		for mark in [0, 5, 15, 30, 60]:
			while t < mark * 60.0:
				t += 5.0
				e.tick(5.0)
			for p in Economy.PORTS:
				var n := {}
				var line := ""
				for j: Economy.Job in e.boards[p]:
					if j.kind != "":
						n[j.kind] = n.get(j.kind, 0) + 1
					if j.courier():
						line += " %s:%dx%d=%d@%s/%d" % [j.kind, j.size, j.good, j.pay, j.to, j.gates]
				print("t=%d %s %s %s" % [mark, p, n, line])
	quit()
