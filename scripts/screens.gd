## What the three monitors show. Each function draws in the monitor's own pixels.
class_name Screens
extends RefCounted

const RADAR_RANGE := 500.0
const PAGES := ["SHIP", "MAP", "COMMS", "TRADE", "FLEET"]
const SYSTEMS := ["WPN", "SHD", "ENG"]
const LOCAL_MAP := 2500.0     ## this close to Kestrel the map shows its surroundings

## Half the outline of each power's small ships from above, its fighter and then its courier, taken
## from their models. "odd" is what only one side has, and "jet" where a drive burns.
const PLANS := [
	[
		{"jet": Vector2(2.5, 21), "parts": [[[0, -24], [1.5, -17], [3, -9], [4, 5], [4, 20], [0, 20]],
			[[4, 4.5], [11, 11], [11, 17], [4, 17]],
			[[11, 8], [14, 8], [14, 18], [11, 18]]],
			"lines": [[[12.5, -10], [12.5, 8]]],
			"odd": [], "odd_lines": []},
		{"jet": Vector2(4, 24), "parts": [[[0, -24], [4, -12.5], [4.5, -3.5], [3, -0.5], [3, 11.5], [6, 14], [6, 20], [4, 23.5], [0, 23.5]],
			[[4, 0.5], [5, -0.5], [7, -0.5], [8.5, 0.5], [8.5, 10], [7, 11], [4, 11]],
			[[6, 14.5], [8.5, 14.5], [10, 20], [10, 22], [6.5, 22]]],
			"lines": [],
			"odd": [], "odd_lines": []},
	],
	[
		{"jet": Vector2(14, 20.5), "parts": [[[0, -23.5], [1, -23.5], [3, -15], [4.5, -3], [4, 6], [2.5, 18], [0, 18]],
			[[4.5, 0], [11, 6.5], [11, 11], [4, 13]],
			[[12, 14], [16, 14], [18, 17], [18, 20], [10, 20], [10, 17]],
			[[0, 19.5], [3.5, 19.5], [3.5, 23], [0, 23]]],
			"lines": [[[11, 10.5], [13, 14]], [[7.5, -12], [7.5, 2.5]]],
			"odd": [], "odd_lines": []},
		{"jet": Vector2(10, 24.5), "parts": [[[0, -24], [2, -24], [5, -19], [5.5, -11.5], [2.5, -7], [2.5, -5], [0, -5]],
			[[0, -5], [8.5, -5], [8.5, 13], [0, 13]],
			[[0, 13.5], [2.5, 13.5], [4, 18.5], [2.5, 22.5], [0, 22.5]],
			[[7.5, 19], [12, 19], [14, 21.5], [14, 24], [5, 24], [5, 21.5]]],
			"lines": [[[4, 17.5], [9, 19]], [[0, 4], [8.5, 4]]],
			"odd": [], "odd_lines": []},
	],
	[
		{"jet": Vector2(3, 24.5), "parts": [[[0, -24], [1.5, -24], [3.5, -15], [4.5, -4], [4.5, 12], [3.5, 18], [0, 18]],
			[[4.5, -4], [14.5, 5], [14.5, 13.5], [4.5, 11.5]],
			[[1, 18.5], [4.5, 18.5], [5.5, 21], [5.5, 24], [1, 24]]],
			"lines": [],
			"odd": [[[-16, 1], [-12, 1], [-12, 6.5], [-16, 6.5]], [[13.5, 2], [16.5, 2], [16.5, 6], [13.5, 6]]], "odd_lines": [[[-14.5, -23], [-14.5, 1]], [[-13.5, -23], [-13.5, 1]], [[15, -11], [15, 2]]]},
		{"jet": Vector2(2, 24), "parts": [[[0, -24], [1.5, -24], [4, -19], [4, -13.5], [1.5, -9], [0, -9]],
			[[0, -8], [3, -8], [3, 6.5], [0, 6.5]],
			[[3.5, -7], [4.5, -8], [5.5, -8], [6.5, -7], [6.5, 4], [5.5, 5], [3.5, 5]],
			[[0, 7], [3.5, 7], [6, 9.5], [6, 16], [4.5, 18.5], [4.5, 23.5], [0, 23.5]],
			[[7, 9.5], [19, 11.5], [19, 18], [7, 16]]],
			"lines": [[[13, 10.5], [13, 17]]],
			"odd": [], "odd_lines": []},
	],
	[
		{"jet": Vector2(1, 23), "parts": [[[0, -24], [4, 3.5], [1.5, 18], [0, 24]],
			[[6.5, -4], [10.5, 16.5], [9, 24], [7, 17]]],
			"lines": [[[3, 7.5], [7.5, 9.5]]],
			"odd": [], "odd_lines": []},
		{"jet": Vector2(9, 22.5), "parts": [[[6.5, -24], [11.5, 8], [9, 22], [5, 9.5]],
			[[0, -4], [4.5, 8], [0, 22]]],
			"lines": [[[0, -14], [5.5, -14]], [[0, -9.5], [5, -9.5]]],
			"odd": [], "odd_lines": []},
	],
	[
		{"jet": Vector2(1, 22.5), "parts": [[[0, -19.5], [2.5, -11], [3.5, -2], [3, 9.5], [1.5, 18], [3, 22.5], [0, 21]],
			[[3.5, 4], [6, 1], [10.5, 2], [15, 6.5], [18, 16.5], [8, 10.5]],
			[[3, 10.5], [7, 10], [8.5, 15], [8.5, 20], [4.5, 16.5]]],
			"lines": [[[2.5, -7], [4.5, -11], [5, -15], [4.5, -19], [2.5, -23]]],
			"odd": [], "odd_lines": []},
		{"jet": Vector2(1, 10), "parts": [[[0, -24], [5, -19], [6.5, -12], [4.5, -4], [1.5, 6.5], [1.5, 9], [0, 9]],
			[[5, -7], [10, -3], [12, 6.5], [7, 1]]],
			"lines": [[[1, 9], [8, 12], [11.5, 17], [11, 23]], [[1, 9.5], [5, 12.5], [6.5, 17], [6, 23]]],
			"odd": [], "odd_lines": []},
	],
]

