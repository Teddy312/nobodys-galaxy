## What the dashboard screens show. Each function draws inside one screen's glass.
class_name Screens
extends RefCounted

const RADAR_RANGE := 500.0
const PAGES := ["SHIP", "MAP", "COMMS", "TRADE", "FLEET"]


## Where a point in space lands on the radar: top down around the ship, nose up.
## Returns the foot on the radar plane and the tip of its height stalk.
static func radar_point(glass: Rect2, flight: Flight, world: Vector3) -> Array:
	var local := flight.basis.inverse() * (world - flight.position)
	var flat := Vector2(local.x, local.z) / RADAR_RANGE
	if flat.length() > 1.0:
		flat = flat.normalized()
	var half := glass.size / 2.0 - Vector2(24, 24)
	var foot := glass.get_center() + flat * half
	var height := clampf(local.y / RADAR_RANGE, -0.5, 0.5) * half.y
	var tip := foot - Vector2(0, height)
	tip.y = clampf(tip.y, glass.position.y + 8, glass.end.y - 8)
	return [foot, tip]


static func radar(on: CanvasItem, glass: Rect2, flight: Flight, space: Space) -> void:
	var c := glass.get_center()
	var half := glass.size / 2.0 - Vector2(24, 24)
	for ring in [1.0, 0.5]:
		var points := PackedVector2Array()
		for i in 33:
			points.append(c + Vector2.from_angle(TAU * i / 32.0) * half * ring)
		on.draw_polyline(points, Brass.AMBER_DIM, 4)
	# The wedge you can see out of the window.
	for x in [-1.0, 1.0]:
		on.draw_line(c, c + Vector2(x * 0.45, -0.89) * half, Color(Brass.AMBER_DIM, 0.6), 4)
	var blips := []
	for rock in space.rocks:
		if rock.position.distance_to(flight.position) < RADAR_RANGE:
			blips.append([rock.position, Brass.AMBER_DIM.lightened(0.25), 12.0])
	blips.append([space.beacon.position, Brass.CYAN, 20.0])
	blips.append([space.rings[space.next_ring].position, Brass.CREAM, 20.0])
	for blip in blips:
		var p := radar_point(glass, flight, blip[0])
		var size: float = blip[2]
		on.draw_line(p[0], p[1], Color(blip[1], 0.5), 4)
		on.draw_rect(Pixel.snap(Rect2(p[1] - Vector2(size, size) / 2.0, Vector2(size, size))), blip[1])
	on.draw_rect(Pixel.snap(Rect2(c - Vector2(8, 8), Vector2(16, 16))), Brass.GREEN)


## A top down pixel drawing of the player's ship.
static func ship_art(on: CanvasItem, middle: Vector2, unit: float, color: Color, engine: float) -> void:
	# Half widths of each row, nose first.
	var rows := [1, 1, 2, 2, 3, 3, 3, 5, 7, 9, 10, 10, 4, 3]
	var top := middle.y - rows.size() * unit / 2.0
	for i in rows.size():
		var w: float = rows[i] * unit
		on.draw_rect(Rect2(middle.x - w, top + i * unit, w * 2.0, unit), color)
	on.draw_rect(Rect2(middle.x - unit, top + 4 * unit, unit * 2, unit * 3), Brass.GLASS)
	for x in [-2.0, 1.0]:
		on.draw_rect(Rect2(middle.x + x * unit, top + rows.size() * unit, unit, unit * (0.5 + engine * 2.5)), Brass.CYAN)


static func ship(on: CanvasItem, glass: Rect2, flight: Flight, armed: bool) -> void:
	var unit := maxf(floorf(glass.size.y / 80.0) * 4.0, 4.0)
	var x := glass.position.x + glass.size.x * 0.24
	ship_art(on, Vector2(x, glass.get_center().y - unit), unit, Brass.AMBER, flight.throttle)
	var at := Vector2(glass.position.x + glass.size.x * 0.48, glass.position.y + glass.size.y * 0.06)
	var line := minf((glass.size.y * 0.94 - 35) / 3.0, 64.0)
	Pixel.text(on, at, "HULL    100%", 5, Brass.AMBER)
	Pixel.text(on, at + Vector2(0, line), "SHIELD  100%", 5, Brass.AMBER)
	Pixel.text(on, at + Vector2(0, line * 2), "ENGINE  %d%%" % roundi(flight.throttle * 100), 5, Brass.AMBER)
	Pixel.text(on, at + Vector2(0, line * 3), "DRIFTING" if flight.drifting else ("WEAPONS ARMED" if armed else "WEAPONS SAFE"), 5,
		Brass.RED if armed else Brass.CREAM)


## The whole system seen from above.
static func map(on: CanvasItem, glass: Rect2, flight: Flight, space: Space) -> void:
	var low := Vector2(-140, -450)
	var high := Vector2(330, 140)
	var span := high - low
	var scale := minf((glass.size.x - 40) / span.x, (glass.size.y - 40) / span.y)
	var place := func(world: Vector3) -> Vector2:
		var p := glass.get_center() + (Vector2(world.x, world.z) - (low + high) / 2.0) * scale
		return p.clamp(glass.position + Vector2(12, 12), glass.end - Vector2(12, 12))
	for i in space.rings.size():
		var color := Brass.CREAM if i == space.next_ring else Brass.AMBER_DIM
		on.draw_rect(Pixel.snap(Rect2(place.call(space.rings[i].position) - Vector2(8, 8), Vector2(16, 16))), color)
	var beacon: Vector2 = place.call(space.beacon.position)
	on.draw_rect(Pixel.snap(Rect2(beacon - Vector2(24, 4), Vector2(48, 8))), Brass.CYAN)
	on.draw_rect(Pixel.snap(Rect2(beacon - Vector2(4, 16), Vector2(8, 32))), Brass.CYAN)
	Pixel.text(on, beacon + Vector2(36, -14), "BEACON", 4, Brass.CYAN)
	var me: Vector2 = place.call(flight.position)
	var nose := Vector2(flight.forward().x, flight.forward().z)
	nose = nose.normalized() if nose.length() > 0.05 else Vector2.UP
	var side := nose.orthogonal() * 16
	on.draw_colored_polygon(PackedVector2Array([me + nose * 28, me - nose * 14 + side, me - nose * 14 - side]), Brass.GREEN)


static func lines(on: CanvasItem, glass: Rect2, rows: Array) -> void:
	var line := minf(glass.size.y / (rows.size() + 1), 56.0)
	for i in rows.size():
		Pixel.text(on, glass.position + Vector2(28, line * (i + 0.6)), rows[i][0], 5, rows[i][1])


static func comms(on: CanvasItem, glass: Rect2) -> void:
	lines(on, glass, [["BEACON 7 AUTOMATED CALL:", Brass.CYAN], ["SAFE FLIGHT, PILOT.", Brass.AMBER],
		["", Brass.AMBER], ["NO OTHER SHIPS IN RANGE.", Brass.AMBER_DIM]])


static func trade(on: CanvasItem, glass: Rect2) -> void:
	lines(on, glass, [["CARGO HOLD  0/12", Brass.AMBER], ["CREDITS  0", Brass.AMBER],
		["", Brass.AMBER], ["TRADING COMES LATER.", Brass.AMBER_DIM]])


static func fleet(on: CanvasItem, glass: Rect2) -> void:
	lines(on, glass, [["YOUR FLEET: 1 SHIP", Brass.AMBER], ["> THIS ONE, FLOWN BY YOU", Brass.CREAM],
		["", Brass.AMBER], ["HIRING CAPTAINS COMES LATER.", Brass.AMBER_DIM]])
