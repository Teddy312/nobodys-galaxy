class_name Main
extends Node

## The 3D view is drawn small and scaled up, for chunky late-90s pixels.
const RETRO_WIDTH := 360   ## the same pixel size as the cockpit picture
## Pirates wait somewhere along this share of the way between the two places.
const AMBUSH_NEAR := 0.15
const AMBUSH_FAR := 0.75
const AMBUSH_CLEAR := 8000.0   ## but never this close to a station

var flight := Flight.new()
var tuning := Tuning.new()
var space := Space.new()
var combat := Combat.new()
var combat_view := CombatView.new()
var controls := Controls.new()
var docking := Docking.new()
var hangar := StationMenu.new()
var sound := Sound.new()
var cruise := Cruise.new()
var docked := false
var economy: Economy
var save_path := Economy.SAVE_PATH
var rng := RandomNumberGenerator.new()
var _ambush_due := false       ## this trip has not been looked over by pirates yet
var _ambush_at := AMBUSH_NEAR  ## how far along they are waiting
var _towing := false
## Pirates keep their distance from the two places.
const PATROLLED := {"kestrel": 3000.0, "picket": 1500.0, "gate": 1500.0}
const GATE_GUARD := 2             ## guard boats at each gate of a held system
const ALONG_REACH := 9000.0      ## as near a travelling fleet as counts as flying with it
const GATE_CATCH := 70.0         ## fly this close to the middle of the ring to go through
const SCOOP_RATE := 4.0          ## light years of fuel a second
const CHARGE_TIME := 10.0   ## seconds the jump drive takes to spool up
const JUMP_TIME := 6.0           ## seconds in the tunnel
const PATROL_REACH := 3500.0     ## Kestrel's patrol does not go further than this to fetch you
const PATROL_AFTER := 6.0        ## seconds from the crime to the patrol's arrival
const PATROL_AGAIN := 30.0       ## and before another one, if you shoot them down
const ANSWER_TIME := 10.0        ## how long they wait for you to pay

const GUARD_OUT := 700.0              ## how far outside the station the guard goes round
const GUARD_UP := 350.0               ## and how far over the top of it
const SCAN_TIME := 6.0           ## seconds of holding your nose on a world
const SCAN_REACH := 1.25         ## how much further than cruise stops you a scan still works
const SCAN_AIM := 0.8            ## radians the nose may wander off it
const SEARCH_REACH := 150.0      ## metres from a site to search it
const SEARCH_SPEED := 45.0       ## and no faster than this
const SEARCH_TIME := 5.0
const POD_REACH := 130.0
const MEET := 2000.0             ## this close, a hauler in trouble becomes real
const LEFT_BEHIND := 3500.0
const OWN_KILL := 0.3             ## this much of its hull from you, and a kill is yours
const WAR_MEET := 2800.0          ## this close to a fight, its ships are there

var meeting: Trade.Hauler        ## the hauler the player has come to
var front := {}                  ## the war fleets in this system, as History tells them
var fighting_for := {}           ## the fight you are in the middle of
var war_zone: WarZone            ## the war going on all over this system
var _fleet_sites := {}           ## site name -> true: travelling fleets in this system
var _seen_fleets := {}           ## fleet number -> true: those already told of here
var _hunt_wait := 8.0            ## seconds until the hunters show up
var _main_fight := -1            ## the one of its fights the sites call "front"
var _war_sites := {}             ## site name -> which fight it is
var _war_grace := 0.0            ## after losing a ship, time to get clear
var _shelling := 0.0             ## until the next shell is felt in the hangar
var _war_wait := 0.0
var _battle_beyond := Vector3.ZERO  ## towards a war front one jump away
var atlas: Atlas
var history: History
var _holder := -1              ## who held this system when last looked
var sky_time := 0.0              ## where the calendar has got to, for the orbits
var sky_rate := 1.0              ## the debug menu can run the sky fast
var debug: DebugMenu             ## null when the build leaves it out
var today: Callable = StarSystem.calendar  ## tests give a day that stands still
var star_map := StarMap.new()
var place_list := PlaceList.new()
var system_map := SystemMap.new()
var job_list := JobList.new()
var company_list := CompanyList.new()
var _port_wait := 0.0
var port_real := true            ## tests of the station alone turn the market's ships off
var bustle := Bustle.new()       ## the traffic of the system, out where you fly
var posted: Array = []           ## the navy's corvettes on watch in this system
var _surfaces := {}           ## world -> its land, for the system you are in
var jumping := 0.0               ## seconds left in the gate tunnel
var charging := 0.0              ## seconds left before the jump drive fires
var _scan := 0.0                 ## how much of a black hole's readings are in
var scanning := 0.0              ## seconds left of a system scan
var _study := 0.0                ## how much of a close scan of a world is in
var hop := Hop.new()             ## a long way across a world, under way
var _survey := 0.0               ## how much of a world has been read for sites
var _search := 0.0               ## and how much of a site has been searched
var jump_to := -1
const DEAD_STAR_ROOM := 3.0e8   ## a jump ends at least this far from a sun's middle
var _by_gate := true             ## how the jump under way is made
var _cruise_on := false          ## super cruise carries on out of the far gate
var _cruise_steering := false    ## and whether the autopilot had the ship
var patrol_due := -1.0
var answer_left := 0.0

var _view := SubViewport.new()
var _screen := TextureRect.new()


func _ready() -> void:
	combat.grand_entry = false
	add_child(sound)
	tuning.apply(flight)
	_volumes()
	controls.sound = sound
	hangar.sound = sound
	space.docking = docking
	_view.add_child(space)
	space.add_child(combat_view)
	add_child(_view)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var layer := CanvasLayer.new()
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(back)
	_screen.texture = _view.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_screen)

	var glare := Glare.new()
	glare.space = space
	glare.view = _view
	glare.screen = _screen
	glare.covered = map_covers
	layer.add_child(glare)

	controls.flight = flight
	controls.tuning = tuning
	controls.space = space
	controls.combat = combat
	controls.docking = docking
	controls.cruise = cruise
	controls.settle = settle
	controls.can_scan_system = can_scan_system
	controls.scan_system = scan_system
	controls.to_study = to_study
	controls.sides = war_sides
	controls.join = war_join
	controls.answer_left = func() -> float: return answer_left
	space.cruise = cruise
	cruise.system = docking.system
	layer.add_child(controls)
	var sunlight := SunLight.new()
	sunlight.controls = controls
	sunlight.set_anchors_preset(Control.PRESET_FULL_RECT)
	glare.light = sunlight
	layer.add_child(sunlight)
	hangar.combat = combat
	hangar.docking = docking
	hangar.launch_pressed.connect(launch)
	hangar.restart_pressed.connect(restart)
	hangar.changed.connect(save)
	hangar.board = board_ship
	hangar.ship_gps_asked.connect(set_gps)
	hangar.accepted.connect(func(job: Economy.Job) -> void:
		_place_pods()
		set_job_gps(job))
	hangar.side_name = side_name
	hangar.gps_asked.connect(set_job_gps)
	hangar.build_asked.connect(company_list.start_placing)
	hangar.modules_asked.connect(company_list.show_modules)
	hangar.orders_asked.connect(company_list.show_orders)
	hangar.star_asked.connect(func(id: int) -> void:
		star_map.open(economy.system, economy.course)
		star_map.show_star(id))
	layer.add_child(hangar)
	star_map.top_row = controls.top_row
	star_map.course_set.connect(set_course)
	star_map.rescue_called.connect(rescue)
	controls.jump = start_jump.bind(false)
	star_map.opened.connect(func() -> void:
		controls.release_all()
		controls.map_open = true
		hangar.map_open = true)
	star_map.closed.connect(func() -> void:
		controls.map_open = false
		hangar.map_open = false)
	controls.open_map = func() -> void: star_map.open(economy.system, economy.course)
	layer.add_child(star_map)
	system_map.top_row = controls.top_row
	system_map.system = docking.system
	system_map.flight = flight
	system_map.cruise = cruise
	system_map.chosen.connect(set_gps)
	system_map.closed_all.connect(star_map.close)
	star_map.system_asked.connect(system_map.open)
	layer.add_child(system_map)
	place_list.system = docking.system
	place_list.flight = flight
	place_list.top_row = controls.top_row
	place_list.picked.connect(pick_place)
	place_list.opened.connect(func() -> void:
		controls.release_all()
		controls.map_open = true)
	place_list.closed.connect(func() -> void:
		controls.map_open = false)
	controls.pick_place = pick_place
	controls.hopping = func() -> bool: return hop.active
	controls.hop_to = hop_target
	controls.hop_button = hop_button
	controls.open_places = func() -> void: place_list.open(cruise.target if cruise.active() else economy.usual_course())
	layer.add_child(place_list)
	star_map.gps = func() -> int: return economy.gps_system()
	job_list.game = self
	job_list.top_row = controls.top_row
	job_list.picked.connect(set_job_gps)
	job_list.opened.connect(func() -> void:
		controls.release_all()
		controls.map_open = true
		hangar.map_open = true)
	job_list.closed.connect(func() -> void:
		controls.map_open = false
		hangar.map_open = false)
	layer.add_child(job_list)
	company_list.game = self
	company_list.top_row = controls.top_row
	company_list.gps_asked.connect(lead_to)
	company_list.map_asked.connect(func(id: int) -> void:
		star_map.open(economy.system, economy.course)
		star_map.show_star(id))
	star_map.star_picked.connect(company_list.star_chosen)
	star_map.closed.connect(func() -> void: company_list.reshow.call_deferred())
	company_list.opened.connect(func() -> void:
		controls.release_all()
		controls.map_open = true
		hangar.map_open = true)
	company_list.closed.connect(func() -> void:
		controls.map_open = false
		hangar.map_open = false)
	layer.add_child(company_list)
	if DebugMenu.ENABLED:
		debug = DebugMenu.new()
		debug.game = self
		layer.add_child(debug)
	rng.randomize()
	_begin(Economy.new())

	get_viewport().size_changed.connect(_layout)
	_layout()
	# A new game starts parked in the hangar; a saved one where you left it.
	if economy.wild:
		_at_sun()
	else:
		dock(economy.port)


func _begin(fresh: Economy) -> void:
	economy = fresh
	Law.OWNERS = {"kestrel": Faction.Culture.COMBINE, "picket": Faction.Culture.CLANS}
	Law.LAWGIVER = Faction.Culture.COMBINE
	Economy.PORTS = ["kestrel", "picket"]
	Economy.HUB = ""
	Economy.PORT_SHORT = {"kestrel": "KESTREL", "picket": "PICKET"}
	economy.load_save(save_path)
	if economy.galaxy_seed == 0:
		economy.galaxy_seed = randi() % 1000000 + 1
	if economy.star_seed == 0:
		economy.star_seed = Atlas.STARS
	# A galaxy that has already moved on is made afresh for another game.
	if atlas == null or atlas.seed_value != economy.galaxy_seed or atlas.star_seed != economy.star_seed \
			or atlas.sim.month > 0:
		atlas = Atlas.new(economy.galaxy_seed, economy.star_seed)
	history = History.new(atlas)
	if debug != null:
		history.month_length = debug.month_length
	if economy.history.is_empty():
		history.begin(economy.clock)
	else:
		history.unpack(economy.history, economy.clock, Time.get_unix_time_from_system())
	war_zone = WarZone.new(history)
	war_zone.zones = economy.war_zones
	if economy.system < 0:
		economy.settle_in(atlas.home())
	jumping = 0.0
	controls.jumping = 0.0
	if atlas.settled(economy.system):
		economy.last_settled = economy.system
	elif economy.last_settled < 0:
		economy.last_settled = atlas.home()
	atlas.extra = economy.outposts.duplicate(true)
	_name_places(economy.system)
	var market := Market.new(atlas)
	market.history = history
	economy.join(market)
	_name_places(economy.system)      # with what the powers have built since
	market.attach(history)
	economy.open_ports()
	# The freighters did not stop while the game was closed.
	if not economy.history.is_empty():
		var closed := Time.get_unix_time_from_system() - float(economy.history.at)
		market.away(closed)
		economy.yard.away(economy, closed)
	_find_lost_jobs()
	_dress_system()
	star_map.atlas = atlas
	star_map.history = history
	star_map.economy = economy
	system_map.atlas = atlas
	system_map.history = history
	hangar.atlas = atlas
	hangar.history = history
	system_map.economy = economy
	_show_course()
	sky_time = today.call()
	docking.system.time = sky_time
	controls.economy = economy
	hangar.economy = economy
	combat.leave()
	combat.forgive()
	combat.repair()
	patrol_due = -1.0
	combat.close_battle()
	front = {}
	fighting_for = {}
	combat.hull = economy.hull
	combat.ammo = economy.ammo
	_upgrades()
	meeting = null
	docking.system.marked = false


## Starting over: a new pilot, and the galaxy with a new history, never the last one again.
func restart() -> void:
	DirAccess.remove_absolute(save_path)
	Economy.PORTS = ["kestrel", "picket"]
	var fresh := Economy.new()
	while fresh.galaxy_seed == 0 or fresh.galaxy_seed == economy.galaxy_seed:
		fresh.galaxy_seed = randi() % 1000000 + 1
	star_map.close()
	system_map.close()
	place_list.close()
	job_list.close()
	company_list.close()
	_begin(fresh)
	combat.wave = 0
	dock("kestrel")


## A place chosen from the list: the drive and the autopilot make for it.
func pick_place(place: String) -> void:
	economy.follow = -1
	economy.picked = place
	economy.goal_system = economy.system
	economy.goal_place = place
	if cruise.active():
		cruise.target = place
	combat.say("COURSE: %s" % StarSystem.NAMES[place])
	sound.play("target")
	save()


## A place tapped on a system map. Here it is where the nose goes; in another system
## the course is set for it, and the GPS finds the place on arrival.
func set_gps(system: int, place: String) -> void:
	if system == economy.system:
		pick_place(place)
		return
	if atlas.plot(economy.system, system).is_empty():
		combat.say("OUT OF REACH")
		sound.play("deny")
		return
	set_course(system)
	economy.goal_system = system
	economy.goal_place = place
	sound.play("target")
	save()


func _forget_goal() -> void:
	economy.goal_system = -1
	economy.goal_place = ""


## The names and owners of the system, before anything is written with them.
func _name_places(id: int) -> void:
	var look := atlas.look(id)
	# Out in the wild, the law you carry is that of the last place with any.
	var owner := atlas.owner(id if atlas.settled(id) else economy.last_settled)
	Law.OWNERS = {}
	Law.LAWGIVER = owner
	Economy.PORTS = []
	Economy.HUB = ""
	Economy.PORT_NAMES = {}
	Economy.PORT_SHORT = {}
	for port: Dictionary in atlas.ports(id):
		var small := StarSystem.outpost(port.id)
		Economy.PORTS.append(port.id)
		Economy.PORT_SHORT[port.id] = port.name
		var sort := "DEN" if port.den else "ROCK" if small else "HUB" if port.hub else "STATION"
		var type := _type_of(id, port)
		if type != "":
			sort = TYPE_NAMES[type]
		if port.has("on"):
			sort = "CITY" if port.city else "CAMP"
		Economy.PORT_NAMES[port.id] = "%s %s" % [port.name, sort]
		# The outposts at home are the Clans', and so is every den.
		Law.OWNERS[port.id] = Faction.Culture.CLANS if port.den or (small and not port.has("on") and id == atlas.home()) else owner
		if port.hub:
			Economy.HUB = port.id

## Cities and camps find level land to stand on, and are built there. A world's ground
## is worked out once, with its towns pressed flat into it.
func _build_towns() -> void:
	var system := docking.system
	space.landfall.leave(flight)
	space.forget_ground()
	for land: Surface in _surfaces.values():
		for town: Dictionary in land.towns:
			town.node.queue_free()
	_surfaces = {}
	for name: String in system.places:
		if not system.on_ground(name):
			continue
		var place: Dictionary = system.places[name]
		var land := surface_of(place.parent)
		var dir := _level_spot(land, place.ground)
		place.ground = dir
		var high := maxf(land.height(dir), 2.0)
		place.distance = land.radius + high
		var port: Market.Place = economy.market.place(economy.system, name)
		var built := Town.build(place.city, Law.OWNERS.get(name, Faction.Culture.COMBINE), hash("%d town %s" % [economy.system, name]),
			{} if port == null else {"works": port.works, "damage": port.damage})
		land.towns.append({"name": name, "dir": dir, "height": high, "radius": Town.radius_of(place.city),
			"frame": Ground.frame_at(dir), "node": built.node, "boxes": built.boxes})


