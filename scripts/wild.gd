## Sites worth searching, out in the wild on solid worlds: a ship that came down,
## ruins nobody remembers, a field of ore, a pirates' hideout. Which world has what is
## always the same for the same star, so nothing needs saving but what you have taken.
##
## Built flat, with +Y up and the site at the middle.
class_name Wild
extends RefCounted

const NAMES := {"WRECK": "WRECK", "RUIN": "RUINS", "ORE": "ORE FIELD", "HIDEOUT": "HIDEOUT",
	"ARCH": "STONE ARCH", "VOLCANO": "VOLCANO", "CANYON": "GREAT CANYON"}
## Rare sights that a survey of one fetches good money for.
const LANDMARKS := {"ARCH": 900, "VOLCANO": 700, "CANYON": 600}
## How close a search has to come to one: across, and above its foot.
const REACH := {"ARCH": [220.0, 300.0], "VOLCANO": [900.0, 900.0], "CANYON": [700.0, 300.0]}
const RARE := 0.12     ## share of worlds with a landmark
## How far the land is pressed level round one.
const RADIUS := 60.0


## The sites on a world, as [{"name", "kind", "dir"}]. `sure` gives it at least one.
static func on(star_seed: int, system: int, world: String, land: Surface, sure := false) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d wild %d %s" % [star_seed, system, world])
	var roll := rng.randf()
	var count := 0 if roll < 0.35 else 1 if roll < 0.7 else 2 if roll < 0.92 else 3
	if sure:
		count = maxi(count, 2)
	var out: Array = []
	for i in count:
		var what := rng.randf()
		var kind := "WRECK" if what < 0.4 else "ORE" if what < 0.7 else "HIDEOUT" if what < 0.86 else "RUIN"
		out.append({"name": "wild:%s:%d" % [world, i], "kind": kind, "dir": _dry(rng, land)})
	# Now and then a world has something to see that few others do.
	rng.seed = hash("%d landmark %d %s" % [star_seed, system, world])
	if rng.randf() < RARE or sure:
		var kind: String = LANDMARKS.keys()[rng.randi() % LANDMARKS.size()]
		if sure:
			kind = "ARCH" if world == "planet" else "VOLCANO"
		out.append({"name": "wild:%s:mark" % world, "kind": kind, "dir": _dry(rng, land)})
	return out


static func _dry(rng: RandomNumberGenerator, land: Surface) -> Vector3:
	var dir := Vector3.UP
	for k in 60:
		dir = Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()).normalized()
		if absf(dir.y) < 0.9 and land.shore(dir) > 0.025:
			break
	return dir