static var hull_size := 0      ## of the ship you are in, as Shipyard.Size
static var hull_faction := -1
static var hull_name := ""


static func clear(on: CanvasItem, size: Vector2) -> void:
	# A faction's own cockpit has the dark of its screens on its picture.
	if Cockpit.dressed:
		return
	on.draw_rect(Rect2(Vector2.ZERO, size), Holo.GLASS)
	for y in range(1, int(size.y), 3):
		on.draw_rect(Rect2(0, y, size.x, 1), Color(Holo.BLUE, 0.07))


static func label(on: CanvasItem, y: float, left: String, right: String, size: Vector2,
		a := Holo.ORANGE, b := Holo.BLUE) -> void:
	Pixel.text(on, Vector2(3, y), left, 1, a)
	Pixel.text(on, Vector2(size.x - 3 - Pixel.width(right, 1), y), right, 1, b)


## Where a point in space lands on the round radar: top down around the ship, nose up.
## Returns the foot on the radar plane and the tip of its height stalk.
static func radar_point(size: Vector2, flight: Flight, world: Vector3) -> Array:
	var local := flight.basis.inverse() * (world - flight.position)
	var flat := Vector2(local.x, local.z) / RADAR_RANGE
	if flat.length() > 1.0:
		flat = flat.normalized()
	var reach := size.x / 2.0 - 8.0
	# A radar that leans back or stands up is not as high as it is wide.
	var tall := Vector2(1.0, size.y / size.x)
	var foot := size / 2.0 + flat * reach * tall
	var tip := foot - Vector2(0, clampf(local.y / RADAR_RANGE, -0.5, 0.5) * reach)
	tip = size / 2.0 + ((tip - size / 2.0) / tall).limit_length(reach) * tall
	return [foot.round(), tip.round()]


## The rim of a dressed cockpit's radar at an angle: round, or with flat sides.
static func _rim(size: Vector2, angle: float, sides: int) -> Vector2:
	var out := Vector2.from_angle(angle)
	if sides > 0:
		out /= cos(wrapf(angle, -PI / sides, PI / sides))
	return size / 2.0 + out * (size / 2.0 - Vector2.ONE)