## The land of a world here.
func surface_of(body: String) -> Surface:
	if _surfaces.has(body):
		return _surfaces[body]
	var system := docking.system
	var world: Dictionary = system.places[body]
	var surface := Surface.new()
	var painted: Image = load("res://art/worlds/%s.png" % world.map).get_image() if world.has("map") else null
	if painted != null and painted.is_compressed():
		painted.decompress()
	surface.setup(world, space.sky.soil(), painted)
	surface.sun_way = system.turn(body).inverse() * system.offset_between("sun", body).normalized()
	_surfaces[body] = surface
	_lay_sites(body, surface)
	return surface


## What lies in the wild on a world, built into its ground.
func _lay_sites(body: String, land: Surface) -> void:
	if docking.system.hole:
		return
	var home: bool = economy.system == atlas.home() and body in ["planet", "moon"]
	for site: Dictionary in Wild.on(economy.star_seed, economy.system, body, land, home):
		var number := hash("%d %s" % [economy.system, site.name])
		var built := Wild.build(site.kind, absi(number))
		var entry := {"name": site.name, "wild": site.kind, "dir": site.dir, "height": 0.0, "radius": Wild.RADIUS,
			"frame": Ground.frame_at(site.dir), "node": built.node, "boxes": built.boxes}
		# A mountain or a canyon is a shape in the land, not a place pressed flat.
		if site.kind in ["VOLCANO", "CANYON"]:
			entry.shape = site.kind
			entry.radius = 2000.0 if site.kind == "VOLCANO" else 300.0
			land.towns.append(entry)
			entry.height = maxf(land.height(site.dir), 2.0)
		else:
			entry.radius = 130.0 if site.kind == "ARCH" else Wild.RADIUS
			entry.height = maxf(land.height(site.dir), 2.0)
			land.towns.append(entry)
		StarSystem.NAMES[site.name] = Wild.NAMES[site.kind]


## Puts what you know of on a world, and have not yet taken, where it can be made for.
func _mark_sites(body: String) -> void:
	if not economy.surveyed.has("%d:%s" % [economy.system, body]) or not docking.system.places.has(body):
		return
	var land := surface_of(body)
	for town: Dictionary in land.towns:
		if town.has("wild") and not economy.stripped.has("%d:%s" % [economy.system, town.name]):
			docking.system.sites[town.name] = {"by": body, "ground": town.dir, "distance": land.radius + float(town.height)}
			StarSystem.NAMES[town.name] = Wild.NAMES[town.wild]


## Whether this is somewhere nobody has settled, for you to chart.
func uncharted() -> bool:
	return not atlas.settled(economy.system) and not docking.system.hole


func can_scan_system() -> bool:
	return uncharted() and scanning <= 0.0 and not economy.charts.has(economy.system)


func scan_system() -> void:
	if not can_scan_system():
		return
	scanning = Explore.SCAN_TIME
	combat.say("SCANNING THE SYSTEM", Explore.SCAN_TIME)
	sound.play("scan")


## The worlds of this system you have yet to look at closely.
func to_study() -> Array:
	var chart: Dictionary = economy.charts.get(economy.system, {})
	return chart.get("best", []).filter(func(n: String) -> bool:
		return not chart.done.has(n) and docking.system.places.has(n))


func _data(what: String, base: int) -> int:
	var first := not economy.firsts.has(economy.system)
	var paid := Explore.pay(base, atlas.distance(atlas.home(), economy.system), first)
	economy.data.append({"system": economy.system, "what": what, "pay": paid, "first": first})
	return paid


## The system scan, and then the close scan of each of the best worlds.
func _explore_step(delta: float) -> void:
	var system := docking.system
	if scanning > 0.0:
		scanning -= delta
		if scanning > 0.0:
			return
		var count := Explore.worlds(system.places).size()
		var best := Explore.best(system.places)
		economy.charts[economy.system] = {"best": best, "done": []}
		var paid := _data("%s SYSTEM" % atlas.star(economy.system).title().to_upper(), count * Explore.PER_WORLD)
		if count == 0:
			combat.say("NO WORLDS HERE. DATA: %d CR" % paid, 5.0)
		else:
			combat.say("%d WORLD%s. %d WORTH A LOOK" % [count, "" if count == 1 else "S", best.size()], 5.0)
			_point_at_next()
		economy.check_chart(economy.system)
		sound.play("cleared")
		save()
		return
	var body := ""
	if not cruise.cruising() and combat.lost <= 0.0 and docking.phase == Docking.Phase.FREE:
		for name: String in to_study():
			var at := cruise.centre(name)
			var further := Ranks.SCANNER_REACH if economy.gear.has("EXPLORE") else 1.0
			if flight.position.distance_to(at) <= cruise.lock_of(name) * SCAN_REACH * further \
					and flight.forward().angle_to(at - flight.position) <= SCAN_AIM:
				body = name
				break
	if body == "":
		_study = 0.0
		return
	_study += delta / Explore.LOOK_TIME * (Ranks.SCANNER_SPEED if economy.gear.has("EXPLORE") else 1.0)
	combat.say("SCANNING %s %d%%" % [StarSystem.NAMES[body], floori(minf(_study, 1.0) * 100.0)], 0.5)
	if _study < 1.0:
		return
	_study = 0.0
	economy.charts[economy.system].done.append(body)
	var world: Dictionary = system.places[body]
	var paid := _data("%s, %s" % [StarSystem.NAMES[body], Explore.look_name(world)], Explore.worth(world))
	combat.say("%s. DATA: %d CR" % [Explore.look_name(world), paid], 5.0)
	sound.play("cleared")
	_point_at_next()
	economy.check_chart(economy.system)
	save()


## Points the way to the next world to look at, unless you are headed somewhere else.
func _point_at_next() -> void:
	var left := to_study()
	var chart: Dictionary = economy.charts.get(economy.system, {})
	if economy.picked != "" and economy.picked != "sun" and not chart.get("done", []).has(economy.picked):
		return
	economy.picked = "" if left.is_empty() else left[0]
	economy.goal_system = economy.system if not left.is_empty() else -1
	economy.goal_place = economy.picked


## Holding the nose on a world from close by reads it for anything worth going down for.
func _survey_step(delta: float) -> void:
	var system := docking.system
	var body := ""
	if not cruise.cruising() and combat.lost <= 0.0 and docking.phase == Docking.Phase.FREE and not system.hole \
			and system.calls().all(func(n: String) -> bool:
				return system.on_ground(n) or flight.position.distance_to(system.local(n)) > Landfall.BERTH):
		for name: String in system.bodies():
			if not Surface.solid(system.places[name]) or economy.surveyed.has("%d:%s" % [economy.system, name]) \
					or to_study().has(name):
				continue
			var to := system.local(name) - flight.position
			if to.length() < system.radius(name) * 1.3 and flight.forward().angle_to(to) < SCAN_AIM \
					and not economy.jobs.any(func(j: Economy.Job) -> bool:
						return j.kind == "SCAN" and not j.done and j.system == economy.system and j.target == name):
				body = name
	if body == "":
		_survey = 0.0
		return
	_survey += delta / SCAN_TIME
	combat.say("READING %s %d%%" % [StarSystem.NAMES[body], floori(minf(_survey, 1.0) * 100.0)], 0.5)
	if _survey < 1.0:
		return
	_survey = 0.0
	economy.surveyed["%d:%s" % [economy.system, body]] = true
	_mark_sites(body)
	var found: Array = system.sites.keys().filter(func(n: String) -> bool: return n.begins_with("wild:%s:" % body))
	if found.is_empty():
		combat.say("NOTHING TO FIND ON %s" % StarSystem.NAMES[body], 4.0)
	else:
		# Point the way to the nearest, unless you are already going somewhere.
		found.sort_custom(func(a: String, b: String) -> bool:
			return flight.position.distance_to(system.local(a)) < flight.position.distance_to(system.local(b)))
		if economy.picked == "":
			economy.picked = found[0]
			economy.goal_system = economy.system
			economy.goal_place = found[0]
		combat.say("ON %s: %s" % [StarSystem.NAMES[body],
			", ".join(found.map(func(n: String) -> String: return StarSystem.NAMES[n]))], 5.0)
	sound.play("cleared")
	save()


## Low and slow over a site, what it holds comes aboard.
func _search_step(delta: float) -> void:
	var land := space.landfall
	if not land.active() or hop.active or combat.lost > 0.0 or docking.phase != Docking.Phase.FREE \
			or flight.velocity.length() > SEARCH_SPEED:
		_search = 0.0
		return
	var up := land.up_fixed()
	for town: Dictionary in land.surface.towns:
		var key := "%d:%s" % [economy.system, town.name]
		var reach: Array = Wild.REACH.get(town.get("wild", ""), [SEARCH_REACH, SEARCH_REACH])
		if not town.has("wild") or economy.stripped.has(key) or up.distance_to(town.dir) * land.surface.radius > reach[0] \
				or land.altitude() - float(town.height) > reach[1]:
			continue
		_search += delta / SEARCH_TIME
		combat.say("%s THE %s %d%%" % ["SURVEYING" if Wild.LANDMARKS.has(town.wild) else "SEARCHING", Wild.NAMES[town.wild],
			floori(minf(_search, 1.0) * 100.0)], 0.5)
		if _search >= 1.0:
			_search = 0.0
			_take_site(town)
		return
	_search = 0.0


func _take_site(town: Dictionary) -> void:
	var name: String = town.name
	var found := ""
	if Wild.LANDMARKS.has(town.wild):
		var thing := "%s %s SURVEY" % [StarSystem.NAMES[space.landfall.body], town.wild]
		economy.loot.append(thing)
		found = "SURVEY ABOARD. WORTH %d CR AT A STATION" % Economy.loot_price(thing)
	else:
		found = economy.search(town.wild, hash("%d goods %s" % [economy.system, name]))
	if found == "":
		combat.say("YOUR HOLD IS FULL", 3.0)
		return
	if town.wild == "RUIN" and history.tharn.ruin_holds(economy.system, name):
		economy.loot.append(Tharn.RELIC)
		_tharn_events(history.tharn.found_relic(economy.clock))
		found = "A THARN RELIC. THEY WILL COME FOR WHOEVER HOLDS IT"
		sound.play("warning")
		Input.vibrate_handheld(300)
	economy.stripped["%d:%s" % [economy.system, name]] = true
	docking.system.sites.erase(name)
	if cruise.target == name:
		cruise.target = space.landfall.body
	if economy.picked == name:
		economy.picked = ""
		_forget_goal()
	combat.say(found, 5.0)
	sound.play("cleared")
	save()


## The place on this world worth a hop: where you are headed, if it lies far round it.
func hop_target() -> String:
	var land := space.landfall
	if not land.active() or cruise.active() or docking.phase != Docking.Phase.FREE:
		return ""
	var system := docking.system
	var to := economy.usual_course()
	if not system.on_ground(to) or system.world_of(to) != land.body:
		return ""
	return to if land.up_fixed().angle_to(system.ground_way(to)) * land.surface.radius > Hop.WORTH_IT else ""


## Starts the hop, or calls off the one under way.
func hop_button() -> void:
	if hop.active:
		hop.stop()
		flight.velocity = Vector3.ZERO
		flight.throttle = 0.0
		combat.say("HOP CALLED OFF")
		sound.play("click")
		return
	var to := hop_target()
	if to == "":
		return
	if combat.fighting() or combat.countdown >= 0.0:
		combat.say("PIRATES TOO CLOSE")
		sound.play("deny")
		return
	controls.release_all()
	controls.set_armed(false)
	hop.start(space.landfall, to, docking.system.ground_way(to), docking.system.ground_high(to))
	combat.say("CLIMBING FOR %s" % StarSystem.NAMES[to])
	sound.play("launch")


## Dry ground near where the atlas put it.
static func _level_spot(land: Surface, from: Vector3) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(from.snapped(Vector3.ONE * 0.001))
	var best := from
	var least := INF
	for i in 400:
		var dir := (from + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (0.002 * i)).normalized()
		if absf(dir.y) > 0.9 or land.shore(dir) < 0.025:
			continue
		# The lowest and levellest of what is tried.
		var high := land.height(dir)
		var side := Ground.frame_at(dir)
		var step := 700.0 / land.radius
		var rough := absf(land.height((dir + side.x * step).normalized()) - high) \
			+ absf(land.height((dir + side.z * step).normalized()) - high)
		if rough + high * 0.15 < least:
			least = rough + high * 0.15
			best = dir
		if i > 60 and least < 120.0:
			break
	return best


const TYPE_NAMES := {"refinery": "REFINERY", "factory": "FACTORY", "shipyard": "SHIPYARD", "wharf": "WHARF",
	"equipment_dock": "DOCKS", "trading": "EXCHANGE", "defence": "BASTION"}


## Which kind of station a port is: its own job, or what its works make of it.
func _type_of(id: int, port: Dictionary) -> String:
	if port.hub:
		return ""
	var place: Market.Place = economy.market.place(id, port.id)
	return Industry.station_type(port.id, [] if place == null else place.works)


## Every station, hub and outpost here takes the look of whoever holds it.
func _design_places() -> void:
	var id: int = economy.system
	for p: Dictionary in atlas.ports(id):
		if not docking.system.places.has(p.id):
			continue
		var entry: Dictionary = docking.system.places[p.id]
		var faction: int = Law.OWNERS.get(p.id, atlas.owner(economy.last_settled if economy.wild else id))
		var variant := absi(hash("%d %s" % [id, p.id])) % 2
		if StarSystem.outpost(p.id):
			var moon: bool = docking.system.places.get(entry.get("parent", ""), {}).get("kind", "") == "moon"
			entry["design"] = Port.of(Port.Kind.OUTPOST, faction, 1 if moon else 0)
		elif p.hub:
			# The five capitals have their faction's own hub; the other great
			# stations are the first one, which belongs to nobody.
			entry["design"] = Port.of(Port.Kind.HUB, faction if atlas.capital(id) else -1)
		elif _type_of(id, p) != "":
			entry["design"] = Port.typed(faction, _type_of(id, p))
		else:
			entry["design"] = Port.of(Port.Kind.STATION, faction, variant)
		(entry["design"] as Port).ready_solid()
		# Its hangar's shapes too, now, and not as you come up on it.
		if not StarSystem.outpost(p.id):
			StationView.warm(entry["design"])


func _dress_system() -> void:
	var look := atlas.look(economy.system)
	var wild := not atlas.settled(economy.system)
	var owner := atlas.owner(economy.last_settled if wild else economy.system)
	economy.wild = wild
	economy.scoopable = atlas.scoopable(economy.system)
	docking.system.build(atlas.layout(economy.system))
	docking.system.wild = wild
	docking.system.hole = BlackHoles.is_hole(economy.system)
	_scan = 0.0
	scanning = 0.0
	_study = 0.0
	docking.system.belt = atlas.belt(economy.system)
	docking.host = "kestrel"
	docking.rock = "picket"
	if wild and docking.system.places.has("picket9"):
		docking.system.places.picket9["own"] = true
		docking.rock = "picket9"
	_design_places()
	front = {}
	fighting_for = {}
	war_zone.engaged = -1
	_main_fight = -1
	_war_sites = {}
	_read_war()
	docking.traffic.use(docking.shape())
	_build_towns()
	if economy.dens.has(economy.system):
		for p: Dictionary in docking.system.places.values():
			p.erase("hidden")
	_place_pods()
	economy.post_boards(_job_targets())
	var goal := economy.goal_place
	var there: bool = economy.goal_system == economy.system \
		and (docking.system.places.has(goal) or docking.system.sites.has(goal)) \
		and not (docking.system.places.has(goal) and docking.system.is_station(goal) and not docking.system.open(goal))
	economy.picked = goal if there else ""
	docking.traffic.belong(owner, economy.system)
	_bustle_clear()
	combat.forget()
	hop.stop()
	_holder = atlas.holder(economy.system)
	history.witness(economy.system)
	_fleet_sites = {}
	_seen_fleets = {}
	if not history.campaign.follow(economy.system):
		combat.say("THEY HAVE LOST YOU", 5.0)
	_hunt_wait = 8.0
	_update_war()
	_sync_port(true)
	_show_fleets()
	space.mining.clear()
	space.sky.nebulae(atlas.at(economy.system))
	if docking.system.hole:
		space.sky.hole(BlackHoles.glows(economy.system), economy.system - BlackHoles.ID)
	space.dress(look, atlas.power(economy.last_settled if wild else economy.system).to_upper())
	if docking.system.hole:
		space.glow(1.3 if BlackHoles.glows(economy.system) else 0.45)


## The worlds a job from each station can send you to, nearest first. The one a station
## circles is left out: you would be there already.
func _job_targets() -> Dictionary:
	var out := {}
	var system := docking.system
	for p: String in Economy.PORTS:
		if not system.places.has(p):
			continue
		var list: Array = []
		for body: String in system.bodies():
			if body == "sun" or body == system.places[p].parent:
				continue
			var far := system.offset_between(body, p).length()
			list.append([body, StarSystem.NAMES[body], Cruise.time_for(far, Cruise.SLOW), far])
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
		out[p] = list
	return out


