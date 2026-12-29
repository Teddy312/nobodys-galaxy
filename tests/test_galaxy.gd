## Run with: godot --headless --path . -s tests/test_galaxy.gd
extends SceneTree

var _failed := 0


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	var a := GalaxySim.new(42)
	check(a.map.stars.size() == GalaxyMap.SYSTEMS, "the galaxy has all its systems")
	check(a.map.stars[0].name == "Sol" and a.factions[0].capital == 0, "the Mandate starts at Sol")
	var even := true
	for f in a.factions:
		even = even and a.map.owned_by(f.id).size() == GalaxySim.BUBBLE / 5
	check(even, "the five start the same size")

	var b := GalaxySim.new(42)
	a.run(60)
	b.run(60)
	check(str(a.events) == str(b.events), "the same seed gives the same history")
	var c := GalaxySim.new(43)
	c.run(60)
	check(str(a.events) != str(c.events), "another seed gives another history")

	var sound := true
	for s in a.map.stars:
		sound = sound and (s.owner < 0 or a.factions[s.owner].alive) and s.pop >= 0.0
	for f in a.factions:
		sound = sound and f.ships >= -0.01 and f.away >= -0.01 and f.money >= 0.0
	check(sound, "after 60 years no system or faction is in an impossible state")
	var at_sea := {}
	for fleet in a.fleets:
		at_sea[fleet.faction] = at_sea.get(fleet.faction, 0.0) + fleet.ships
	var counted := true
	for f in a.factions:
		if f.alive:
			counted = counted and absf(f.away - at_sea.get(f.id, 0.0)) < 0.5
	check(counted, "every ship away from home is in a fleet")

	# The Tharn only wake if somebody comes near them.
	var quiet := GalaxySim.new(42)
	quiet.nest = Vector2(10000, 0)
	quiet.run(100)
	check(quiet.tharn_woken == 0, "the Tharn never wake on their own")

	var d := GalaxySim.new(42)
	d._wake(d.factions[0], d.map.stars[GalaxyMap.SYSTEMS - 1])
	d.run(1)
	check(d.tharn_woken >= 1 and d.map.stars[GalaxyMap.SYSTEMS - 1].consumed, "once woken they consume")

	print("%d failed" % _failed)
	quit(1 if _failed > 0 else 0)