static func radar(on: CanvasItem, size: Vector2, flight: Flight, space: Space, combat: Combat) -> void:
	var c := size / 2.0
	var reach := size.x / 2.0 - 3.0
	var sweep := fposmod(Time.get_ticks_msec() / 1000.0 * 1.8, TAU)
	if Cockpit.dressed:
		# The rings are on the cockpit's picture.
		var sides: int = Cockpit.RADAR.sides
		for i in 16:
			var turn := sweep - i * 0.05
			on.draw_colored_polygon(PackedVector2Array([c, _rim(size, turn, sides), _rim(size, turn - 0.05, sides)]), Color(Holo.SCOPE, 0.42 * (1.0 - i / 16.0)))
		# The floating one has its projector there.
		if Cockpit.RADAR.h > Cockpit.RADAR.w * 0.95:
			Pixel.centred(on, c + Vector2(0, size.y * (0.31 if sides > 0 else 0.4)), "%dM" % RADAR_RANGE, 1, Holo.LIGHT)
	else:
		on.draw_circle(c, size.x / 2.0, Holo.GLASS)
		for ring in [1.0, 0.66, 0.33]:
			on.draw_arc(c, reach * ring, 0, TAU, 40, Color(Holo.SCOPE, 0.55 if ring == 1.0 else 0.25), 1)
		for x in [-1.0, 1.0]:
			on.draw_line(c, c + Vector2(x * 0.45, -0.89) * reach, Color(Holo.SCOPE, 0.25), 1)
		for i in 14:
			on.draw_line(c, c + Vector2.from_angle(sweep - i * 0.05) * reach, Color(Holo.SCOPE, 0.3 * (1.0 - i / 14.0)), 2)
	var blips := []
	for rock in space.rocks:
		if rock.visible and rock.position.distance_to(flight.position) < RADAR_RANGE:
			blips.append([rock.position, Color(0.6, 0.6, 0.62), 2.0])
	for ship in space.docking.traffic.ships:
		var at := space.docking.mouth() + ship.position
		if ship.state != Traffic.State.AWAY and at.distance_to(flight.position) < RADAR_RANGE:
			blips.append([at, Holo.CYAN, 3.0])
	for p: Combat.Pirate in combat.civilians:
		if p.position.distance_to(flight.position) < RADAR_RANGE:
			blips.append([p.position, Holo.CYAN, 3.0])
	if not space.docking.system.wild:
		blips.append([space.docking.mouth(), Holo.LIGHT, 6.0])
	var rock := space.docking.rock
	if space.docking.system.places.has(rock) and space.docking.system.open(rock):
		blips.append([space.docking.picket(), Color("#ffb340"), 6.0])
	for p in combat.pirates:
		blips.append([p.position, Holo.RED, (5.0 if p == combat.target else 3.0) + 2.0 * p.size])
	for p in combat.allies:
		blips.append([p.position, Holo.GREEN, 3.0 + 2.0 * p.size])
	for p in combat.neutrals:
		blips.append([p.position, Holo.ORANGE, 3.0 + 2.0 * p.size])
	for p in combat.guards:
		blips.append([p.position, Holo.RED if p.charged else Holo.BLUE, (5.0 if p == combat.target else 3.0) + 2.0 * p.size])
	for h: Dictionary in combat.hulls:
		blips.append([h.position, Holo.ORANGE if h.side == 1 else Holo.BLUE, 3.0 + 2.0 * h.size])
	for w: Dictionary in combat.wrecks:
		if w.loads > 0:
			blips.append([w.position, Color("#9aa0b4"), 3.0])
	if combat.target != null and combat.target.civil != null:
		blips.append([combat.target.position, Holo.CREAM, 5.0])
	for blip in blips:
		var p := radar_point(size, flight, blip[0])
		var dot: float = blip[2]
		on.draw_line(p[0], p[1], Color(blip[1], 0.45), 1)
		on.draw_rect(Rect2(p[1] - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), blip[1])
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(3, 3), c + Vector2(-3, 3)]), Holo.CREAM)


## Where the course goes.
static func nav(on: CanvasItem, size: Vector2, flight: Flight, economy: Economy, cruise: Cruise) -> void:
	clear(on, size)
	var to: String = cruise.target if cruise.active() else economy.usual_course()
	var title: String = StarSystem.NAMES[to]
	# A star with only a number has a long one: its worlds keep just their own.
	if Pixel.width(title, 1) > size.x - 4.0 and title.begins_with("NG "):
		title = "WORLD %s" % title.get_slice(" ", 2)
	# For a place on the ground the drive makes for the sky over it: say how far the place is.
	var at := cruise.system.local(to) if cruise.system.on_ground(to) else cruise.centre(to)
	var distance := flight.position.distance_to(at) - cruise.system.radius(to)
	if Cockpit.dressed:
		_course(on, size, title, Controls.far(distance), "ETA %dS" % ceili(cruise.eta(flight.position)) if cruise.cruising() else "COURSE")
		return
	Pixel.centred(on, Vector2(size.x / 2.0, 22), title, 1, Holo.LIGHT)
	var c := Vector2(size.x / 2.0, 46)
	on.draw_arc(c, 15, 0, TAU, 24, Holo.ORANGE, 2)
	on.draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Holo.ORANGE)
	label(on, size.y - 9, "", Controls.far(distance), size, Holo.ORANGE, Holo.CREAM)
	if cruise.cruising():
		Pixel.centred(on, Vector2(size.x / 2.0, 67), "ETA %dS" % ceili(cruise.eta(flight.position)), 1, Holo.CYAN)


