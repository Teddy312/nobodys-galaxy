## How long each station type takes to build in the game, and what it costs to draw.
##   godot --headless --path . -s tools/station_types/ports.gd
extends SceneTree


func _initialize() -> void:
	for f in 5:
		var line: String = Designs.FACTIONS[f]
		for type: String in Port.TYPES:
			var t0 := Time.get_ticks_msec()
			var port := Port.typed(f, type)
			var t1 := Time.get_ticks_msec()
			port.ready_solid()
			var tris := 0
			var draws := 0
			for c in port.node().find_children("*", "GeometryInstance3D", true, false):
				draws += 1
				if c is MeshInstance3D:
					tris += (c.mesh as ArrayMesh).surface_get_array_len(0) / 3
			line += "  %s %d+%dms %dk %d draws %dm" % [type.left(5), t1 - t0, Time.get_ticks_msec() - t1, tris / 1000, draws, port.bounds.get_longest_axis_size()]
		print(line)
	quit()