## The war fleets of this system, and how much the war is felt here.
func _read_war() -> void:
	var fronts := history.fronts(economy.clock)
	var here := {}
	for f: Dictionary in fronts:
		if f.star == economy.system:
			here = f
	front = here
	_battle_beyond = Vector3.ZERO
	var closest := Atlas.JUMP_MAX
	for f: Dictionary in fronts:
		if f.star == economy.system:
			continue
		var apart := atlas.distance(economy.system, f.star)
		if apart <= closest:
			closest = apart
			var way: Vector2 = atlas.star(f.star).pos - atlas.star(economy.system).pos
			_battle_beyond = Vector3(way.x, way.length() * 0.15, way.y).normalized()
	# Raiders about make their presence felt on the lanes.
	var raider: int = history.raided().get(economy.system, -1)
	var name := "" if raider < 0 else side_name(raider)
	if name != economy.trade.raiders:
		economy.trade.raiders = name
		if name != "":
			combat.say("%s RAIDERS ARE HUNTING SHIPPING HERE" % name, 5.0)
	var holder := atlas.holder(economy.system)
	economy.war = 1.0 if not front.is_empty() else 0.5 if holder >= 0 and not history.sim.factions[holder].wars.is_empty() else 0.0


## Every fight in the system is a place you can fly to: the one that matters most as
## "front", which war contracts lead to, and the rest beside it.
func _lay_war() -> void:
	var system := docking.system
	var wanted := {}      ## name -> [site, label, fight]
	if war_zone != null and war_zone.system == economy.system:
		var best := war_zone.main_action()
		if war_zone.action(_main_fight).is_empty() or (not best.is_empty() and best.kind == "storm"):
			_main_fight = best.get("id", -1)
		for a: Dictionary in war_zone.actions():
			var site := _war_place(a)
			if not site.is_empty():
				wanted["front" if a.id == _main_fight else "war:%d" % a.id] = [site, _war_label(a), a.id]
	# Never move what is being measured from out from under the ship.
	var at := system.anchor
	if WarZone.war_site(at) and (not wanted.has(at) or system.sites.get(at, {}) != wanted[at][0]):
		_shift(system.reframe("sun"))
	# A course set on a fight stays on it if its name changes.
	var renamed := func(name: String) -> String:
		if name == "front" or not WarZone.war_site(name) or wanted.has(name):
			return name
		for other: String in wanted:
			if wanted[other][2] == _war_sites.get(name, -1):
				return other
		return name
	cruise.target = renamed.call(cruise.target)
	economy.picked = renamed.call(economy.picked)
	for name: String in system.sites.keys():
		if WarZone.war_site(name) and not wanted.has(name):
			system.sites.erase(name)
	_war_sites = {}
	for name: String in wanted:
		system.sites[name] = wanted[name][0]
		StarSystem.NAMES[name] = wanted[name][1]
		_war_sites[name] = wanted[name][2]
	if WarZone.war_site(cruise.target) and not system.sites.has(cruise.target):
		if cruise.active():
			cruise.drop(flight)
		cruise.target = "sun"
	if WarZone.war_site(economy.picked) and not system.sites.has(economy.picked):
		economy.picked = ""


## Where a fight is: off a station under attack, out by a gate, or over a world.
func _war_place(a: Dictionary) -> Dictionary:
	var system := docking.system
	var by: String = a.place
	var out := Vector3.ZERO
	if system.places.has(by) and system.is_station(by):
		out = Vector3(200, 200, -1900) if StarSystem.hangar(by) else Vector3(400, 250, -1500)
		if a.kind == "storm":
			out.z -= 300.0
	elif system.places.has(by):
		out = Vector3(800, 300, 600)
	else:
		var worlds: Array = system.bodies().filter(func(b: String) -> bool: return system.places[b].kind != "star")
		if worlds.is_empty():
			return {}
		by = worlds[int(a.seed) % worlds.size()]
		var angle := (int(a.seed) % 360) / 360.0 * TAU
		var lift := (int(a.seed) % 97) / 97.0 - 0.5
		out = Vector3(cos(angle), lift, sin(angle)).normalized() * system.radius(by) * 1.12
	return {"by": by, "offset": PackedFloat64Array([out.x, out.y, out.z])}


func _war_label(a: Dictionary) -> String:
	match a.kind:
		"assault":
			return "%s ATTACKED" % str(Economy.PORT_SHORT.get(a.place, "STATION")).to_upper()
		"storm":
			return "FLEETS AT %s" % str(Economy.PORT_SHORT.get(a.place, "STATION")).to_upper()
		"raid":
			return "CONVOY RAID"
	return "PATROL CLASH"


## Fleets arrive and leave as the months go by: keeps the fighting, the prices and the
## contracts true to it.
func _update_war() -> void:
	var had: int = front.get("id", -1)
	_read_war()
	var live: Array = []
	for f: Dictionary in history.massing(economy.clock):
		live.append(f.id)
	# A fight you are in the middle of is not taken from under you.
	if combat.battle and not fighting_for.is_empty():
		live.append(fighting_for.id)
	else:
		_watch_war()
		economy.drop_contracts(live, func(a: int, b: int) -> bool: return a < history.sim.factions.size() and history.sim.factions[a].wars.has(b))
		var now: int = front.get("id", -1)
		if now != -1 and now != had:
			combat.say("WAR FLEETS IN THIS SYSTEM", 5.0)
	_lay_war()
	_lay_tharn()
	_show_fleets()
	_offer_contracts()
	_warn()
	_fly_along()


## Tells the fighting here who is at war with whom, and where there is to attack.
func _watch_war() -> void:
	var here := economy.system
	var settled := atlas.settled(here)
	var stations: Array = ["kestrel", "picket"].filter(func(p: String) -> bool:
		return docking.system.places.has(p) and docking.system.open(p) and not docking.system.on_ground(p))
	_war_events(war_zone.update(here, front if settled else {}, atlas.holder(here) if settled else -1,
		WarZone.foe_of(history, atlas, here) if settled else -1, stations, docking.system.gates()))


## What has happened in the war here: told to the pilot, and felt by the port.
func _war_events(events: Array) -> void:
	for e: Dictionary in events:
		match e.what:
			"start":
				var a: Dictionary = e.action
				var port: String = str(Economy.PORT_SHORT.get(a.place, "THE STATION")).to_upper()
				if combat.battle:
					continue
				match a.kind:
					"clash":
						combat.say("PATROLS ARE CLASHING", 4.0)
					"raid":
						combat.say("A CONVOY IS UNDER ATTACK", 4.0)
					"assault":
						combat.say("%s IS UNDER ATTACK" % port, 5.0)
						sound.play("warning")
					"storm":
						combat.say("THE FLEETS ARE STORMING %s" % port, 6.0)
						sound.play("warning")
			"over":
				_war_toll(e.action, e.winner)
			"decided":
				var winner: Faction = history.sim.factions[e.winner]
				var text := "%s HAS TAKEN THE SYSTEM" % side_name(e.winner) if e.taken else "THE SIEGE IS BROKEN"
				# Paid to those who flew for the winner.
				if e.side == e.winner:
					var news := economy.war_won(e.fleet, winner.culture, history.sim.factions[e.loser].culture)
					text = "%s WINS THE DAY" % side_name(e.winner)
					if not news.is_empty():
						text += ". " + news[0]
					Input.vibrate_handheld(200)
				combat.say(text, 6.0)
				sound.play("cleared")
			"peace":
				combat.say("CEASEFIRE IN THIS SYSTEM", 5.0)


## What an action leaves behind it.
func _war_toll(a: Dictionary, winner: int) -> void:
	var port: String = str(Economy.PORT_SHORT.get(a.place, "THE STATION")).to_upper()
	if a.kind == "raid" and winner == 1:
		if economy.market.raid_here(economy.system):
			combat.say("A CONVOY WAS LOST", 4.0)
	elif a.kind == "assault":
		if winner == 1:
			economy.market.battered(economy.system, a.place)
			combat.say("%s IS BURNING" % port, 5.0)
		else:
			combat.say("%s BEAT OFF THE ATTACK" % port, 5.0)
	var zone := war_zone.here()
	if zone.is_empty() or not zone.siege:
		return
	var state := 1 if zone.balance >= 0.75 else -1 if zone.balance <= 0.25 else 0
	if state != 0 and state != zone.get("told", 0):
		zone["told"] = state
		combat.say("THE DEFENCES ARE FAILING" if state > 0 else "THE SIEGE IS BREAKING", 5.0)


## What the war fleets want from a pilot parked here: up to three fights, nearest
## first, for whoever holds this station.
func _offer_contracts() -> void:
	var holder := atlas.holder(economy.system)
	var offers: Array[Economy.Job] = []
	var near: Array = []
	var fronts := history.fronts(economy.clock)
	for f: Dictionary in history.massing(economy.clock):
		if not _known_fleet(f.id):
			continue
		if f.aided or (f.att != holder and f.def != holder) or economy.jobs.any(func(j: Economy.Job) -> bool: return j.kind == "WAR" and j.serial == f.id):
			continue
		var far := history.hops(economy.system, f.star)
		if far <= 12:
			near.append([far, f])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in near.slice(0, 3):
		var f: Dictionary = row[1]
		# Keep the one already on the list, so what is on screen does not change.
		var kept: Array = economy.contracts.filter(func(j: Economy.Job) -> bool: return j.kind == "WAR" and j.serial == f.id and j.size == holder and j.from == economy.port)
		var offer: Economy.Job = kept[0] if not kept.is_empty() else economy.contract(f.id, holder, side_name(holder), f.star, atlas.star(f.star).title().to_upper(), row[0])
		offer.gather = _gathering(f.id, holder)
		offers.append(offer)
	if holder >= 0:
		var foes: Array = history.sim.factions[holder].wars.keys()
		foes.sort()
		for foe: int in foes.slice(0, 2):
			# Where the two are fighting nearest, if a fleet is out anywhere.
			var star := economy.system
			var best := 13
			for f: Dictionary in fronts:
				if (f.att == holder and f.def == foe) or (f.att == foe and f.def == holder):
					var far := history.hops(economy.system, f.star)
					if far < best:
						best = far
						star = f.star
			for kind: String in ["SHIPS", "CONVOY", "STATION"]:
				if economy.jobs.any(func(j: Economy.Job) -> bool: return j.kind == kind and j.good == foe):
					continue
				var kept: Array = economy.contracts.filter(func(j: Economy.Job) -> bool:
					return j.kind == kind and j.good == foe and j.band == holder and j.from == economy.port and j.system == star)
				offers.append(kept[0] if not kept.is_empty() else economy.war_work(kind, holder, foe, side_name(foe), star,
					atlas.star(star).title().to_upper(), "front" if best <= 12 else economy.port, best if best <= 12 else 0))
	_offer_appeal(holder, offers)
	economy.contracts = offers


## A member of the alliance asks a pilot to talk to one who stands aside.
func _offer_appeal(holder: int, offers: Array[Economy.Job]) -> void:
	var alliance := history.tharn.alliance
	if alliance.stage == Alliance.NONE or not alliance.members.has(holder) \
			or economy.jobs.any(func(j: Economy.Job) -> bool: return j.kind == "ENVOY"):
		return
	var holdouts := alliance.holdouts()
	if holdouts.is_empty():
		return
	var power: int = holdouts[0]
	var capital: int = history.sim.factions[power].capital
	var docks := atlas.ports(capital)
	if docks.is_empty() or history.tharn.ruined(capital):
		return
	offers.append(economy.appeal(holder, power, side_name(power), capital, atlas.star(capital).title().to_upper(),
		docks[0].id, Alliance.APPEAL_PAY))


## A power in a word or two.
func side_name(power: int) -> String:
	var short: String = Law.SHORT[history.sim.factions[power].culture]
	return short if power < 5 else short + " REBELS"


## The two sides to choose between, while you have not.
func war_sides() -> Array:
	if not combat.battle or combat.joined != 0 or combat.lost > 0.0 \
			or cruise.cruising() or docking.phase != Docking.Phase.FREE:
		return []
	return [side_name(fighting_for.att), side_name(fighting_for.def)]


## Side 1 attacks, side 2 defends.
func war_join(side: int) -> void:
	if war_sides().is_empty():
		return
	combat.join(side)
	# You are in this war now: they will remember which side you flew for.
	if not war_zone.here().is_empty():
		war_zone.here()["side"] = fighting_for.att if side == 1 else fighting_for.def
	combat.say("YOU FLY FOR %s. ARM UP" % side_name(fighting_for.att if side == 1 else fighting_for.def), 4.0)
	sound.play("warning")
	save()


## A war you are not in still shows in the sky: flashes where the ships are, or
## fainter ones towards a front one jump away.
func _far_battle() -> void:
	var toward := _battle_beyond
	var strength := 0.5 if toward != Vector3.ZERO else 0.0
	var reach := INF
	var nearest := ""
	for name: String in _war_sites:
		if nearest == "" or flight.position.distance_to(docking.system.local(name)) < flight.position.distance_to(docking.system.local(nearest)):
			nearest = name
	if nearest != "":
		var to := docking.system.local(nearest) - flight.position
		toward = to.normalized()
		reach = to.length()
		# Close in, the ships themselves are there to see.
		strength = smoothstep(WAR_MEET, WAR_MEET * 3.0, to.length())
	for body: String in docking.system.bodies():
		var to := docking.system.local(body) - flight.position
		var along := to.dot(toward)
		# A world between hides it.
		if along > 0.0 and along < reach and (to - toward * along).length() < docking.system.radius(body):
			strength = 0.0
	space.sky.material.set_shader_parameter("battle", strength)
	if strength > 0.0:
		space.sky.material.set_shader_parameter("battle_dir", toward)


## The name of the site a fight is at, or "".
func _war_site_of(id: int) -> String:
	for name: String in _war_sites:
		if _war_sites[name] == id:
			return name
	return ""


func _war(delta: float) -> void:
	_war_wait -= delta
	_war_grace -= delta
	if _war_wait <= 0.0:
		_war_wait = 1.0
		_update_war()
	_account()
	_solid()
	_salvage()
	if combat.battle:
		var name: String = fighting_for.site if fighting_for.has("tharn") else _war_site_of(fighting_for.action)
		# A fight already decided stays where it is while the ships leave.
		var far := flight.position.distance_to(combat.war_at)
		if name != "" and docking.system.sites.has(name):
			far = flight.position.distance_to(docking.system.local(name))
		if cruise.cruising() or far > LEFT_BEHIND + 600.0:
			combat.close_battle()
			war_zone.engaged = -1
			_update_war()
		return
	if cruise.cruising() or combat.lost > 0.0 or _war_grace > 0.0:
		return
	if docking.system.sites.has("tharn") and flight.position.distance_to(docking.system.local("tharn")) < WAR_MEET:
		_open_tharn(docking.system.local("tharn"))
		return
	if docking.system.sites.has("hive") and _fuse <= 0.0 and int(history.tharn.hives[economy.system].guard) >= 5 \
			and flight.position.distance_to(docking.system.local("hive")) < HIVE_WAKE:
		_open_hive(docking.system.local("hive"))
		return
	if docking.system.sites.has("heart") and _fuse <= 0.0 and history.tharn.nest_guard >= 5 \
			and flight.position.distance_to(docking.system.local("heart")) < HIVE_WAKE:
		_open_nest(docking.system.local("heart"))
		return
	for name: String in _war_sites:
		if flight.position.distance_to(docking.system.local(name)) < WAR_MEET:
			_open_war(war_zone.action(_war_sites[name]), docking.system.local(name))
			return


## Flying into one of the system's fights: its ships are there, and it waits for you.
func _open_war(a: Dictionary, at: Vector3) -> void:
	var zone := war_zone.here()
	if a.is_empty() or zone.is_empty():
		return
	fighting_for = {"id": zone.fleet, "action": a.id, "kind": a.kind, "att": zone.att, "def": zone.holder}
	war_zone.engaged = a.id
	var to := at - flight.position
	# Across your path, so that both sides are in view as you come in.
	var across := to.cross(Vector3.UP).normalized() if to.length() > 1.0 else flight.basis.x
	if across == Vector3.ZERO:
		across = Vector3.RIGHT
	combat.open_battle(at, across, [history.sim.factions[zone.att].culture, history.sim.factions[zone.holder].culture],
		[a.att.duplicate(), a.def.duplicate()], a.reserves.duplicate(true))
	# Whoever is beaten makes for the gate that leads home.
	var attackers := history.campaign.fleet(zone.fleet) if zone.siege else null
	combat.fight.exits = [_way_out(zone.att, attackers.from if attackers != null else -1, at), _way_out(zone.holder, -1, at)]
	if (a.kind == "assault" or a.kind == "storm") and docking.system.places.has(a.place):
		var aim := docking.system.local(a.place)
		if StarSystem.hangar(a.place):
			aim += Docking.MOUTH_AT + Vector3(0, 0, 40)
		combat.fight.besiege(aim)
	sound.play("warning")
	# Fire on a fleet on its way and it knows you when you meet again.
	if attackers != null and attackers.hunts:
		combat.say("THE FLEET REMEMBERS YOU", 5.0)
		war_join(2)
		return
	# A contract settles which side you are on, and so does having flown here before.
	for job in economy.jobs:
		if job.kind == "WAR" and job.serial == zone.fleet:
			war_join(1 if job.size == zone.att else 2)
			return
	for job in economy.jobs:
		if job.kind in ["SHIPS", "CONVOY", "STATION"] and [zone.att, zone.holder].has(job.band) and [zone.att, zone.holder].has(job.good):
			war_join(1 if job.band == zone.att else 2)
			return
	if zone.side >= 0:
		war_join(1 if zone.side == zone.att else 2)
		return
	combat.say("%s ON %s. PICK A SIDE" % [side_name(zone.att), side_name(zone.holder)], 6.0)