## The same page in a faction's own cockpit.
static func _course(on: CanvasItem, size: Vector2, title: String, far: String, head: String) -> void:
	Pixel.centred(on, Vector2(size.x / 2.0, 7), head, 1, Holo.LIGHT)
	on.draw_rect(Rect2(3, 14, size.x - 6, 1), Holo.DIM)
	var c := Vector2(size.x / 2.0, size.y / 2.0 - 3.0)
	on.draw_arc(c, 19, 0, TAU, 32, Holo.DIM, 1)
	on.draw_arc(c, 14, 0, TAU, 24, Holo.ORANGE, 2)
	on.draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Holo.ORANGE)
	for way in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		on.draw_line(c + way * 17, c + way * 22, Holo.LIGHT, 1)
	Pixel.centred(on, Vector2(size.x / 2.0, size.y - 18), title, 1, Holo.LIGHT)
	Pixel.centred(on, Vector2(size.x / 2.0, size.y - 8), far, 1, Holo.CREAM)


## The way in: the dot is where you are across the entrance; get it in the box.
static func docking(on: CanvasItem, size: Vector2, flight: Flight, station: Docking) -> void:
	clear(on, size)
	var off := flight.position - station.mouth()
	if station.shape().within(off):
		label(on, 3, "DOCK", "", size, Holo.GREEN)
		Pixel.centred(on, Vector2(size.x / 2.0, 34), "AUTO", 2, Holo.GREEN)
		Pixel.centred(on, Vector2(size.x / 2.0, 54), "PILOT", 2, Holo.GREEN)
		return
	var lined := lined_up(flight, station)
	var slow := flight.velocity.length() <= Docking.DOCK_SPEED
	label(on, 3, "DOCK", "%dM" % roundi(off.length()), size, Holo.GREEN, Holo.CREAM)
	var c := Vector2(size.x / 2.0, 42)
	var frame := Rect2(c - Vector2(20, 10), Vector2(40, 20))
	on.draw_rect(frame, Holo.GREEN if lined else Holo.BLUE, false, 1)
	# Facing into the station means facing +Z, so its left is on our right.
	var door := station.shape().door
	var dot := c + Vector2(-off.x / door.x * 20.0, -off.y / door.y * 10.0)
	dot = dot.clamp(Vector2(4, 16), Vector2(size.x - 4, 64)).round()
	on.draw_rect(Rect2(dot - Vector2(2, 2), Vector2(4, 4)), Holo.GREEN if lined else Holo.ORANGE)
	if off.z > 0.0 and not station.shape().within(off):
		Pixel.centred(on, Vector2(c.x, 66), "WRONG SIDE", 1, Holo.ORANGE)
	label(on, size.y - 9, "SPD", "OK" if slow else "FAST", size, Holo.ORANGE, Holo.GREEN if slow else Holo.RED)


static func lined_up(flight: Flight, station: Docking) -> bool:
	var off := flight.position - station.mouth()
	var door := station.shape().door
	return absf(off.x) < door.x and absf(off.y) < door.y and flight.forward().z > 0.6


## The chosen pirate: a plan view with the part being aimed at lit up. Tap to change part.
static func target(on: CanvasItem, size: Vector2, flight: Flight, combat: Combat) -> void:
	clear(on, size)
	var p := combat.target
	if p == null:
		label(on, 3, "TARGET", "", size)
		Pixel.centred(on, size / 2.0, "NONE", 1, Holo.BLUE)
		return
	label(on, 3, "TARGET", "%dM" % roundi(flight.position.distance_to(p.position)), size, Holo.RED, Holo.CREAM)
	var c := Vector2(size.x / 2.0, 36)
	var aimed := combat.part_name()
	if p.size > 0:
		_big_target(on, size, p, aimed)
		return
	var tint := func(part: String) -> Color:
		if p.parts[part] <= 0.0:
			return Color("#3a3f52")
		var base := Holo.GREEN.lerp(Holo.RED, 1.0 - p.health(part))
		return base if part == aimed else base.darkened(0.55)
	# Hull down the middle, guns at the wing tips, engines at the back.
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -20), c + Vector2(6, 8), c + Vector2(-6, 8)]), tint.call("HULL"))
	on.draw_rect(Rect2(c.x - 22, c.y + 4, 44, 4), tint.call("HULL"))
	for x in [-22.0, 19.0]:
		on.draw_rect(Rect2(c.x + x, c.y - 9, 4, 18), tint.call("GUNS"))
	for x in [-8.0, 2.0]:
		on.draw_rect(Rect2(c.x + x, c.y + 10, 6, 8), tint.call("ENGINES"))
	if p.shield > 0.0:
		on.draw_arc(c, 27, 0, TAU, 32, Color(Holo.CYAN, 0.25 + 0.5 * p.shield / p.full_shield), 1)
	Pixel.centred(on, Vector2(c.x, 68), "> %s <" % aimed, 1, Holo.ORANGE)
	var who := "PIRATE"
	if p.side != 0:
		who = "%s NAVY" % Law.short(p.faction)
	elif p.patrol:
		who = "%s LAW" % Law.SHORT[p.faction]
	elif p.civil != null:
		who = "%s %s" % [Law.SHORT[p.faction], Traffic.LABELS[p.civil.kind]]
	if p.faction == Tharn.CULTURE:
		who = "THARN"
	Pixel.centred(on, Vector2(c.x, size.y - 6), who, 1, Holo.BLUE if p.faction >= 0 and p.faction != Tharn.CULTURE else Holo.RED)