## {"node": Node3D, "boxes": Array of [middle, half]}
static func build(kind: String, number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var solid := MeshKit.new(12.0)
	var lit := MeshKit.new()
	var boxes: Array = []
	var block := func(at: Vector3, size: Vector3, colour: Color, basis := Basis.IDENTITY) -> void:
		solid.box(at, size, colour, basis)
		boxes.append([at, size / 2.0])
	var round := func() -> Vector3:
		var a := rng.randf() * TAU
		return Vector3(cos(a), 0, sin(a))
	match kind:
		"WRECK":
			# Come down hard: the hull broken in two, and what fell off along the way.
			var hull := Color("#8a8f9c")
			var lean := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, 0.22)
			block.call(lean * Vector3(0, 0, -8) + Vector3(0, 5, 0), Vector3(13, 9, 30), hull, lean)
			solid.box(lean * Vector3(0, 0, -27) + Vector3(0, 4, 0), Vector3(8, 6, 10), hull.darkened(0.2), lean)
			var tail := lean * Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.18)
			block.call(lean * Vector3(9, 0, 24) + Vector3(0, 4, 0), Vector3(12, 8, 18), hull.darkened(0.12), tail)
			for s: float in [-1.0, 1.0]:
				solid.box(lean * Vector3(s * 14, 0, -2) + Vector3(0, 3.0 + s * 2.0, 0), Vector3(18, 1.4, 11), Color("#a8552c"),
					lean * Basis(Vector3.FORWARD, s * 0.25))
				solid.box(lean * Vector3(9 + s * 4.0, 0, 35) + Vector3(0, 4, 0), Vector3(5, 5, 6), Color("#3c3f4a"), tail)
			for i in 26:
				var s := rng.randf_range(1.0, 4.0)
				solid.box(round.call() * rng.randf_range(20, 55) + Vector3(0, s * 0.2, 0), Vector3(s, s * 0.5, s * 1.4),
					hull.darkened(rng.randf() * 0.5), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.3))
			# Its beacon still blinks.
			lit.box(lean * Vector3(0, 11, -6) + Vector3(0, 5, 0), Vector3(1.6, 1.6, 1.6), Color("#ff5040"))
		"RUIN":
			var stone := Color("#6f6a7a")
			for i in 11:
				var a := TAU * i / 11.0
				var at := Vector3(cos(a), 0, sin(a)) * 34.0
				var tall := rng.randf_range(9, 30)
				if rng.randf() < 0.25:
					solid.box(at + Vector3(0, 2, 0), Vector3(tall, 4, 4.5), stone.darkened(0.2), Basis(Vector3.UP, rng.randf() * TAU))
				else:
					block.call(at + Vector3(0, tall / 2.0, 0), Vector3(5, tall, 5), stone.darkened(rng.randf() * 0.2), Basis(Vector3.UP, -a))
					lit.box(at * 0.91 + Vector3(0, tall * 0.6, 0), Vector3(1.2, 4, 1.2), Color("#5ff0e0"))
			for s: float in [-9.0, 9.0]:
				block.call(Vector3(s, 12, 0), Vector3(5, 24, 6), stone)
			solid.box(Vector3(0, 26, 0), Vector3(27, 5, 7), stone.darkened(0.1))
			solid.box(Vector3(0, 0.8, 0), Vector3(30, 1.6, 30), stone.darkened(0.3))
			lit.box(Vector3(0, 6, 0), Vector3(3.5, 7, 3.5), Color("#8ffff0"), Basis(Vector3.UP, PI / 4.0))
		"ORE":
			for i in 14:
				var s := rng.randf_range(6, 16)
				var at: Vector3 = round.call() * (rng.randf_range(0, 38) if i > 0 else 0.0)
				var tip := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
				block.call(at + Vector3(0, s * 0.25, 0), Vector3(s, s * 0.8, s * 0.9), Color("#5c4a42").darkened(rng.randf() * 0.25), tip)
				var glint := Color("#ffb84a") if number % 2 == 0 else Color("#b78aff")
				lit.box(at + Vector3(0, s * 0.75, 0), Vector3(s * 0.16, s * 0.7, s * 0.16), glint, tip)
		"ARCH":
			# One span of rock, taller than any tower, that the wind left standing.
			var rock := Color("#a5673f")
			for s: float in [-1.0, 1.0]:
				for k in 5:
					var wide := 34.0 - k * 3.5
					block.call(Vector3(s * (88.0 - k * 3.0), 16.0 + k * 30.0, rng.randf_range(-4, 4)), Vector3(wide, 34, wide * 0.8),
						rock.darkened(rng.randf() * 0.2), Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)))
			for i in 9:
				var x := -68.0 + i * 17.0
				block.call(Vector3(x, 166.0 + 22.0 * (1.0 - pow(x / 72.0, 2.0)), rng.randf_range(-3, 3)), Vector3(22, 20, 22),
					rock.darkened(rng.randf() * 0.2), Basis(Vector3.BACK, -x * 0.004))
		"VOLCANO":
			# Only the fire in its throat: the mountain itself is the land.
			for i in 16:
				var at: Vector3 = round.call() * rng.randf_range(0, 300)
				var s := rng.randf_range(40, 130)
				lit.box(at + Vector3(0, 4.0 + i * 0.2, 0), Vector3(s, 3, s), Color("#ff6a1c").lerp(Color("#ffc23c"), rng.randf()),
					Basis(Vector3.UP, rng.randf() * TAU))
			for i in 7:
				lit.box(Vector3(rng.randf_range(-40, 40), 420.0 + i * 130.0, rng.randf_range(-40, 40)), Vector3.ONE * (80.0 + i * 38.0),
					Color("#5a5450").lightened(i * 0.04), Basis(Vector3(1, 1, 0).normalized(), rng.randf() * TAU))
		"HIDEOUT":
			var tin := Color("#54504c")
			for i in 3:
				var at := Vector3(cos(TAU * i / 3.0 + 0.5), 0, sin(TAU * i / 3.0 + 0.5)) * 26.0
				var size := Vector3(rng.randf_range(15, 22), rng.randf_range(6, 9), rng.randf_range(11, 14))
				var face := Basis(Vector3.UP, -TAU * i / 3.0)
				block.call(at + Vector3(0, size.y / 2.0, 0), size, tin.darkened(rng.randf() * 0.25), face)
				solid.box(at + Vector3(0, size.y + 0.8, 0), Vector3(size.x * 1.1, 1.6, size.z * 1.1), Color("#7a2f28"), face)
				lit.box(at + Vector3(0, 2.5, 0), Vector3(size.x * 0.25, 2.2, size.z + 0.5), Color("#ffb050"), face)
			for i in 12:
				var at: Vector3 = round.call() * rng.randf_range(6, 16)
				solid.box(at + Vector3(0, 1.8, 0), Vector3(3.6, 3.6, 5.5),
					[Color("#c8a24a"), Color("#4a6a58"), Color("#8a4438")][i % 3], Basis(Vector3.UP, rng.randf() * TAU))
			solid.box(Vector3(38, 16, -10), Vector3(1.4, 32, 1.4), tin)
			lit.box(Vector3(38, 33, -10), Vector3(2.6, 2.6, 2.6), Color("#ff4030"))
	var node := Node3D.new()
	solid.add_to(node, MeshKit.material(Town._plates()))
	lit.add_to(node, MeshKit.material())
	return {"node": node, "boxes": boxes}