# --- the Tharn ---

## A charge left in the heart of a hive.
func _burn_fuse(delta: float) -> void:
	if _fuse <= 0.0:
		return
	var before := ceili(_fuse)
	_fuse -= delta
	if _fuse > 0.0:
		if ceili(_fuse) != before and ceili(_fuse) % 5 == 0:
			combat.say("%d" % ceili(_fuse), 1.5)
		return
	if economy.system == _fuse_at and docking.system.sites.has(_fuse_site):
		var heart := docking.system.local(_fuse_site)
		if flight.position.distance_to(heart) < BLAST:
			combat.hurt_player(BLAST_DAMAGE, heart)
			controls.damage.shake(8.0)
	if combat.battle and fighting_for.get("site", "") == _fuse_site:
		combat.close_battle()
	if _fuse_site == "heart":
		_end_queen()
		return
	var events := history.tharn.destroy(economy.clock, _fuse_at, true)
	if not events.is_empty():
		economy.credits += Tharn.HIVE_BOUNTY
		var holder := atlas.holder(_fuse_at)
		if holder >= 0:
			economy.law.like(history.sim.factions[holder].culture, 12.0)
	_tharn_events(events)
	if not events.is_empty():
		combat.say("THE HIVE IS BURNING. +%d CR" % Tharn.HIVE_BOUNTY, 7.0)
		sound.play("cleared")


func _end_queen() -> void:
	var events := history.tharn.kill_queen(economy.clock)
	if events.is_empty():
		return
	economy.credits += Tharn.QUEEN_BOUNTY
	var won := history.tharn.state == "won"
	if won:
		economy.credits += Tharn.VICTORY_PAY
	for culture in 5:
		economy.law.like(culture, 25.0 if won else 12.0)
	_tharn_events(events)
	combat.say("%s +%d CR" % ["IT IS OVER." if won else "THE QUEEN IS DEAD.",
		Tharn.QUEEN_BOUNTY + (Tharn.VICTORY_PAY if won else 0)], 10.0)
	sound.play("cleared")


## The queen's guard comes out to meet you, with the joint fleet if there is one.
func _open_nest(at: Vector3) -> void:
	var t := history.tharn
	var power := t.nest_helper()
	var help := t.nest_help()
	var axis := (flight.position - at).normalized()
	if help == [0, 0, 0]:
		combat.spawn_shards(flight, at, 16)
		t.nest_guard = 0
		combat.say("NO FLEET CAME OUT THIS FAR. FLY TO THE HEART", 6.0)
		sound.play("warning")
		return
	fighting_for = {"tharn": true, "site": "heart", "id": -1, "def": power, "att": -1, "aid": t.alliance.aid(power)}
	combat.open_battle(at + axis * 600.0, axis, [Tharn.CULTURE, history.sim.factions[power].culture],
		[Tharn.fielded(t.nest_guard), help])
	combat.fight.exits = [-axis, axis]
	combat.join(2)
	combat.say("THE JOINT FLEET IS WITH YOU. FLY TO THE HEART", 7.0)
	sound.play("warning")


## The guard of a hive comes out, and a neighbour's ships go at it beside you.
func _open_hive(at: Vector3) -> void:
	var t := history.tharn
	var hive: Dictionary = t.hives[economy.system]
	var power := t.helper(economy.system)
	var help := t.help_at(economy.system)
	var axis := (flight.position - at).normalized()
	if help == [0, 0, 0]:
		# Nobody to hold them off: they all come for you.
		combat.spawn_shards(flight, at, mini(int(hive.guard), 12))
		hive.guard = 0
		combat.say("YOU ARE ON YOUR OWN. FLY TO THE HEART", 6.0)
		sound.play("warning")
		return
	fighting_for = {"tharn": true, "site": "hive", "id": -1, "def": power, "att": -1, "aid": t.alliance.aid(power)}
	combat.open_battle(at + axis * 500.0, axis, [Tharn.CULTURE, history.sim.factions[power].culture],
		[Tharn.fielded(int(hive.guard)), help])
	combat.fight.exits = [-axis, axis]
	combat.join(2)
	combat.say("THEY HOLD OFF THE SWARM. FLY TO THE HEART", 7.0)
	sound.play("warning")

const NEST_WARNING := 1500.0    ## from the relic: the beacons speak
const NEST_LAST := 350.0        ## and speak again
const NEST_TAKE := 70.0         ## and this close it is in your hold
const SILENT_SEE := 450.0       ## close enough to a wreck to see what did it
const SURVIVORS_NEAR := 250.0   ## close enough to take people off
const HIVE_WAKE := 2200.0       ## from the heart of a hive, its guard comes out
const CORE_REACH := 90.0        ## and this close your charge is set
const FUSE := 25.0              ## seconds to get clear of it
const BLAST := 700.0            ## how far clear
const BLAST_DAMAGE := 160.0

var _fuse := 0.0                ## seconds left on a charge in a hive
var _fuse_at := -1              ## the system it is in
var _fuse_site := "hive"        ## "hive", or "heart" for the queen's

var _nest_warned := 0


func _tharn_events(events: Array) -> void:
	for e: Dictionary in events:
		var here: bool = e.get("star", -1) == economy.system
		match e.what:
			"alliance", "queen":
				combat.say(e.text, 7.0)
			"won":
				combat.say(e.text, 10.0)
				sound.play("cleared")
			"rumour":
				if here:
					combat.say("SOMETHING IS ADRIFT HERE. SEE PLACES", 6.0)
			"strike", "massing":
				if here or history.hops(economy.system, e.star) <= 2:
					combat.say(e.text, 7.0)
					sound.play("warning")
					Input.vibrate_handheld(200)
			"fell":
				if history.tharn.ruined(e.star):
					economy.market.ruin(e.star)
				else:
					for port: Dictionary in atlas.ports(e.star):
						economy.market.battered(e.star, port.id)
				if here:
					combat.say("THE STATIONS ARE IN RUINS", 6.0)
			"held":
				if here:
					combat.say("THE SWARM IS BROKEN", 6.0)
		_lay_tharn()
		save()


## Their places in this system: the nest, wreckage a rumour told of, and the swarm.
func _lay_tharn() -> void:
	var t := history.tharn
	var system := docking.system
	var wanted := {}     ## name -> [site, label]
	var out := system.radius("sun")
	if economy.system == t.nest_star():
		wanted["nest"] = [_adrift("sun", Vector3(0.8, 0.15, -0.6) * out * 7.0), "OLD BEACONS"]
	if t.silent_at(economy.system):
		wanted["silent"] = [_adrift("sun", Vector3(-0.6, -0.1, 0.8) * out * 6.0), "WRECKAGE"]
	if t.state == "strike" and t.target == economy.system and system.places.has("kestrel"):
		wanted["tharn"] = [_adrift("kestrel", Vector3(900, 350, -2600)), "THARN SWARM"]
	# The nest, once woken, has a heart to burn out, behind where the relic drifts.
	if wanted.has("nest") and t.state != "asleep" and not t.queen_dead and t.state != "won":
		var heart: Dictionary = wanted["nest"][0].duplicate(true)
		heart.offset[2] -= TharnModels.RELIC_OUT
		wanted["heart"] = [heart, "THE QUEEN"]
	if t.hives.has(economy.system):
		wanted["hive"] = [_adrift("sun", Vector3(0.6, 0.2, 0.75) * out * 6.5), "THARN HIVE"]
		if int(t.hives[economy.system].saved) > 0 and system.places.has("kestrel"):
			wanted["survivors"] = [_adrift("kestrel", Vector3(-1400, -250, 900)), "SURVIVORS IN HIDING"]
	docking.dead = t.ruined(economy.system)
	for name: String in ["nest", "silent", "tharn", "hive", "survivors", "heart"]:
		if wanted.has(name):
			system.sites[name] = wanted[name][0]
			StarSystem.NAMES[name] = wanted[name][1]
		elif system.sites.has(name):
			if system.anchor == name:
				_shift(system.reframe("sun"))
			if cruise.target == name:
				cruise.drop(flight)
				cruise.target = "sun"
			if economy.picked == name:
				economy.picked = ""
			system.sites.erase(name)
	space.relic_gone = t.relic_taken
	space.queen_dead = t.queen_dead
	space.wreck_seed = economy.system


static func _adrift(by: String, out: Vector3) -> Dictionary:
	return {"by": by, "offset": PackedFloat64Array([out.x, out.y, out.z])}


## Flying up to what they left, or to where they sleep.
func _tharn_near() -> void:
	var t := history.tharn
	if cruise.cruising() or combat.lost > 0.0:
		return
	var sites := docking.system.sites
	if sites.has("survivors") and flight.position.distance_to(docking.system.local("survivors")) < SURVIVORS_NEAR \
			and t.rescue(economy.system):
		economy.loot.append(Tharn.SURVIVOR)
		combat.say("SURVIVORS ABOARD. TAKE THEM TO A STATION", 7.0)
		sound.play("cleared")
		_lay_tharn()
		save()
	var heart := "hive" if sites.has("hive") else ("heart" if sites.has("heart") else "")
	if heart != "" and _fuse <= 0.0 and flight.position.distance_to(docking.system.local(heart)) < CORE_REACH:
		_fuse = FUSE
		_fuse_site = heart
		_fuse_at = economy.system
		combat.say("CHARGE SET. GET CLEAR!", 5.0)
		sound.play("warning")
		Input.vibrate_handheld(400)
	if sites.has("nest") and not t.relic_taken:
		var far := flight.position.distance_to(docking.system.local("nest"))
		if far > NEST_WARNING * 1.5:
			_nest_warned = 0
		if far < NEST_TAKE:
			economy.loot.append(Tharn.RELIC)
			_tharn_events(t.take_relic(economy.clock))
			_lay_tharn()
			combat.spawn_shards(flight, docking.system.local("nest") - Vector3(0, 0, 300), 7)
			combat.say("YOU HAVE IT. SOMETHING STIRS", 7.0)
			sound.play("warning")
			Input.vibrate_handheld(300)
			save()
		elif far < NEST_LAST and _nest_warned < 2:
			_nest_warned = 2
			combat.say("LAST WARNING. LEAVE IT WHERE IT IS", 6.0)
			sound.play("warning")
		elif far < NEST_WARNING and _nest_warned < 1:
			_nest_warned = 1
			combat.say("BEACONS: TURN BACK. TAKE NOTHING", 6.0)
			sound.play("warning")
	if sites.has("silent") and t.shards_left.has(economy.system) and not combat.battle \
			and flight.position.distance_to(docking.system.local("silent")) < SILENT_SEE:
		var lurking: int = t.shards_left[economy.system]
		t.shards_left.erase(economy.system)
		if t.state == "dread" and not t.warned and not t.recording:
			t.recording = true
			combat.say("RECORDED. SHOW IT AT A STATION", 7.0)
		else:
			combat.say("CUT INTO PERFECT TRIANGLES", 6.0)
		combat.spawn_shards(flight, docking.system.local("silent"), lurking)
		sound.play("warning")
		save()


## Flying into the swarm: theirs against whatever the station has, and you with them.
func _open_tharn(at: Vector3) -> void:
	var t := history.tharn
	var holder := atlas.holder(economy.system)
	if holder < 0 or t.cells <= 0 or t.ruined(economy.system):
		return
	var station := docking.system.local("kestrel")
	var axis := (station - at).normalized()
	fighting_for = {"tharn": true, "site": "tharn", "id": -1, "def": holder, "att": -1}
	var culture: int = history.sim.factions[holder].culture
	combat.open_battle(at, axis, [Tharn.CULTURE, culture], [t.force(), t.defenders()])
	combat.fight.exits = [-axis, _way_out(holder, -1, at)]
	var aim := station
	if StarSystem.hangar("kestrel"):
		aim += Docking.MOUTH_AT + Vector3(0, 0, 40)
	combat.fight.besiege(aim)
	combat.join(2)
	combat.say("THE THARN! ARM AND HOLD THEM OFF", 6.0)
	sound.play("warning")


func _account_tharn(fight: Battle) -> void:
	var t := history.tharn
	if fighting_for.site == "hive" or fighting_for.site == "heart":
		_account_hive(fight)
		return
	if not fight.losses.is_empty():
		var down := [0, 0, 0]
		for row: Array in fight.losses:
			if row[0] == 1:
				t.cells = maxi(t.cells - 1, 0)
			else:
				down[row[1]] += 1
		fight.losses.clear()
		t.bury(down)
	if fight.decided == 0 or fighting_for.has("settled"):
		return
	fighting_for["settled"] = true
	if combat.won:
		combat.won = false
		economy.credits += Tharn.BOUNTY
		economy.law.like(history.sim.factions[fighting_for.def].culture, 6.0)
		combat.say("THE SWARM IS BROKEN. +%d CR" % Tharn.BOUNTY, 6.0)
		sound.play("cleared")
		Input.vibrate_handheld(200)
	_tharn_events(t.finish(economy.clock, fight.decided == 1))
	save()


## The fight about a hive: what dies of theirs is gone from its guard, and a little
## from its heart.
func _account_hive(fight: Battle) -> void:
	var t := history.tharn
	var hive: Dictionary = t.hives.get(economy.system, {}) if fighting_for.site == "hive" else {}
	if not fight.losses.is_empty():
		var down := [0, 0, 0]
		for row: Array in fight.losses:
			if row[0] != 1:
				down[row[1]] += 1
			elif fighting_for.site == "heart":
				t.nest_guard = maxi(t.nest_guard - 1, 0)
			elif not hive.is_empty():
				hive.guard = maxi(int(hive.guard) - 1, 0)
				hive.core = maxf(float(hive.core) - 0.2, 1.0)
		fight.losses.clear()
		history.losses(fighting_for.def, t.allies_lose(down, fighting_for.aid))
	if fight.decided == 0 or fighting_for.has("settled"):
		return
	fighting_for["settled"] = true
	if combat.won:
		combat.won = false
		combat.say("THE GUARD IS BROKEN. FLY TO THE HEART", 6.0)
		sound.play("cleared")
	else:
		combat.say("THE FLEET IS GONE", 6.0)
	save()


## Carries what happens in a battle into the galaxy: every ship lost, the reserve
## that sets out, and in the end who won.
func _account() -> void:
	var fight := combat.fight
	if fight == null or fighting_for.is_empty():
		return
	if fighting_for.has("tharn"):
		_account_tharn(fight)
		return
	if not fight.losses.is_empty():
		var down := [[0, 0, 0], [0, 0, 0]]
		for row: Array in fight.losses:
			down[row[0] - 1][row[1]] += 1
		fight.losses.clear()
		war_zone.lose(fighting_for.action, down[0], down[1])
	if fight.decided == 0 or fighting_for.has("settled"):
		return
	fighting_for["settled"] = true
	var winner: int = fighting_for.att if fight.decided == 1 else fighting_for.def
	if combat.won:
		combat.won = false
		# The storm is paid for when the system is decided.
		if fighting_for.kind != "storm":
			var loser: int = fighting_for.def if fight.decided == 1 else fighting_for.att
			economy.law.like(history.sim.factions[winner].culture, 1.0)
			economy.law.like(history.sim.factions[loser].culture, -2.0)
			combat.say("%s WINS THE FIGHT" % side_name(winner), 5.0)
			sound.play("cleared")
			Input.vibrate_handheld(200)
	# Contracts for fights won against them.
	if combat.joined != 0:
		var mine: int = fighting_for.att if combat.joined == 1 else fighting_for.def
		var kind: String = "CONVOY" if fighting_for.kind == "raid" else "STATION" if fighting_for.kind != "clash" else ""
		if mine == winner and kind != "":
			_paid(economy.war_progress(kind, fighting_for.def if mine == fighting_for.att else fighting_for.att, mine))
	_war_events(war_zone.finish(fighting_for.action, fight.decided))
	save()


## Tells the pilot what war contracts have just paid.
func _paid(paid: Array) -> void:
	for row: Array in paid:
		var job: Economy.Job = row[0]
		economy.law.like(history.sim.factions[job.band].culture, job.rep)
		combat.say("CONTRACT DONE. %s" % row[1][0], 6.0)
		sound.play("cleared")