## A big ship from above: the hull, every turret, the engines and the hangar.
static func _big_target(on: CanvasItem, size: Vector2, p: Combat.Pirate, aimed: String) -> void:
	var c := Vector2(size.x / 2.0, 36)
	var shade := func(part: String, left: float) -> Color:
		if left <= 0.0:
			return Color("#3a3f52")
		var base := Holo.GREEN.lerp(Holo.RED, 1.0 - left)
		return base if part == aimed else base.darkened(0.55)
	var wide := 6.0 + 3.0 * p.size
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -24), c + Vector2(wide, -8), c + Vector2(wide, 18),
		c + Vector2(-wide, 18), c + Vector2(-wide, -8)]), shade.call("HULL", p.health("HULL")).darkened(0.3))
	var turret := 0
	for m: Battle.Mount in p.mounts:
		var left := m.hp / m.full
		if m.kind == Battle.TURRET:
			var at := c + Vector2(-wide - 4 if turret % 2 == 0 else wide + 1, -12 + (turret / 2) * 7)
			on.draw_rect(Rect2(at, Vector2(3, 4)), shade.call("GUNS", left))
			turret += 1
		elif m.kind == Battle.ENGINE:
			for x in [-wide + 1.0, wide - 6.0]:
				on.draw_rect(Rect2(c + Vector2(x, 19), Vector2(5, 6)), shade.call("ENGINES", left))
		else:
			on.draw_rect(Rect2(c + Vector2(-3, -2), Vector2(6, 9)), shade.call("HANGAR", left))
	if p.shield > 0.0:
		on.draw_arc(c, 29, 0, TAU, 32, Color(Holo.CYAN, 0.25 + 0.5 * p.shield / p.full_shield), 1)
	Pixel.centred(on, Vector2(c.x, 68), "> %s <" % ("TURRETS" if aimed == "GUNS" else aimed), 1, Holo.ORANGE)
	Pixel.centred(on, Vector2(c.x, size.y - 6), "%s %s" % [Law.short(p.faction), ["", "FRIGATE", "CAPITAL"][p.size]], 1, Holo.BLUE)


## A top down drawing of the player's ship.
static func ship_art(on: CanvasItem, c: Vector2, engine: float) -> void:
	for side in [1.0, -1.0]:
		var half := func(points: Array, color: Color) -> void:
			var out := PackedVector2Array()
			for p in points:
				out.append(c + Vector2(p[0] * side, p[1]))
			on.draw_colored_polygon(out, Color(color.darkened(0.65), 1.0))
			out.append(out[0])
			on.draw_polyline(out, color, 1)
		half.call([[0, -24], [4, -12], [5, 6], [4, 18], [0, 20]], Holo.BLUE)
		half.call([[5, -2], [19, 9], [20, 16], [5, 12]], Holo.BLUE)
		half.call([[16, -7], [19, -7], [19, 11], [16, 9]], Holo.ORANGE)
		on.draw_rect(Rect2(c.x + side * 8 - 2, c.y + 14, 4, 3.0 + engine * 8.0), Holo.GREEN)
	on.draw_rect(Rect2(c.x - 1, c.y - 13, 2, 7), Holo.LIGHT)


## A plan view of a medium, large or capital hull.
static func big_ship_art(on: CanvasItem, c: Vector2, size: int, engine: float) -> void:
	var wide: float = [9.0, 8.0, 11.0][size - 1]
	for side in [1.0, -1.0]:
		var out := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -25), Vector2(4, -16), Vector2(wide, -6), Vector2(wide, 14), Vector2(wide - 3, 21), Vector2(0, 21)]:
			out.append(c + Vector2(p.x * side, p.y))
		on.draw_colored_polygon(out, Color(Holo.BLUE.darkened(0.65), 1.0))
		out.append(out[0])
		on.draw_polyline(out, Holo.BLUE, 1)
		if size == Shipyard.Size.MEDIUM:
			on.draw_rect(Rect2(c.x + side * 14 - 3, c.y, 6, 18), Holo.BLUE, false, 1)
		elif size == Shipyard.Size.CAPITAL:
			on.draw_rect(Rect2(c.x + side * 17 - 4, c.y - 12, 8, 32), Holo.BLUE, false, 1)
		on.draw_rect(Rect2(c.x + side * 4 - 1, c.y + 22, 3, 2.0 + engine * 5.0), Holo.GREEN)
	for y: float in [[-4, 10], [-12, -2, 9], [-9, 3, 14]][size - 1]:
		on.draw_rect(Rect2(c.x - 2, c.y + y - 2, 4, 4), Holo.LIGHT)


