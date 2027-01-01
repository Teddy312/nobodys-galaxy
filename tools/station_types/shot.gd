extends SceneTree
var main: Node

func _initialize() -> void:
	_go.call_deferred()

func wait(f := 8) -> void:
	for i in f:
		await process_frame

func snap(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shots3/%s.png" % name)
	RenderingServer.render_loop_enabled = false

func _go() -> void:
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://shot3.cfg"
	root.add_child(main)
	await wait(2)
	main.restart()
	await wait(20)
	var out := []
	for p: Dictionary in main.atlas.ports(main.economy.system):
		var place: Market.Place = main.economy.market.place(main.economy.system, p.id)
		var type: String = main._type_of(main.economy.system, p)
		print(p.id, " ", p.name, " ", type, " ", [] if place == null else place.works)
		if type != "" or p.id == "kestrel2":
			out.append([p.id, type if type != "" else "plain"])
	for row: Array in out:
		main.dock(row[0])
		await wait(30)
		await snap("%s-in" % row[1])
		main.docked = false
		main.hangar.close()
		main.docking.phase = Docking.Phase.FREE
		main.docking.inside = false
		main.docking.cleared = false
		var at: Vector3 = main.docking.system.local(row[0])
		var far := 3800.0 if row[1] == "shipyard" else 1800.0
		main.flight.position = at + (((main.docking.system.local("sun") - at).normalized() + Vector3(0.5, 0.35, -0.4)).normalized()) * far
		var mid: Vector3 = main.docking.system.places[row[0]]["design"].bounds.get_center()
		main.flight.position += mid
		main.flight.basis = Basis.looking_at(at + mid - main.flight.position)
		main.flight.throttle = 0.0
		main.flight.velocity = Vector3.ZERO
		await wait(30)
		await snap("%s-out" % row[1])
	quit()