## You destroyed a ship of `victim`'s: everyone at war with them pays for it.
## `rank` picks the price: 0 to 2 a warship by size, 3 a trader, 4 a patrol.
func _bounty(victim: int, rank: int) -> void:
	if victim < 0:
		return
	var payers: Array = history.sim.factions[victim].wars.keys()
	if not payers.is_empty():
		var paid: int = Economy.BOUNTY[rank] * payers.size()
		economy.credits += paid
		for power: int in payers:
			economy.law.like(history.sim.factions[power].culture, 0.5)
		var who: String = side_name(payers[0]) + " BOUNTY" if payers.size() == 1 else "BOUNTIES"
		combat.say("%s +%d CR" % [who, paid], 3.0)
	_paid(economy.war_progress("SHIPS", victim))


## Big ships and their wrecks are solid.
func _solid() -> void:
	var out := combat.hull_bounce(flight.position)
	if out == Vector3.ZERO:
		return
	var normal := (out - flight.position).normalized()
	flight.position = out
	flight.bounce(normal)
	if controls.flash <= 0.0:
		sound.play("bump")
		controls.damage.shake(5.0)
		economy.jolt()
		controls.flash = 1.0


## Fly in close to a wreck to strip it. They drift off, and are gone once you leave.
func _salvage() -> void:
	var kept: Array = []
	var step := get_physics_process_delta_time()
	for w: Dictionary in combat.wrecks:
		w.position += w.velocity * step
		w.velocity *= exp(-0.05 * step)
		var far := flight.position.distance_to(w.position)
		if far > LEFT_BEHIND or cruise.cruising():
			continue
		if w.loads > 0 and combat.lost <= 0.0 and far < Battle.LENGTH[w.size] * 0.35 + 40.0:
			var found := economy.salvage(w.size)
			if found != "":
				w.loads -= 1
				combat.say(found)
				sound.play("cleared")
				save()
		kept.append(w)
	combat.wrecks = kept


## How far out from a black hole the ship is, in its radii; a huge number with none here.
func hole_distance() -> float:
	if not docking.system.hole:
		return 1.0e12
	return flight.position.distance_to(docking.system.local("sun")) / docking.system.radius("sun")


## The wrecks of those who came too close, still holding what they carried.
func _place_wrecks() -> void:
	if not docking.system.hole:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wrecks %d" % economy.system)
	var size := docking.system.radius("sun")
	for i in BlackHoles.WRECKS.size():
		var out: float = BlackHoles.WRECKS[i]
		var way := Vector3(rng.randfn(), rng.randfn() * 0.3, rng.randfn()).normalized() * size * out
		if economy.stripped.has("%d:%d" % [economy.system, i]):
			continue
		docking.system.sites["wreck%d" % i] = {"by": "sun", "offset": PackedFloat64Array([way.x, way.y, way.z])}
		StarSystem.NAMES["wreck%d" % i] = "WRECK %d" % (i + 1)


## A black hole drags at the ship, swallows it if it comes too close, and can be read and
## picked over. It never does any harm.
func _black_hole(delta: float) -> void:
	var out := hole_distance()
	controls.hole_at = out
	if not docking.system.hole or combat.lost > 0.0:
		return
	var sun := docking.system.local("sun")
	var size := docking.system.radius("sun")
	var away := (flight.position - sun).normalized()
	for i in BlackHoles.WRECKS.size():
		var name := "wreck%d" % i
		if docking.system.sites.has(name) and flight.position.distance_to(docking.system.local(name)) < Cruise.POD_LOCK + 100.0:
			_strip(name, i)
	if out < BlackHoles.PULL:
		# Alongside a wreck you are falling with it, so it stays put while you take it.
		var dragged := -away * size * BlackHoles.PULL_SPEED / (out * out) * delta
		flight.position += dragged
		space.drag(dragged)
		if combat.message == "" and not cruise.active():
			combat.say("THE HOLE HAS YOU. CRUISE AWAY" if out < BlackHoles.LOCK else "IT IS PULLING YOU IN", 1.0)
	if out < BlackHoles.LOST and jumping <= 0.0:
		_jump(false, spat_to(), false, true)
		return
	elif out < BlackHoles.TIDES:
		controls.damage.shake(2.0)
	_read_hole(delta, out)


## Where a hole that has swallowed you spits you out: some star within 300 light years of
## it, with another in jump reach so you are not left stranded.
func spat_to() -> int:
	var here := atlas.at(economy.system)
	var second := -1
	for i in 60:
		var way := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized()
		var to := atlas.nearest(here + way * BlackHoles.SPAT_LY * pow(randf(), 1.0 / 3.0))
		if to < 0 or to == economy.system or BlackHoles.is_hole(to) or atlas.distance(economy.system, to) > BlackHoles.SPAT_LY:
			continue
		if atlas.near(atlas.at(to), Atlas.JUMP_MAX).size() > 1:
			return to
		second = to
	return second if second >= 0 else atlas.home()


## Holding the nose on the hole from close in takes its readings, once.
func _read_hole(delta: float, out: float) -> void:
	if economy.scanned.has(economy.system) or out > BlackHoles.SCAN or cruise.cruising() \
			or flight.forward().angle_to(docking.system.local("sun") - flight.position) > SCAN_AIM:
		_scan = 0.0
		return
	_scan += delta / BlackHoles.SCAN_TIME
	combat.say("READING THE HOLE %d%%" % floori(minf(_scan, 1.0) * 100.0), 0.5)
	if _scan >= 1.0:
		var name: String = atlas.star(economy.system).name
		economy.scanned[economy.system] = true
		economy.loot.append("%s DATA" % name)
		combat.say("DATA ABOARD. WORTH %d CR AT A STATION" % BlackHoles.worth(name), 5.0)
		sound.play("cleared")
		save()