## The small ship you are in from above, in a faction's own cockpit.
static func plan_art(on: CanvasItem, c: Vector2, engine: float) -> void:
	var plans: Array = PLANS[hull_faction]
	var plan: Dictionary = plans[posmod(Shipyard.NAMES[hull_faction].find(hull_name), plans.size())]
	var fill := Color(Holo.GLASS.lerp(Holo.ORANGE, 0.28), 1.0)
	var draw := func(points: Array, side: float, solid: bool) -> void:
		var out := PackedVector2Array()
		for p: Array in points:
			out.append(c + Vector2(p[0] * side, p[1]))
		if solid:
			on.draw_colored_polygon(out, fill)
			out.append(out[0])
		on.draw_polyline(out, Holo.ORANGE, 1)
	for side in [1.0, -1.0]:
		on.draw_rect(Rect2(c + Vector2(plan.jet.x * side - 1.5, plan.jet.y), Vector2(3, 2.0 + engine * 6.0)), Holo.LIGHT)
		for line: Array in plan.lines:
			draw.call(line, side, false)
		for part: Array in plan.parts:
			draw.call(part, side, true)
	for line: Array in plan.odd_lines:
		draw.call(line, 1.0, false)
	for part: Array in plan.odd:
		draw.call(part, 1.0, true)
	on.draw_rect(Rect2(c.x - 1, c.y - 13, 2, 6), Holo.LIGHT)


static func page(on: CanvasItem, size: Vector2, index: int, flight: Flight, space: Space, armed: bool, combat: Combat, station: Docking, economy: Economy, gps_far := "") -> void:
	clear(on, size)
	var name: String = PAGES[index]
	var own_name := Cockpit.dressed and name == "SHIP" and hull_name != ""
	Pixel.centred(on, Vector2(size.x / 2.0, 7), "< %s >" % (hull_name if own_name else name), 1, Holo.LIGHT)
	on.draw_rect(Rect2(3, 14, size.x - 6, 1), Holo.DIM)
	for i in PAGES.size():
		on.draw_rect(Rect2(size.x / 2.0 - 17 + i * 8, size.y - 5, 3, 3), Holo.LIGHT if i == index else Holo.DIM)
	match name:
		"SHIP":
			var words := Holo.ORANGE
			var numbers := Holo.BLUE
			if Cockpit.dressed:
				plan_art(on, Vector2(30, 47), flight.throttle)
				words = Holo.LIGHT
				numbers = Holo.ORANGE
			elif hull_size == 0:
				ship_art(on, Vector2(30, 43), flight.throttle)
			else:
				big_ship_art(on, Vector2(30, 43), hull_size, flight.throttle)
			Pixel.text(on, Vector2(58, 20), "HULL", 1, words)
			Pixel.text(on, Vector2(58, 30), "%d%%" % ceili(combat.hull), 1, numbers)
			Pixel.text(on, Vector2(58, 44), "SHLD", 1, words)
			Pixel.text(on, Vector2(58, 54), "%d%%" % ceili(combat.shield), 1, numbers)
		"MAP":
			_map(on, Rect2(3, 17, size.x - 6, size.y - 24), flight, space, economy, gps_far)
		"COMMS":
			var h := economy.trade.mayday()
			if h != null:
				_lines(on, [["MAYDAY!", Holo.RED], [h.name, Holo.CREAM], [Law.SHORT[h.faction], Holo.BLUE],
					[Economy.GOODS[h.good][0], Holo.ORANGE],
					["TO %s" % Economy.place_name(h.to).left(10), Holo.ORANGE], ["FOLLOW THE", Holo.CREAM], ["RED MARK.", Holo.CREAM]])
			elif station.cleared:
				_lines(on, [["%s:" % Economy.PORT_SHORT.kestrel, Holo.CYAN], ["DOOR IS OPEN.", Holo.CREAM], ["COME IN SLOW,", Holo.CREAM],
					["WE DO THE REST.", Holo.CREAM], ["", Holo.BLUE], ["MAX %d M/S" % roundi(Docking.DOCK_SPEED), Holo.ORANGE]])
			else:
				_lines(on, [["NO CALLS", Holo.BLUE]])
		"TRADE":
			var rows := [["CR %d" % economy.credits, Holo.GREEN], ["HOLD %d/%d" % [economy.used(), economy.hold()], Holo.ORANGE]]
			for i in Economy.GOODS.size():
				if economy.cargo[i] > 0:
					rows.append(["%s %d" % [Economy.GOODS[i][0], economy.cargo[i]], Holo.CREAM])
			for job in economy.jobs:
				var tag: String = job.kind
				if job.done and not job.courier():
					tag += " DONE"
				elif job.kind == "RUSH" and not job.done:
					tag += " %ds %d" % [ceili(job.left), job.size]
				elif job.size > 0:
					tag += " %d" % job.size
				rows.append([tag, Holo.CYAN])
			if rows.size() > 8:
				rows = rows.slice(0, 7) + [["+%d MORE" % (rows.size() - 7), Holo.BLUE]]
			_lines(on, rows)
		"FLEET":
			var rows := [["> THIS SHIP", Holo.CREAM]]
			for ship: Market.Ship in economy.market.own_ships():
				var doing := "WAITING"
				if ship.state != Trade.State.PORT:
					doing = "TO %s" % economy.market.atlas.star(ship.dest).title().to_upper()
				rows.append([ship.name.left(14), Holo.CREAM])
				rows.append([" " + doing.left(13), Holo.BLUE])
			_lines(on, rows.slice(0, 8))