## Takes what a wreck by a black hole still holds: a rare find, and parts if there is room.
func _strip(site: String, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wreck goods %d %d" % [economy.system, i])
	var find: String = Economy.LOOT[rng.randi() % Economy.LOOT.size()][0]
	economy.stripped["%d:%d" % [economy.system, i]] = true
	economy.loot.append(find)
	var parts := economy.salvage(1 + i % 2)
	docking.system.sites.erase(site)
	if cruise.target == site:
		cruise.target = "sun"
	if economy.picked == site:
		economy.picked = ""
	combat.say("%s IN THE WRECK%s" % [find, "" if parts == "" else ". " + parts], 5.0)
	sound.play("cleared")
	save()


## The cargo pods you have been asked to bring back from this system.
func _place_pods() -> void:
	docking.system.sites = {}
	docking.system.set_belt(hash("%d belt at %d" % [atlas.star_seed, economy.system]))
	docking.system.set_rings()
	_war_sites = {}
	_lay_war()
	_place_wrecks()
	for job in economy.jobs:
		if job.kind == "FETCH" and not job.done and job.system == economy.system:
			docking.system.set_site(job.pod(), job.target, job.serial, "CARGO POD")
	for body: String in docking.system.places.keys():
		_mark_sites(body)


## A job taken straight after loading a game used to be saved with no system, so it
## never paid. Its station's name tells where it belongs.
func _find_lost_jobs() -> void:
	for job in economy.jobs:
		if job.system >= 0:
			continue
		var places: Array = [economy.system] + economy.elsewhere.keys()
		job.system = economy.system
		for id: int in places:
			if atlas.ports(id).any(func(p: Dictionary) -> bool: return p.id == job.to and p.name == job.place):
				job.system = id
				break


## A job was accepted: point the GPS where it starts.
## Changes over to another ship of yours parked at this station.
func board_ship(id: int) -> String:
	var no := economy.yard.board(economy, id, combat.hull, combat.ammo)
	if no == "":
		combat.hull = economy.hull
		combat.ammo = economy.ammo
		combat.shield = 100.0
		save()
	return no


func set_job_gps(job: Economy.Job) -> void:
	set_gps(job.where(), economy.heading(job))


## SET GPS on one of your own ships or stations. A ship is kept up with as it moves.
func lead_to(thing: Dictionary) -> void:
	var path: Array = [] if thing.system == economy.system else atlas.plot(economy.system, thing.system)
	if thing.system != economy.system and path.is_empty():
		company_list.note = "OUT OF REACH FROM HERE."
		sound.play("deny")
		return
	company_list.note = ""
	var known: bool = docking.system.places.has(thing.place)
	if thing.system != economy.system:
		set_course(thing.system)
		economy.goal_system = thing.system
		economy.goal_place = thing.place
	elif known:
		pick_place(thing.place)
	elif thing.ship < 0:
		company_list.note = "IT WILL BE THERE WHEN YOU NEXT COME IN."
		sound.play("deny")
		return
	else:
		set_course(-1)
		economy.picked = ""
		_forget_goal()
	economy.follow = thing.ship
	sound.play("target")
	save()


## Moves the GPS on when the ship it is keeping up with has moved on.
func _follow_step() -> void:
	if economy.follow < 0:
		return
	for thing: Dictionary in company_list.things():
		if thing.ship != economy.follow:
			continue
		var there: bool = thing.system == economy.system
		if there and docking.system.places.has(thing.place):
			if economy.picked != thing.place:
				lead_to(thing)
		elif not there and (economy.goal_system != thing.system or economy.goal_place != thing.place):
			lead_to(thing)
		return
	economy.follow = -1      ## lost, or no longer yours


## The ships told to follow you are out there with you; docked, they wait.
func _wing_step() -> void:
	var with_you: Array = []
	if not docked:
		for ship: Market.Ship in economy.market.wing(economy.system):
			with_you.append({"id": ship.id, "name": ship.name, "faction": ship.faction,
				"miner": ship.job == Market.Job.MINER, "look": Market.look(ship)})
	combat.wing_order = economy.wing_order
	combat.set_wing(with_you, flight)
	for id in combat.wing_lost:
		var ship: Market.Ship = economy.market.ships.get(id)
		if ship != null:
			economy.market.lose(ship)
	combat.wing_lost.clear()


## Stations, outposts and gates all have ships about them in a settled system.
func _bustle_step(delta: float) -> void:
	var places := {}
	if port_real and atlas.settled(economy.system) and not combat.battle:
		for name: String in docking.system.calls():
			if docking.system.is_station(name) and not docking.system.open(name):
				continue
			places[name] = docking.system.local(name)
	bustle.ups.clear()
	for name: String in places:
		if docking.system.on_ground(name):
			var under := docking.system.local(docking.system.world_of(name))
			bustle.ups[name] = ((places[name] as Vector3) - under).normalized()
	var holder := atlas.holder(economy.system)
	bustle.posts.clear()
	if holder >= 0:
		for name: String in places:
			if name.begins_with("gate:"):
				bustle.posts[name] = GATE_GUARD
		if places.has(docking.host):
			bustle.posts[docking.host] = posted.size()
	bustle.hangar = docking.host
	bustle.who = _local_craft
	bustle.step(delta, places, flight.position, atlas.owner(economy.system), economy.trade.haulers)
	_bustle_gone()
	combat_view.traffic(bustle.ships())


func _bustle_gone() -> void:
	for ship: Traffic.Ship in bustle.gone:
		combat.drop(ship)
	bustle.gone.clear()


## Which of the holder's corvettes are posted here. Worked out when the fleets are
## looked at again, not every tick: it goes through the whole navy.
func _post() -> void:
	var holder := atlas.holder(economy.system)
	posted = [] if holder < 0 else history.garrison(holder, economy.system).filter(
		func(s: Warship) -> bool: return s.kind == Warship.Kind.CORVETTE)


## Who has place `slot` at an anchor: a local craft, or for the guard at the station
## one of the navy's corvettes posted to this system.
func _local_craft(anchor: String, slot: int, guard: bool) -> Dictionary:
	var owner := atlas.owner(economy.system)
	var row := economy.market.local_ship(economy.system, ("guard " if guard else "") + anchor, slot, owner)
	if row.is_empty() or not guard:
		return row
	row.faction = owner
	if not anchor.begins_with("gate:"):
		if slot >= posted.size():
			return {}
		row.navy = posted[slot].id
		row.name = "PATROL %d" % posted[slot].id
	else:
		row.name = "GUARD %s" % row.name.get_slice(" ", 1)
	return row


## Nobody about: you are indoors, down on a world or somewhere else.
func _bustle_clear() -> void:
	bustle.clear()
	_bustle_gone()
	combat_view.traffic([])


## The ships at the station are the market's own: they come and go as they really do.
func _port_step(delta: float) -> void:
	_port_wait -= delta
	if _port_wait > 0.0:
		return
	_port_wait = 0.5
	_sync_port()


func _sync_port(instant := false) -> void:
	if not port_real:
		return
	docking.traffic.real = true
	economy.market.player_at = economy.system
	var rows: Array = economy.market.at_port(economy.system, "kestrel") if atlas.settled(economy.system) else []
	docking.traffic.sync(rows, instant)
	var owner := atlas.owner(economy.system)
	docking.traffic.crew(func(i: int) -> Dictionary:
		return economy.market.local_ship(economy.system, "hangar", i, owner), instant)


## Warships here that are not fighting: passing through by the gates, or on guard.
func _show_fleets() -> void:
	var rows: Array = []
	var box := docking.shape().bounds
	var sites := {}
	_post()
	for row: Dictionary in history.present(economy.system, atlas):
		if row.has("fleet"):
			rows.append(_travelling(row, sites))
			continue
		var fleet := {"faction": history.sim.factions[row.power].culture, "force": row.force}
		if row.next >= 0 and docking.system.places.has("gate:%d" % row.next):
			var gate := docking.system.local("gate:%d" % row.next)
			var heading := gate - docking.mouth()
			fleet.merge({"at": gate - heading.normalized() * 900.0 + Vector3(0, 250, 0), "heading": heading})
		else:
			# On guard: round and over the station, clear of it and of the way in.
			var far := Vector2(box.size.x, box.size.z).length() / 2.0 + GUARD_OUT
			fleet.merge({"at": docking.mouth() + Vector3(box.get_center().x, box.end.y + GUARD_UP, box.get_center().z),
				"heading": Vector3.FORWARD, "round": far})
		# A guard is there ship by ship: its corvettes are flown (see _bustle_step),
		# and its bigger ships can be fought where they are.
		if row.next < 0:
			fleet.force = [0, 0, 0]
			fleet.ships = _guard_ships(row.power)
		rows.append(fleet)
	_lay_fleets(sites)
	# The besiegers stand off where the station can see them, until they come in.
	if not front.is_empty() and war_zone.system == economy.system and war_zone.besieged() \
			and not war_zone.actions().any(func(a: Dictionary) -> bool: return a.kind == "storm"):
		var at := docking.mouth() + Vector3(-2400, 800, -5200)
		rows.append({"at": at, "heading": docking.mouth() - at,
			"faction": history.sim.factions[front.att].culture, "force": front.att_ships})
	combat.set_fleets(rows)


const SEEN_SHIPS := [9, 3]          ## corvettes and big ships of a travelling fleet that can be fought
const DRAWN := [30, 8, 4]           ## and how many more are drawn around them


## A fleet passing through: a place you can fly to, by the gate it came in at and
## then by the one it is making for. Returns its ships as a row for Combat.
func _travelling(row: Dictionary, sites: Dictionary) -> Dictionary:
	var system := docking.system
	var back := "gate:%d" % row.prev
	var ahead := "gate:%d" % row.next
	# At its target it makes for the station.
	if not system.places.has(ahead) or (row.target == economy.system and not row.gathering):
		ahead = "kestrel"
	if not system.places.has(back):
		back = "kestrel" if ahead != "kestrel" else ahead
	var by := back if row.frac < 0.5 and not row.gathering and back != ahead else ahead
	var other := ahead if by == back else back
	var name := "fleet:%d" % row.fleet
	var toward := system.local(other) - system.local(by)
	if by == ahead:
		toward = -toward
	toward = Vector3.FORWARD if toward.length() < 1.0 else toward.normalized()
	var out := (toward if by == back else -toward) * 1500.0 + Vector3(0, 300, 0)
	var what: String = ["FLEET", "RELIEF", "SHIPS GOING HOME"][row.kind]
	sites[name] = [{"by": by, "offset": PackedFloat64Array([out.x, out.y, out.z])}, "%s %s" % [side_name(row.power), what]]
	if not system.sites.has(name) or system.sites[name].by != by:
		if system.anchor == name:
			_shift(system.reframe("sun"))
		system.sites[name] = sites[name][0]
		StarSystem.NAMES[name] = sites[name][1]
	if not _seen_fleets.has(row.fleet):
		_seen_fleets[row.fleet] = true
		if not row.gathering and row.frac < 0.25 and row.prev >= 0:
			combat.say("%s HAS COME THROUGH A GATE" % sites[name][1], 5.0)
	var fleet := history.campaign.fleet(row.fleet)
	var ships: Array = []
	var force: Array = row.force.duplicate()
	var taken := [0, 0]
	for ship: Warship in fleet.hulls:
		var big := int(ship.kind > 0)
		if taken[big] < SEEN_SHIPS[big]:
			taken[big] += 1
			force[ship.kind] -= 1
			ships.append({"id": ship.id, "power": row.power, "size": ship.kind, "key": "", "march": row.fleet})
	for kind in 3:
		force[kind] = mini(force[kind], DRAWN[kind])
	return {"faction": history.sim.factions[row.power].culture, "force": force, "ships": ships,
		"at": system.local(name), "heading": toward, "round": 600.0}


## Takes away the places of fleets that have moved on.
func _lay_fleets(sites: Dictionary) -> void:
	var system := docking.system
	for name: String in _fleet_sites:
		if sites.has(name):
			continue
		if system.anchor == name:
			_shift(system.reframe("sun"))
		system.sites.erase(name)
		if cruise.target == name:
			if cruise.active():
				cruise.drop(flight)
			cruise.target = "sun"
		if economy.picked == name:
			economy.picked = ""
	_fleet_sites = sites


## The direction from `at` to the gate a side leaves by: towards `home`, or towards
## its capital. Zero if there is none.
func _way_out(power: int, home: int, at: Vector3) -> Vector3:
	var to: int = home if home >= 0 else history.sim.factions[power].capital
	if not atlas.settled(economy.system) or to == economy.system:
		return Vector3.ZERO
	var way := atlas.route(economy.system, to)
	if way.is_empty() or not docking.system.places.has("gate:%d" % way[0]):
		return Vector3.ZERO
	return (docking.system.local("gate:%d" % way[0]) - at).normalized()


## Whether a fleet is one there is word of: gathering, on its way or arrived.
func _known_fleet(id: int) -> bool:
	var fleet := history.campaign.fleet(id)
	return fleet != null and fleet.out != 0.0 and economy.clock >= fleet.out - Campaign.GATHER


## Where a side's ships for this fight are gathering, if they have not yet left.
func _gathering(id: int, side: int) -> String:
	for f: GalaxySim.Fleet in history.sim.fleets + history.sim.columns:
		var ours := (f.id == id and f.faction == side) or (f.kind == GalaxySim.RELIEF and f.helps == id and f.faction == side)
		if ours and f.from < history.sim.map.stars.size() and (economy.clock < f.out
				or (f.kind == GalaxySim.RELIEF and history.campaign.where(f, economy.clock).prev < 0)):
			return atlas.star(f.from).title().to_upper()
	return ""


## Word of a fleet setting out close by reaches you at once.
func _warn() -> void:
	for w: Dictionary in history.campaign.warnings:
		var fleet := history.campaign.fleet(w.fleet)
		if fleet == null or history.hops(economy.system, w.star) > 3:
			continue
		var minutes := maxi(roundi((fleet.land - economy.clock) / 60.0), 1)
		combat.say("%s FLEET HEADING FOR %s. %d MIN" % [side_name(w.power),
			"THIS SYSTEM" if w.star == economy.system else atlas.star(w.star).title().to_upper(), minutes], 6.0)
		if w.star == economy.system:
			sound.play("warning")
	history.campaign.warnings.clear()


## A war contract pays half as much again to a pilot who flew with the fleet.
func _fly_along() -> void:
	for job in economy.jobs:
		if job.kind != "WAR" or job.along:
			continue
		for name: String in _fleet_sites:
			var f := history.campaign.fleet(int(name.get_slice(":", 1)))
			if f == null or f.faction != job.size or not (f.id == job.serial or (f.kind == GalaxySim.RELIEF and f.helps == job.serial)):
				continue
			if docked or economy.clock < f.out or flight.position.distance_to(docking.system.local(name)) < ALONG_REACH:
				job.along = true
				job.pay = roundi(job.pay * 1.5)
				combat.say("FLYING WITH THE FLEET. PAY %d CR" % job.pay, 5.0)
				break


## Ships a fleet has sent after you turn up wherever you can be reached.
func _hunt_step(delta: float) -> void:
	var column := history.campaign.hunters()
	if column == null or docked or combat.lost > 0.0 or combat.battle or cruise.cruising() or jumping > 0.0:
		return
	if combat.pirates.any(func(p: Combat.Pirate) -> bool: return p.march == column.id):
		_hunt_wait = 20.0
		return
	_hunt_wait -= delta
	if _hunt_wait > 0.0 or combat.fighting():
		return
	var power: Faction = history.sim.factions[column.faction]
	combat.spawn_hunters(flight, power.culture, column.faction, column.id,
		column.hulls.map(func(s: Warship) -> int: return s.id))
	combat.say("%s HUNTERS ON YOUR TAIL" % side_name(column.faction), 5.0)
	sound.play("warning")


## You have fired on a fleet on its way.
func _fire_on_fleet(p: Combat.Pirate) -> void:
	var fleet := history.campaign.fleet(p.march)
	if fleet == null or fleet.kind == GalaxySim.HUNT:
		return
	if p.charged:
		return
	if p.hits < Law.WARNING and p.alive():
		combat.say("%s: CEASE FIRE!" % p.name)
		return
	var shown: Array = []
	for other in combat.guards:
		if other.march == p.march:
			other.charged = true
			shown.append(other.navy)
	economy.law.like(p.faction, -10.0)
	history.campaign.hunt(fleet, economy.system, shown)
	_hunt_wait = 2.0
	combat.say("%s FLEET: YOU WILL PAY FOR THAT" % side_name(fleet.faction), 5.0)
	sound.play("warning")
	save()


## The frigates and capital ships of a power that are on watch here. One that has
## been lost leaves a place empty until the market has it replaced.
func _guard_ships(power: int) -> Array:
	var out: Array = []
	var posted_here := history.garrison(power, economy.system)
	for kind: int in [Warship.Kind.FRIGATE, Warship.Kind.CAPITAL]:
		var ships := posted_here.filter(func(s: Warship) -> bool: return s.kind == kind)
		var free: Array = []
		for slot in ships.size():
			var row := economy.market.local_ship(economy.system, "warship %d" % kind, slot, power)
			if not row.is_empty():
				free.append(row.key)
		for i in free.size():
			out.append({"id": ships[i].id, "power": power, "size": kind, "key": free[i]})
	return out


## Scanning a world, or picking up a pod, while flying by hand.
func _jobs_step(delta: float) -> void:
	if cruise.cruising() or combat.lost > 0.0:
		return
	for job in economy.jobs:
		if job.done or job.system != economy.system:
			continue
		if job.kind == "SCAN" and docking.system.places.has(job.target):
			var at := cruise.centre(job.target)
			if flight.position.distance_to(at) > cruise.lock_of(job.target) * SCAN_REACH \
					or flight.forward().angle_to(at - flight.position) > SCAN_AIM:
				continue
			job.progress = minf(job.progress + delta / SCAN_TIME, 1.0)
			combat.say("SCANNING %d%%" % floori(job.progress * 100.0), 0.5)
			if job.progress >= 1.0:
				economy.goal_met(job)
		elif job.kind == "FETCH" and docking.system.sites.has(job.pod()):
			if flight.position.distance_to(docking.system.local(job.pod())) < POD_REACH:
				# Stop measuring from the pod before it goes.
				if docking.system.anchor == job.pod():
					_shift(docking.system.reframe(job.target))
				docking.system.sites.erase(job.pod())
				economy.goal_met(job)


## Tells the pilot a goal is met, and points the GPS back at whoever pays.
func _finished_jobs() -> void:
	while not economy.finished.is_empty():
		var job: Economy.Job = economy.finished.pop_front()
		var there := economy.heading(job)
		set_gps(job.where(), there)
		var what: String = {"SCAN": "SCAN COMPLETE", "FETCH": "POD ABOARD", "MINE": "ORDER DUG", "CHART": "CHARTED"}.get(job.kind, "HUNT DONE")
		combat.say("%s. RETURN TO %s" % [what, StarSystem.NAMES.get(there, "THE STATION")], 5.0)
		sound.play("cleared")
		save()


## Sets where the gates are to take you; -1 for nowhere.
func set_course(to: int) -> void:
	economy.follow = -1
	# A new course takes over from a place picked earlier.
	if economy.goal_system != to and (to >= 0 or economy.goal_system != economy.system):
		_forget_goal()
	if to >= 0:
		economy.picked = ""
	stop_charging()
	economy.course = to
	star_map.course = to
	_show_course()
	if to >= 0 and cruise.active() and cruise.target != "distress":
		cruise.target = economy.usual_course()
	if to >= 0:
		combat.say("COURSE SET. FIND THE GATE")
	save()


func _show_course() -> void:
	star_map.here = economy.system
	star_map.course = economy.course
	star_map.fuel = economy.fuel
	var path: Array = atlas.plot(economy.system, economy.course) if economy.course >= 0 else []
	economy.by_gate = not path.is_empty() and atlas.gates(economy.system).has(path[0])
	controls.jump_ly = 0.0
	controls.jump_aim = Vector3.ZERO
	controls.jump_name = ""
	controls.sling_ly = 0.0
	controls.course_text = ""
	economy.next_gate = "gate:%d" % path[0] if economy.by_gate else ""
	if path.is_empty():
		return
	var name: String = atlas.star(path[0]).title().to_upper()
	var legs := atlas.jumps_about(economy.system, economy.course) if atlas.long_way(economy.system, economy.course) else path.size()
	if economy.by_gate:
		controls.course_text = "GATE TO %s  (%d)" % [name, legs]
	else:
		controls.jump_ly = atlas.distance(economy.system, path[0])
		# A star is too far off to move as you fly: its direction is the galaxy's own.
		controls.jump_aim = (atlas.at(path[0]) - atlas.at(economy.system)).normalized()
		controls.jump_name = name
		if docking.system.hole and sling_to() >= 0:
			controls.sling_ly = atlas.distance(economy.system, sling_to())
		controls.course_text = "JUMP TO %s  (%d)" % [name, legs]


## Into a ring, or the jump drive. A ring leads where it leads; `through` says which.
## The drive follows the course: line up with the star, and it spools up before it fires.
func start_jump(by_gate := true, through := -1) -> void:
	var path := atlas.plot(economy.system, economy.course) if economy.course >= 0 else []
	if through >= 0:
		path = [through]
	if path.is_empty() or jumping > 0.0:
		return
	if by_gate:
		_jump(true, path[0])
		return
	if charging > 0.0:
		stop_charging("JUMP DRIVE STOPPED")
		return
	controls.fuel = economy.fuel
	var no := controls.jump_blocked()
	if no != "":
		combat.say(no)
		sound.play("deny")
		return
	charging = CHARGE_TIME
	controls.charging = charging
	# In super cruise the nose has to stay on the star, so the autopilot lets go.
	if cruise.active():
		cruise.autopilot = false
		if cruise.cruising():
			flight.throttle = (Cruise.HOLD_LOW + Cruise.HOLD_HIGH) / 2.0
	sound.play("arm")


func stop_charging(why := "") -> void:
	if charging <= 0.0:
		return
	charging = 0.0
	controls.charging = 0.0
	if why != "":
		combat.say(why)
		sound.play("disarm")


## The drive winds up while the nose stays on the star, then fires.
func _charge(delta: float) -> void:
	if charging <= 0.0:
		return
	if docking.inside or docking.cleared:
		stop_charging("JUMP DRIVE STOPPED")
		return
	var no := controls.jump_blocked(Controls.HOLD)
	if no != "":
		stop_charging(no)
		return
	var before := ceili(charging)
	charging = maxf(charging - delta, 0.0)
	controls.charging = charging
	if charging > 0.0:
		if ceili(charging) != before:
			sound.play("click", 0.8, 1.0 + (CHARGE_TIME - charging) * 0.12)
			Input.vibrate_handheld(30)
		return
	var path := atlas.plot(economy.system, economy.course) if economy.course >= 0 else []
	if path.is_empty() or atlas.gates(economy.system).has(path[0]):
		return
	var far := sling_to() if hole_distance() < BlackHoles.SLING else -1
	_jump(false, path[0] if far < 0 else far, far >= 0)


## Where a slingshot round a black hole would throw you: far along the way to your course,
## or -1 if an ordinary jump goes as far.
func sling_to() -> int:
	if economy.course < 0:
		return -1
	var here := atlas.at(economy.system)
	var way := atlas.at(economy.course) - here
	if way.length() <= Atlas.JUMP_MAX:
		return -1
	if way.length() <= BlackHoles.SLING_LY:
		return economy.course
	var to := atlas.nearest(here + way.normalized() * BlackHoles.SLING_LY)
	return -1 if to == economy.system else to


## The tunnel plays while the other side is got ready.
func _jump(by_gate: bool, to: int, slung := false, swallowed := false) -> void:
	stop_charging()
	if not by_gate and not swallowed:
		# The hole does the carrying: a slingshot burns no more than the longest jump.
		var ly := Atlas.JUMP_MAX if slung else atlas.distance(economy.system, to)
		if ly > economy.fuel:
			combat.say("NOT ENOUGH FUEL")
			sound.play("deny")
			return
		economy.fuel -= ly
	_by_gate = by_gate
	jump_to = to
	jumping = JUMP_TIME
	controls.jumping = jumping
	_cruise_on = by_gate and cruise.cruising()
	_cruise_steering = cruise.autopilot
	cruise.stop()
	controls.release_all()
	controls.set_armed(false)
	controls.hunting = false
	combat.leave()
	if meeting != null:
		_end_meeting()
	patrol_due = -1.0
	_ambush_due = false
	combat.say("SWALLOWED BY THE HOLE" if swallowed else "%s TO %s" % ["GATE TRANSIT" if by_gate else "SLINGSHOT" if slung else "JUMPING", atlas.star(jump_to).title().to_upper()], JUMP_TIME)
	sound.play("launch")
	Input.vibrate_handheld(200)


## Out of the other ring, or out of the jump beside the sun.
func _come_out() -> void:
	var from := economy.system
	if atlas.settled(jump_to):
		economy.last_settled = jump_to
	atlas.extra = economy.outposts.duplicate(true)
	_name_places(jump_to)
	if economy.goal_system == from:
		_forget_goal()
	economy.travel(jump_to)
	economy.port = "kestrel"
	if economy.course == economy.system:
		economy.course = -1
	_dress_system()
	if not _by_gate:
		_beside_sun()
		_arrived()
		return
	var gate := "gate:%d" % from
	_shift(docking.system.reframe(gate))
	# Out of the ring that leads back, nose towards the station.
	var out := docking.system.local("kestrel").normalized()
	flight.position = docking.system.local(gate) + out * 160.0
	flight.basis = Basis.looking_at(out)
	flight.throttle = 0.5
	flight.velocity = out * flight.throttle * flight.top_speed
	_arrived()
	if _cruise_on:
		_cruise_on = false
		# If the way on is a jump by drive, the autopilot leaves the lining up to you.
		cruise.carry_on(flight, economy.usual_course(), _cruise_steering and controls.jump_ly <= 0.0)


func _arrived() -> void:
	_show_course()
	var fleets := "" if front.is_empty() else ". WAR FLEETS HERE"
	if front.is_empty() and war_zone.system == economy.system and not war_zone.actions().is_empty():
		fleets = ". FIGHTING HERE"
	if docking.system.hole and docking.system.sites.keys().any(func(n: String) -> bool: return n.begins_with("wreck")):
		fleets += ". WRECKS ON NAV"
	combat.say("ARRIVED: %s%s" % [atlas.star(economy.system).title().to_upper(), fleets], 5.0)
	sound.play("cleared")
	controls.damage.shake(4.0)
	save()


## Just outside the sun's pull, nose towards the planet.
func _beside_sun() -> void:
	_shift(docking.system.reframe("sun"))
	var out := (docking.system.local("planet") - docking.system.local("sun")).normalized()
	# Never right on top of a dead star a few kilometres across.
	var far := maxf(cruise.lock_of("sun"), DEAD_STAR_ROOM)
	if docking.system.hole:
		far = docking.system.radius("sun") * BlackHoles.ARRIVE
	flight.position = docking.system.local("sun") + out * far
	flight.basis = Basis.looking_at(out)
	flight.throttle = 0.5
	flight.velocity = out * flight.throttle * flight.top_speed


## A saved game that was left out in the wild goes on from beside that sun.
func _at_sun() -> void:
	docked = false
	hangar.close()
	docking.phase = Docking.Phase.FREE
	docking.inside = false
	docking.leaving = false
	docking.cleared = false
	_ambush_due = false
	_beside_sun()
	_arrived()


## A tug takes you back to the last settled system, for a price.
func rescue() -> void:
	var paid := economy.pay(Economy.RESCUE_PRICE)
	_back_to_settled()
	_parked(["A TUG BROUGHT YOU IN.", "IT COST %d CR." % paid, "THE TANK IS FULL."])


## Parks you at the station of the last settled system, wherever you are now.
func _back_to_settled() -> void:
	if economy.system != economy.last_settled:
		var to := economy.last_settled
		atlas.extra = economy.outposts.duplicate(true)
		_name_places(to)
		economy.travel(to)
		_dress_system()
	economy.fuel = Economy.TANK
	cruise.stop()
	combat.leave()
	_shift(docking.system.reframe("kestrel"))
	docking.park(flight, "kestrel")
	economy.port = "kestrel"
	economy.look()
	_show_course()


## Drawing fuel from the sun, close in.
func _scoop(delta: float) -> void:
	if not economy.scoopable or economy.fuel >= Economy.TANK or cruise.cruising():
		return
	if flight.position.distance_to(docking.system.local("sun")) > docking.system.scoop_range():
		return
	economy.fuel = minf(economy.fuel + SCOOP_RATE * delta, Economy.TANK)
	combat.say("SCOOPING FUEL %d" % roundi(economy.fuel), 0.5)
	controls.damage.shake(0.6)
	if economy.fuel >= Economy.TANK:
		combat.say("TANK FULL")
		sound.play("cleared")
		save()


## Is the ship at the ring, and does it have somewhere to go?
func _gate() -> void:
	if cruise.cruising() or combat.lost > 0.0:
		return
	for gate: String in docking.system.gates():
		var distance := flight.position.distance_to(docking.system.local(gate))
		if distance < GATE_CATCH:
			start_jump(true, int(gate.get_slice(":", 1)))
			return
		if distance < 600.0 and combat.message == "":
			combat.say("THE %s. FLY THROUGH" % StarSystem.NAMES[gate])


## How far to the nearest gate.
func gate_distance() -> float:
	var best := INF
	for gate: String in docking.system.gates():
		best = minf(best, flight.position.distance_to(docking.system.local(gate)))
	return best


## Settlers next door have finished: the gate to them is there at once.
func _new_gates() -> void:
	var system := docking.system
	var missing := atlas.gates(economy.system).filter(
		func(other: int) -> bool: return not system.places.has("gate:%d" % other))
	if missing.is_empty():
		return
	for p: Dictionary in atlas.layout(economy.system):
		if p.kind == "gate" and not system.places.has(p.name):
			system.add(p)


## The galaxy's months go by; parked, you hear what has arrived.
func _galaxy_step(delta := 0.0) -> void:
	history.player_at = economy.system
	var moved := history.advance(economy.clock)
	_new_gates()
	history.tharn.pilot_at = economy.system
	history.tharn.carried = economy.loot.has(Tharn.RELIC)
	_tharn_events(history.tharn.step(economy.clock, combat.battle and fighting_for.has("tharn")))
	if moved:
		var holder := atlas.holder(economy.system)
		if holder != _holder:
			_holder = holder
			history.witness(economy.system)
			_name_places(economy.system)
			combat.say("%s NOW HOLDS THIS SYSTEM" % atlas.power(economy.system).to_upper(), 6.0)
			sound.play("warning")
	if delta > 0.0 and jumping <= 0.0:
		_war_step(delta)
		_hunt_step(delta)
	if docked:
		_war_wait -= get_physics_process_delta_time()
		if _war_wait <= 0.0:
			_war_wait = 1.0
			_update_war()
	if docked and history.hear(economy.system if atlas.settled(economy.system) else economy.last_settled, economy.clock) > 0:
		hangar.news_changed()


## The war here goes on whether you are flying, docked or down on a world.
func _war_step(delta: float) -> void:
	if not combat.battle:
		war_zone.engaged = -1
	if war_zone.system != economy.system:
		return
	var events := war_zone.step(delta)
	if not events.is_empty():
		_war_events(events)
		# Who holds the system is only known once the galaxy has caught up with it.
		if events.any(func(e: Dictionary) -> bool: return e.what == "decided"):
			_lay_war()
		else:
			_update_war()
	# Parked in a station under attack, you feel it.
	if docked:
		_shelling -= delta
		if _shelling <= 0.0:
			_shelling = randf_range(2.0, 6.0)
			if war_zone.actions().any(func(a: Dictionary) -> bool: return a.place == economy.port and (a.kind == "assault" or a.kind == "storm")):
				sound.play("boom", 0.25, 0.7)
				controls.damage.shake(1.5)


func save() -> void:
	economy.history = history.pack(economy.clock, Time.get_unix_time_from_system())
	economy.hull = combat.hull
	economy.ammo = combat.ammo
	_upgrades()
	economy.save(save_path)


func _upgrades() -> void:
	var ship := economy.ship_stats()
	combat.gun_power = ship.power
	combat.guns = ship.guns
	combat.shield_power = ship.shield
	combat.taken = ship.taken
	combat.size_class = ship["class"]
	controls.cockpit(Shipyard.cockpit(economy.yard.own))


func _volumes() -> void:
	sound.effects_volume = tuning.values["sound"] / 10.0
	sound.music_volume = tuning.values["music"] / 10.0


## Parked on a pad: the station menu opens, and the hangar carries on outside.
func dock(at := "kestrel") -> void:
	if history.campaign.hunters() != null:
		history.campaign.call_off()
		combat.say("THE HUNTERS GIVE UP", 4.0)
	# The outpost is far off: measure from the place we are parking at.
	_shift(docking.system.reframe(at))
	if docking.system.on_ground(at):
		var body: String = docking.system.places[at].parent
		flight.position = docking.system.local(at)
		space.landfall.leave(flight)
		_shift(space.landfall.enter(docking.system, body, flight.position, surface_of(body)))
	docking.park(flight, at)
	economy.port = at
	economy.look()
	_parked()


func _parked(news: Array = []) -> void:
	_station_takes_over()
	docked = true
	_ambush_due = false
	if history.tharn.recording:
		var said := history.tharn.warn(economy.clock)
		if said != "":
			economy.credits += Tharn.REWARD
			news = news + [said, "THEY PAY %d CR FOR IT." % Tharn.REWARD]
	history.hear(economy.system, economy.clock)
	save()
	hangar.open(news)
	_look(0.0)


## The pad lets go; the ship is yours again once it has lifted clear.
func launch() -> void:
	if docking.phase != Docking.Phase.PARKED:
		return
	docked = false
	_ambush_due = true
	_ambush_at = rng.randf_range(AMBUSH_NEAR, AMBUSH_FAR)
	economy.look()
	save()
	sound.play("launch")
	docking.release(flight)
	hangar.close()
	combat.say("PAD RELEASED")


## Guns away and hands off: the station does not allow either.
func _station_takes_over() -> void:
	cruise.stop()
	controls.release_all()
	controls.tuning_open = false
	controls.set_armed(false)
	combat.leave()
	patrol_due = -1.0
	controls.card_time = 0.0
	controls.hunting = false
	controls.damage.clear()
	controls.flash = 0.0
	if meeting != null:
		_end_meeting()


func _look(delta: float) -> void:
	space.station.update(delta)
	space.advance(flight, delta)
	_redraw_cockpit()


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	controls.size = size
	hangar.size = size
	star_map.size = size
	system_map.size = size
	place_list.size = size
	job_list.size = size
	company_list.size = size
	if debug != null:
		debug.size = size
	var view := controls.view_rect()
	_screen.position = view.position
	_screen.size = view.size
	_view.size = Vector2i(RETRO_WIDTH, roundi(RETRO_WIDTH * view.size.y / view.size.x))
	# Keep the readouts below a camera notch.
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var inset: float = safe.position.y * size.y / screen.y if OS.has_feature("mobile") and screen.y > 0 else 0.0
	if not is_equal_approx(inset, controls.top_inset):
		controls.top_inset = inset


## Everything in the sky moves with the calendar. It is counted on frame by frame, so it
## runs smoothly, and catches up after the game has been put away.
func _turn_sky(delta: float) -> void:
	sky_time += delta * sky_rate
	var now: float = today.call()
	if now - sky_time > 5.0:
		sky_time = now
	docking.system.time = sky_time


## A map over the whole screen: nothing under it need be drawn.
func map_covers() -> bool:
	return star_map.shown or system_map.shown


func _redraw_cockpit() -> void:
	if not map_covers():
		controls.queue_redraw()


func _physics_process(delta: float) -> void:
	# The world goes on under a map, but is not drawn: it would be wasted work.
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if map_covers() else SubViewport.UPDATE_ALWAYS
	star_map.visible = not system_map.shown
	controls.tick(delta)
	_volumes()
	economy.tick(delta)
	for ship: Market.Ship in economy.market.fallen:
		combat.say("YOUR %s IS LOST, CAPTAIN %s WITH IT" % [ship.name, ship.captain], 6.0)
	economy.market.fallen.clear()
	_galaxy_step(delta)
	_turn_sky(delta)
	_traffic_news()
	star_map.fuel = economy.fuel
	star_map.stranded = economy.wild and not economy.scoopable and economy.fuel < Atlas.JUMP_MAX
	controls.fuel = economy.fuel
	# A jump by drive has no place here to point at: the map names the star instead.
	controls.gps_far = atlas.star(economy.course).title().to_upper() if economy.gps_here() == "" else ""
	if jumping > 0.0:
		jumping -= delta
		controls.jumping = jumping
		if jumping <= 0.0:
			_come_out()
		combat.fade_message(delta)
		_stop_mining(delta)
		sound.engine(true, 1.6, 1.0, false)
		controls.sway.tick(delta, flight.basis)
		space.advance(flight, delta)
		_redraw_cockpit()
		return
	if docked:
		economy.notes.clear()
	controls.active = docking.phase == Docking.Phase.FREE
	if docking.phase != Docking.Phase.FREE:
		stop_charging()
		docking.land = space.landfall
		_stop_mining(delta)
		_station_step(delta)
		_promote()
		# Coming in and leaving, the station turns the ship; parked, all is still.
		if docking.phase == Docking.Phase.PARKED:
			controls.sway.clear()
		else:
			controls.sway.tick(delta, flight.basis)
		return
	# Two pips in the engines is the handling you set in TUNE.
	flight.boost = (0.7 + 0.15 * controls.power[2]) * economy.ship_stats().speed
	var land := space.landfall
	if land.active() and (land.stale(docking.system, flight) or land.altitude() > land.surface.radius * Landfall.LEAVE):
		land.leave(flight)
	if land.active():
		land.before(docking.system, flight)
	else:
		_shift(docking.system.keep(flight.position, cruise.target if cruise.active() else ""))
	var drive := ""
	if hop.active and not land.active():
		hop.stop()
	if hop.active:
		if hop.step(delta, land, docking.system, flight):
			combat.say("DOWN BY %s" % StarSystem.NAMES[hop.place])
			sound.play("cleared")
	elif not controls.tuning_open or not cruise.cruising():
		drive = cruise.step(delta, flight)
	if drive == "engaged":
		sound.play("launch")
		controls.damage.shake(3.0)
		Input.vibrate_handheld(80)
	elif drive == "overshot":
		combat.say("OVERSHOT. COME ROUND", 4.0)
		sound.play("warning")
		controls.damage.shake(3.0)
		Input.vibrate_handheld(120)
	elif drive == "through":
		_reached(cruise.target)
		start_jump(true, int(cruise.target.get_slice(":", 1)))
		return
	elif drive == "arrived":
		# Over a city or a camp the course stays up until you have set down.
		if not docking.system.on_ground(cruise.target):
			_reached(cruise.target)
		_dropped("ARRIVING AT %s" % StarSystem.NAMES[cruise.target])
	elif not cruise.cruising() and not hop.active:
		flight.step(delta)
	if not hop.active:
		_fly_low(land)
	var bump := docking.step(delta, flight)
	match bump:
		"taken":
			_station_takes_over()
			sound.play("cleared")
		"exited":
			combat.say("CLEAR OF %s" % Economy.PORT_NAMES[economy.port])
		"slow down":
			if controls.flash <= 0.0 and combat.message == "":
				combat.say("SLOW TO %d" % roundi(Docking.DOCK_SPEED))
		"bumped", "shut", "fast":
			if controls.flash <= 0.0:
				Input.vibrate_handheld(60)
				sound.play("bump")
				economy.jolt()
				if bump != "bumped":
					sound.play("deny")
				if bump == "shut":
					combat.say("REQUEST DOCK FIRST")
				elif bump == "fast":
					combat.say("TOO FAST TO DOCK")
			controls.flash = maxf(controls.flash, 0.6)
	space.station.update(delta)
	if space.advance(flight, delta):
		if controls.flash <= 0.0:
			Input.vibrate_handheld(60)
			sound.play("bump")
			controls.damage.shake(5.0)
			economy.jolt()
		controls.flash = 1.0
	_mine(delta)
	if not docking.inside and not controls.tuning_open:
		_explore_step(delta)
	if docking.inside or land.active():
		_bustle_clear()
	if docking.inside:
		cruise.stop()
		# No fighting indoors, and pirates do not follow you in.
		if combat.fighting() or combat.countdown >= 0.0 or controls.armed or not combat.civilians.is_empty():
			controls.set_armed(false)
			combat.leave()
		combat.fade_message(delta)
	elif land.active():
		# No fighting down by a world yet: whoever it was stays up in space.
		if combat.fighting() or combat.countdown >= 0.0 or controls.armed or not combat.civilians.is_empty():
			controls.set_armed(false)
			combat.leave()
		combat.fade_message(delta)
		_survey_step(delta)
		_search_step(delta)
		_jobs_step(delta)
		_charge(delta)
	elif not controls.tuning_open:
		# The fight waits while the tuning panel is open.
		_bustle_step(delta)
		combat.watch(space.docking.traffic, docking.mouth(), delta, bustle.ships())
		combat.patrol(delta)
		_meet()
		_war(delta)
		_tharn_near()
		_burn_fuse(delta)
		_far_battle()
		_police(delta)
		combat.step(delta, flight, controls.firing, controls.power, space.obstacles())
		combat_view.advance(combat, delta, flight.position)
		_feel()
		_trouble()
		_gate()
		_scoop(delta)
		_black_hole(delta)
		_survey_step(delta)
		_search_step(delta)
		_jobs_step(delta)
		_charge(delta)
	_finished_jobs()
	_promote()
	_follow_step()
	_wing_step()
	if not economy.market.notices.is_empty() and combat.message == "":
		combat.say(economy.market.notices.pop_front(), 5.0)
		sound.play("warning")
	_port_step(delta)
	if not economy.notes.is_empty() and combat.message == "":
		combat.say(economy.notes.pop_front())
	sound.mood = "hangar" if docking.inside else ("fight" if combat.fighting() else "flight")
	var pace := minf(cruise.speed / 6000.0, 1.0) + 0.6 if cruise.cruising() else minf(flight.velocity.length() / flight.top_speed, 1.6)
	sound.engine(not controls.tuning_open, pace, flight.throttle, flight.drifting)
	controls.damage.tick(delta, combat, sound)
	controls.sway.tick(delta, flight.basis)
	space.camera.transform.basis *= controls.damage.camera_shake()
	controls.flash = maxf(controls.flash - delta * 2.5, 0.0)
	_redraw_cockpit()


## Cutting and scooping among the rocks of a belt or a ring.
func _mine(delta: float) -> void:
	var where := {} if docking.inside or space.landfall.active() \
		else Mining.field(docking.system, flight.position, cruise.cruising())
	var mining := space.mining
	mining.reach = Ranks.LASER_REACH if economy.gear.has("MINE") else Mining.REACH
	mining.cool = Ranks.LASER_COOL if economy.gear.has("MINE") else Mining.COOL
	var hot := mining.overheated
	for event: String in mining.step(delta, flight, economy, where, controls.lasing and controls.mine_shown()):
		match event.get_slice(":", 0):
			"struck":
				if controls.flash <= 0.0:
					Input.vibrate_handheld(60)
					sound.play("bump")
					controls.damage.shake(5.0)
					economy.jolt()
				controls.flash = 1.0
			"found":
				combat.say("%d RICH ROCKS" % mining.rich().size(), 3.0)
				sound.play("target")
			"cut":
				sound.play("spark")
			"spent":
				combat.say("THAT VEIN IS CUT OUT", 2.0)
			"overheated":
				combat.say("LASER OVERHEATED", 2.5)
				sound.play("warning")
				controls.damage.shake(3.0)
				Input.vibrate_handheld(80)
			"got":
				var good := int(event.get_slice(":", 1))
				economy.dug(good)
				combat.say("+1 %s  HOLD %d/%d" % [Economy.GOODS[good][0], economy.used(), economy.hold()], 1.5)
				sound.play("scoop")
				save()
			"full":
				if combat.message == "":
					combat.say("YOUR HOLD IS FULL", 2.0)
					sound.play("deny")
	if hot and not mining.overheated and mining.active:
		sound.play("click")
	sound.laser(mining.cutting and not controls.tuning_open, mining.heat)


## Tells the pilot of a new title: on the glass, or by the dock chief when parked.
func _promote() -> void:
	if economy.promotions.is_empty() or (not docked and combat.message != ""):
		return
	var title: String = economy.promotions.pop_front()
	if docked:
		hangar.promoted(title)
	else:
		combat.say("NEW RANK: %s" % title, 5.0)
	sound.play("cleared")
	save()


## Docked, jumping or otherwise away from it all: the rocks are left behind.
func _stop_mining(delta: float) -> void:
	space.mining.step(delta, flight, economy, {}, false)
	sound.laser(false)


## Near a solid world the ship goes round with it, and its ground is what stops you.
## Everything else is kept off by an unseen floor.
func _fly_low(land: Landfall) -> void:
	if land.active():
		if cruise.cruising():
			land.leave(flight)
		else:
			land.after(docking.system, flight)
			if land.struck > 5.0 and controls.flash <= 0.0:
				Input.vibrate_handheld(60)
				sound.play("bump")
				controls.damage.shake(clampf(land.struck / 30.0, 1.0, 5.0))
				if land.struck > 60.0:
					economy.jolt()
					controls.flash = 0.8
			return
	elif not cruise.cruising() and not docking.inside:
		var body := Landfall.find(docking.system, flight.position)
		if body != "":
			_shift(land.enter(docking.system, body, flight.position, surface_of(body)))
			return
	var under := docking.system.hold_off(flight)
	if under != "" and controls.flash <= 0.0:
		combat.say("TOO LOW OVER %s" % StarSystem.NAMES[under])
		controls.flash = 0.6
		sound.play("deny")


## Positions are now measured from somewhere else: move everything near the ship along.
func _shift(by: Vector3) -> void:
	if by == Vector3.ZERO:
		return
	flight.position += by
	var convoy: Array = [combat.convoy] if combat.convoy != null else []
	for list in [combat.pirates, combat.shots, combat.missiles, convoy]:
		for thing in list:
			thing.position += by
	combat.shift_war(by)
	space.shift(by)
	for child in combat_view.get_children():
		(child as Node3D).position += by


## The GPS has done its job once you get to the place picked.
func _reached(place: String) -> void:
	if place != economy.picked:
		return
	economy.follow = -1
	economy.picked = ""
	if economy.goal_system == economy.system:
		_forget_goal()


## Out of cruise and back to ordinary flying.
func _dropped(message: String) -> void:
	sound.play("cleared")
	controls.damage.shake(4.0)
	Input.vibrate_handheld(60)
	combat.say(message)


## Pirates on the run between the two places, and what happens when they win.
func _trouble() -> void:
	if _towing:
		# The escape pod is picked up and taken back to Kestrel.
		if combat.lost <= 0.0:
			_towing = false
			_back_to_settled()
			var news := ["WE PICKED UP YOUR POD.", "INSURANCE GAVE YOU A NEW HULL.", "THE CARGO IS GONE."]
			if economy.law.wanted():
				news[2] = "CARGO GONE, BOUNTY PAID: %d" % economy.settle_fine()
			_place_pods()
			_parked(news)
		return
	var home := flight.position.distance_to(docking.mouth())
	var away := flight.position.distance_to(docking.picket())
	# Close to a station, pirates stay away. Armed, they find you once you are clear of it.
	if combat.battle:
		return
	if home < PATROLLED.kestrel or away < PATROLLED.picket or gate_distance() < PATROLLED.gate:
		if combat.ambush == 0:
			combat.countdown = -1.0
	elif controls.armed and controls.hunting:
		# Looking for a fight: whoever is really out here.
		controls.hunting = false
		var out := economy.market.pirates.strongest(economy.system)
		if out != null:
			combat.lie_in_wait(out.ships.size(), out)
	# Disarmed and clear: nobody else comes looking.
	if not controls.armed and not combat.fighting() and combat.ambush == 0:
		combat.countdown = -1.0
	var gone := home if StarSystem.hangar(economy.port) else away
	if _ambush_due and minf(home, away) > AMBUSH_CLEAR and gone / (home + away) > _ambush_at:
		_ambush_due = false
		var value := economy.cargo_value()
		var out := economy.market.pirates.strongest(economy.system)
		if out != null and rng.randf() < ambush_chance(value):
			if combat.lie_in_wait(mini(ambush_size(value), out.ships.size()), out):
				sound.play("warning")
				if cruise.active():
					var was := cruise.cruising()
					cruise.drop(flight)
					if was:
						_dropped("PULLED OUT! ARM OR RUN")


## What the haulers have been up to.
func _traffic_news() -> void:
	var t := economy.trade
	for event in t.events:
		var h: Trade.Hauler = event[1]
		match event[0]:
			"mayday":
				_mark(h)
				combat.say("MAYDAY FROM %s" % h.name, 5.0)
				sound.play("warning")
			"lost", "escaped", "report":
				combat.say(t.news[-1], 5.0)
				if event[0] != "report":
					_unmark()
	t.events.clear()


func _mark(h: Trade.Hauler) -> void:
	# Never move the mark out from under the ship.
	if docking.system.anchor == "distress":
		_shift(docking.system.reframe("planet"))
	docking.system.set_mark(h.from, h.to, h.progress)


func _unmark() -> void:
	if not docking.system.marked:
		return
	docking.system.marked = false
	if cruise.active() and cruise.target == "distress":
		var was := cruise.cruising()
		cruise.drop(flight)
		if was:
			_dropped("TOO LATE TO HELP")


## Turns a hauler in trouble into ships when you get there, and settles what happens.
func _meet() -> void:
	var t := economy.trade
	if meeting == null:
		var h := t.mayday()
		if h == null or not docking.system.marked or cruise.cruising() or combat.lost > 0.0:
			return
		var at := docking.system.local("distress")
		if flight.position.distance_to(at) > MEET:
			return
		meeting = h
		t.meet(h)
		var heading := docking.system.offset_between(h.to, h.from)
		# A power's war party, or else the pirates who work this system.
		var out: Pirates.Band = null if t.raiders != "" else economy.market.pirates.strongest(economy.system)
		combat.meet(h, at, heading, true, out)
		sound.play("warning")
		return
	# Gone, one way or another.
	if combat.convoy == null or combat.convoy.trader != meeting:
		_end_meeting()
		return
	if meeting.state == Trade.State.ATTACKED and not combat.raiding() and combat.lost <= 0.0:
		var paid := t.reward(meeting)
		economy.credits += paid
		economy.law.like(meeting.faction, 6.0)
		t.rescue(meeting, economy.market)
		combat.say("%s: THANK YOU! +%d CR" % [meeting.name, paid], 5.0)
		sound.play("cleared")
		_unmark()
		save()
	if flight.position.distance_to(combat.convoy.position) > LEFT_BEHIND or cruise.cruising():
		_end_meeting()


func _end_meeting() -> void:
	combat.part_company()
	economy.trade.part(economy.market)
	meeting = null


## Shot down where only you saw it: no bounty, and some of the load is yours.
func _hauler_down(p: Combat.Pirate) -> void:
	var h := p.trader
	if h.state == Trade.State.PORT or h.gone:
		return
	var by_player := p.hits >= p.full_hull * 0.5
	var taken := mini(h.load / 2, economy.hold() - economy.used()) if by_player else 0
	economy.cargo[h.good] += taken
	var message := "%s IS LOST" % h.name
	if by_player:
		message = "SCOOPED %d %s" % [taken, Economy.GOODS[h.good][0]] if taken > 0 else "NO ROOM FOR THE CARGO"
	economy.trade.lose(h, economy)
	if by_player and not h.mine and not h.pirate:
		_bounty(h.faction, 3)
	if by_player and not h.mine and not h.pirate and economy.offend(h.faction):
		economy.law.destroyed(h.faction)
		message += ". YOU ARE HUNTED"
	combat.say(message, 5.0)
	_unmark()
	save()


## Kestrel's law: sends the patrol out, and runs the clock on its offer.
func _police(delta: float) -> void:
	# Once you have sunk enough of theirs, their patrols find you anywhere.
	var near := flight.position.distance_to(docking.mouth()) < PATROL_REACH or economy.hunted_by(Law.LAWGIVER)
	if combat.hold_fire:
		answer_left -= delta
		if answer_left <= 0.0 or not combat.patrolled():
			combat.hold_fire = false
			if combat.patrolled():
				combat.say("PATROL OPENS FIRE")
	if not economy.law.wanted() or combat.patrolled() or not near or combat.lost > 0.0 or cruise.cruising():
		return
	if patrol_due < 0.0:
		patrol_due = PATROL_AFTER
	patrol_due -= delta
	if patrol_due > 0.0:
		return
	patrol_due = -1.0
	_send_patrol()


func _send_patrol() -> void:
	# They come out from the station's side of you.
	var back := (docking.mouth() + Vector3(0, 0, -200) - flight.position).normalized()
	if back == Vector3.ZERO:
		back = Vector3.BACK
	var side := back.cross(Vector3.UP).normalized()
	var spot := flight.position + back * 420.0
	combat.call_patrol([spot + side * 70.0, spot - side * 70.0, spot + back * 60.0], flight.position)
	combat.hold_fire = true
	answer_left = ANSWER_TIME
	combat.say("PATROL: PAY OR WE FIRE")


## The player pays what they owe.
func settle() -> void:
	var paid := economy.settle_fine()
	economy.hunted.erase(Law.LAWGIVER)
	combat.stand_down()
	combat.forgive()
	patrol_due = -1.0
	controls.card_time = 0.0
	combat.say("PAID %d CR. MOVE ALONG" % paid)
	sound.play("cleared")
	save()


## A shot of yours landed on somebody who is not a pirate.
func _offence(p: Combat.Pirate) -> void:
	if p.trader != null:
		if p.trader.pirate:
			return
		if p.hits >= Law.WARNING and not p.trader.grudge:
			p.trader.grudge = true
		combat.say("%s: HOLD YOUR FIRE!" % p.name)
		return
	if p.civil != null:
		# The guard does not run.
		if not p.civil.guard:
			docking.traffic.flee(p.civil)
		if p.charged:
			return
		if p.hits < Law.WARNING and p.alive():
			combat.say("%s: CEASE FIRE!" % p.name)
			return
		p.charged = true
		if p.civil.guard:
			economy.law.patrol_assault()
		else:
			economy.law.assault(p.faction)
		combat.say("ASSAULT. BOUNTY %d CR" % economy.law.fine)
	elif p.march >= 0:
		_fire_on_fleet(p)
		return
	else:
		# A guard ship gives fair warning before its guns come round.
		if p.navy >= 0 and not p.charged and p.hits < Law.WARNING and p.alive():
			combat.say("%s: CEASE FIRE!" % p.name)
		# Firing on the patrol ends the talking.
		combat.hold_fire = false
		if p.charged or (p.hits < Law.WARNING and p.alive()):
			return
		p.charged = true
		economy.law.patrol_assault()
	if StarSystem.hangar(docking.cleared_for):
		docking.cleared = false
	sound.play("warning")
	save()


func _shot_down(p: Combat.Pirate) -> void:
	var yours := p.by_you >= p.full_hull * OWN_KILL
	if p.faction == Tharn.CULTURE or (p.side != 0 and fighting_for.has("tharn")):
		# Nobody answers for the Tharn, and no court hears of what flies wild there.
		if p.faction == Tharn.CULTURE:
			if yours:
				economy.earn("FIGHT", Ranks.KILL[mini(p.size, 2)])
			if p.side == 0:
				combat.say("SHARD DESTROYED")
		elif yours:
			economy.law.like(history.sim.factions[fighting_for.def].culture, -1.0)
		save()
		return
	if p.side != 0:
		# A warship of one of the two sides.
		if yours and not fighting_for.is_empty():
			var victim: int = fighting_for.att if p.side == 1 else fighting_for.def
			economy.law.like(history.sim.factions[victim].culture, -1.0)
			economy.earn("FIGHT", Ranks.KILL[mini(p.size, 2)])
			_bounty(victim, p.size)
			save()
		return
	if p.trader != null:
		_hauler_down(p)
	elif p.civil != null:
		var real: Market.Ship = economy.market.ships.get(p.civil.id)
		if real != null:
			economy.market.lose(real)
		# A navy's ship comes off its strength; a local craft off the books here.
		if p.civil.navy >= 0:
			history.lose_warship(atlas.holder(economy.system), p.civil.navy)
			_post()
		elif p.civil.key != "":
			economy.market.lose_local(p.civil.key)
		p.civil.id = -1
		p.civil.key = ""
		docking.traffic.destroy(p.civil)
		economy.law.destroyed(p.faction)
		economy.offend(p.faction)
		combat.say("%s DESTROYED. BOUNTY %d" % [p.name, economy.law.fine])
		if yours:
			_bounty(p.faction, 3)
	elif p.march >= 0:
		history.campaign.lose(p.march, p.navy)
		economy.law.like(p.faction, -1.0)
		combat.say("%s DESTROYED" % p.name)
		if yours:
			_bounty(p.power, p.size)
		save()
	elif p.navy >= 0:
		history.lose_warship(p.power, p.navy)
		economy.market.lose_local(p.key)
		economy.law.patrol_destroyed()
		economy.offend(p.faction)
		combat.say("%s DESTROYED. BOUNTY %d" % [p.name, economy.law.fine])
		if yours:
			_bounty(p.power, p.size)
	elif p.patrol:
		economy.law.patrol_destroyed()
		patrol_due = PATROL_AGAIN
		# A patrol ship is a real one: its navy is one corvette short.
		var holder := atlas.holder(economy.system)
		if yours:
			_bounty(holder, 4)
		if holder >= 0:
			var power: Faction = history.sim.factions[holder]
			power.ships = maxf(power.ships - history.sim.strike(power, power.navy, 1), 0.0)
	else:
		economy.law.pirate_down()
		if yours:
			economy.earn("FIGHT", Ranks.KILL[mini(p.size, 2)])
		combat.say("SALVAGE +%d CR" % economy.killed(p.band, p.number))
	save()


static func ambush_chance(value: int) -> float:
	return clampf(0.1 + value / 1500.0, 0.1, 0.7)


static func ambush_size(value: int) -> int:
	return 1 + int(value > 350) + int(value > 800)


## Landing, parked and lifting off: the station is in charge.
func _station_step(delta: float) -> void:
	match docking.step(delta, flight):
		"docked":
			sound.play("dock")
			Input.vibrate_handheld(150)
			_reached(docking.port)
			_parked(economy.arrive(docking.port))
		"released":
			sound.play("cleared")
			combat.say("FLY OUT WHEN READY")
	sound.mood = "hangar"
	var moving := docking.phase != Docking.Phase.PARKED
	sound.engine(moving, 0.25, 0.3, false)
	combat.fade_message(delta)
	combat_view.advance(combat, delta, flight.position)
	if docking.phase == Docking.Phase.PARKED:
		hangar.tick(delta)
	_look(delta)


## The phone, the speakers and the cockpit react to what happened in the fight.
func _feel() -> void:
	for event in combat.events:
		# Things further off sound quieter.
		var near := clampf(1.0 - event[1].distance_to(flight.position) / 700.0, 0.15, 1.0)
		match event[0]:
			"shot":
				sound.play("gun", 1.0, randf_range(0.94, 1.06))
				controls.damage.muzzle = 1.0
			"pirate_shot":
				sound.play("enemy_gun", near * near, randf_range(0.9, 1.1))
			"main_gun":
				sound.play("blast", maxf(near, 0.3), 0.6)
			"capital":
				sound.play("warning")
				sound.play("boom", 0.8, 0.5)
				controls.damage.shake(Damage.MAX_JOLT)
				Input.vibrate_handheld(400)
			"missile":
				sound.play("missile")
				controls.damage.shake(2.0)
			"spark":
				sound.play("spark", near, randf_range(0.85, 1.15))
			"blast":
				sound.play("blast", near)
			"boom":
				sound.play("boom", maxf(near, 0.4))
				controls.damage.shake(7.0 * near * near)
				Input.vibrate_handheld(80)
				_shot_down(event[2])
			"struck":
				_offence(event[2])
			"wave":
				sound.play("warning")
			"hit":
				var through: bool = event[2]
				controls.damage.hit(event[1], through)
				sound.play("hull_hit" if through else "shield_hit", 1.0, randf_range(0.92, 1.08))
				if through:
					economy.jolt()
					controls.flash = maxf(controls.flash, 0.55)
				Input.vibrate_handheld(45 if through else 25)
			"shield_down":
				sound.play("shield_down")
			"lost":
				_war_grace = 25.0
				if meeting != null:
					_end_meeting()
				sound.play("lost")
				controls.damage.lose()
				controls.flash = 1.5
				Input.vibrate_handheld(400)
				history.campaign.call_off()
				flight.velocity = Vector3.ZERO
				economy.lose_ship()
				_towing = true
	combat.events.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controls.release_all()
		if economy != null and docked:
			save()