static func _lines(on: CanvasItem, rows: Array) -> void:
	for i in rows.size():
		Pixel.text(on, Vector2(4, 18 + i * (9 if rows.size() < 8 else 8)), rows[i][0], 1, rows[i][1])


## What the GPS leads to on the map page, or "" for nowhere here.
static func gps(space: Space, economy: Economy) -> String:
	var system := space.docking.system
	var to: String = space.cruise.target if space.cruise != null and space.cruise.active() else economy.gps_here()
	var known := system.places.has(to) or system.sites.has(to) or (to == "distress" and system.marked)
	return "" if not known or (system.wild and system.is_station(to)) else to


## Blinking brackets round the GPS target, and its name along the bottom.
static func _gps_mark(on: CanvasItem, area: Rect2, at: Vector2, text: String) -> void:
	if at.is_finite():
		var p := at.clamp(area.position + Vector2(6, 6), area.end - Vector2(6, 14)).round()
		var colour := Holo.ORANGE if int(Time.get_ticks_msec() / 400) % 2 == 0 else Holo.CREAM
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				var corner := p + Vector2(x * 6 - (1.0 if x > 0 else 0.0), y * 6 - (1.0 if y > 0 else 0.0))
				on.draw_rect(Rect2(corner + Vector2(-3 if x > 0 else 0, -1 if y > 0 else 0), Vector2(4, 2)), colour)
				on.draw_rect(Rect2(corner + Vector2(-1 if x > 0 else 0, -3 if y > 0 else 0), Vector2(2, 4)), colour)
	if text == "":
		return
	while text.length() > 1 and Pixel.width(text, 1) > area.size.x - 4:
		text = text.left(-1)
	var wide := Pixel.width(text, 1) + 4.0
	on.draw_rect(Rect2(area.get_center().x - wide / 2.0, area.end.y - 8, wide, 9), Color(Holo.GLASS, 0.9))
	Pixel.centred(on, Vector2(area.get_center().x, area.end.y - 4), text, 1, Holo.ORANGE)


## The space around Kestrel seen from above.
static func _map(on: CanvasItem, area: Rect2, flight: Flight, space: Space, economy: Economy, gps_far := "") -> void:
	var to := gps(space, economy)
	var tag: String = StarSystem.NAMES[to] if to != "" else "" if gps_far == "" else "JUMP: %s" % gps_far
	if space.docking.system.wild or flight.position.distance_to(space.docking.mouth()) > LOCAL_MAP:
		var found := _system_map(on, area, flight, space.docking.system, economy.trade.haulers, to)
		_gps_mark(on, area, found, tag)
		return
	var low := Vector2(-1000, -2000)
	var high := Vector2(400, 420)
	var scale := minf(area.size.x / (high.x - low.x), area.size.y / (high.y - low.y))
	var place := func(world: Vector3) -> Vector2:
		var home := space.docking.system.local("kestrel")
		var p := area.get_center() + (Vector2(world.x - home.x, world.z - home.z) - (low + high) / 2.0) * scale
		return p.clamp(area.position + Vector2(2, 2), area.end - Vector2(2, 2)).round()
	for ship in space.docking.traffic.ships:
		if ship.state != Traffic.State.AWAY and ship.position.z < 0.0:
			on.draw_rect(Rect2(place.call(space.docking.mouth() + ship.position) - Vector2(1, 1), Vector2(2, 2)), Holo.CYAN)
	var port: Vector2 = place.call(space.docking.mouth())
	on.draw_arc(port, 6, 0, TAU, 12, Holo.LIGHT, 1)
	on.draw_rect(Rect2(port - Vector2(2, 2), Vector2(4, 4)), Holo.LIGHT)
	var picket: Vector2 = place.call(space.docking.picket())
	on.draw_rect(Rect2(picket - Vector2(3, 3), Vector2(6, 6)), Color("#ffb340"))
	var me: Vector2 = place.call(flight.position)
	var nose := Vector2(flight.forward().x, flight.forward().z)
	nose = nose.normalized() if nose.length() > 0.05 else Vector2.UP
	var side := nose.orthogonal() * 3
	on.draw_colored_polygon(PackedVector2Array([me + nose * 6, me - nose * 3 + side, me - nose * 3 - side]), Holo.GREEN)
	# Something far off is marked at the edge of the glass it lies beyond.
	var mark := Vector2.INF
	if to == "kestrel":
		mark = port
	elif to == "picket":
		mark = picket
	elif to != "":
		mark = place.call(space.docking.system.local(to))
	_gps_mark(on, area, mark, tag)


## Far from a station the map draws back to the whole system, with the sun in the middle.
## Distances are squeezed, or everything but the outer worlds would be one dot.
## Returns where the GPS target `to` is on it, or INF.
static func _system_map(on: CanvasItem, area: Rect2, flight: Flight, system: StarSystem, haulers: Array, to := "") -> Vector2:
	var middle := area.get_center()
	var half := minf(area.size.x, area.size.y) / 2.0 - 3.0
	var most := 1.0
	for name: String in system.places:
		var at := system.absolute(name)
		most = maxf(most, Vector2(at[0], at[2]).length())
	var flat := func(x: float, z: float) -> Vector2:
		var d := sqrt(x * x + z * z)
		if d < 1.0:
			return middle
		var least := minf(2.0e9, most / 500.0)
		var r := clampf(log(d / least) / log(most / least), 0.04, 1.0) * half
		return (middle + Vector2(x, z) / d * r).round()
	var place := func(name: String) -> Vector2:
		var at := system.absolute(name)
		return flat.call(at[0], at[2])
	on.draw_circle(middle, 4.0, Color("#ffd060"))
	for name: String in system.bodies():
		if name == "sun" or system.places[name].parent != "sun":
			continue
		var p: Vector2 = place.call(name)
		on.draw_arc(middle, (p - middle).length(), 0, TAU, 32, Color(Holo.DIM, 0.35), 1)
		on.draw_circle(p, 3.0 if system.places[name].kind == "giant" else 2.0, Color("#b08adf") if name == "planet" else Color("#8a86a0"))
	for name: String in system.calls():
		var p: Vector2 = place.call(name)
		match system.places[name].kind:
			"gate":
				on.draw_arc(p, 3, 0, TAU, 8, Holo.CYAN, 1)
			_:
				on.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Holo.LIGHT if StarSystem.hangar(name) else Color("#ffb340"))
	if not system.wild:
		for h: Trade.Hauler in haulers:
			if h.state == Trade.State.ROUTE:
				var at := system.between(h.from, h.to, h.progress)
				on.draw_rect(Rect2(flat.call(at[0], at[2]) - Vector2(1, 1), Vector2(2, 2)), Holo.CYAN)
	if system.marked:
		var cry: Vector2 = place.call("distress")
		var blink := int(Time.get_ticks_msec() / 350) % 2 == 0
		on.draw_rect(Rect2(cry - Vector2(3, 3), Vector2(6, 6)), Holo.RED if blink else Color(Holo.RED, 0.4))
		Pixel.text(on, cry + Vector2(-12, 6), "MAYDAY", 1, Holo.RED)
	var here := system.absolute(system.anchor)
	var me: Vector2 = flat.call(here[0] + system.offset[0] + flight.position.x, here[2] + system.offset[2] + flight.position.z)
	var nose := Vector2(flight.forward().x, flight.forward().z)
	nose = nose.normalized() if nose.length() > 0.05 else Vector2.UP
	var side := nose.orthogonal() * 3
	on.draw_colored_polygon(PackedVector2Array([me + nose * 6, me - nose * 3 + side, me - nose * 3 - side]), Holo.GREEN)
	return place.call(to) if to != "" else Vector2.INF


## Power to weapons, shields and engines, one column each.
static func power_panel(on: CanvasItem, size: Vector2, power: Array) -> void:
	clear(on, size)
	Pixel.centred(on, Vector2(size.x / 2.0, 7), "POWER", 1, Holo.LIGHT)
	on.draw_rect(Rect2(3, 14, size.x - 6, 1), Holo.DIM)
	# Each system has the same colour in every ship.
	var colors := [Holo.RED, Holo.CYAN, Color("#ff8a28") if Cockpit.dressed else Holo.ORANGE]
	var w := size.x / 3.0
	for i in 3:
		for k in 4:
			var color: Color = colors[i]
			on.draw_rect(Rect2(w * i + 5, size.y - 24 - k * 14, w - 10, 11), color if k < power[i] else Color(color, 0.14))
		Pixel.centred(on, Vector2(w * i + w / 2.0, size.y - 7), SYSTEMS[i], 1, colors[i])
