## What every world looks like, and where a system keeps its asteroid belt. The looks
## themselves are drawn by scripts/worlds.gdshaderinc. No scene code here.
class_name Worlds
extends RefCounted

enum { BARREN, DESERT, OCEAN, EARTHLIKE, ICE, LAVA, TOXIC, GAS, ICE_GIANT, RINGED,
	ICE_MOON, VOLCANIC, CRATERED, SHATTERED, NIGHTGLOW, EYE, LUMP }
## Sol's own, drawn from a painted map each: name -> kind (which sets its air).
const SOL := {"MERCURY": 100, "VENUS": 103, "EARTH": 101, "MARS": 102, "JUPITER": 104, "SATURN": 104,
	"URANUS": 105, "NEPTUNE": 106, "LUNA": 100, "IO": 100, "EUROPA": 100, "GANYMEDE": 100, "CALLISTO": 100,
	"TITAN": 107, "ENCELADUS": 100, "RHEA": 100, "TITANIA": 100, "OBERON": 100, "TRITON": 100}
## Kestrel's system is always the same.
const HOME := {"p1": LAVA, "planet": EARTHLIKE, "giant": GAS, "moon": CRATERED, "m2": ICE_MOON,
	"p4": ICE_GIANT}
const RING := Color("#d9c39a")
const FAINT_RING := Color("#5b6c74")


## Gives each planet and moon in a layout its "look", and "hue", "map" and "ring" where
## it has them. `mild` is how far from the sun water stays wet.
static func dress(layout: Array, seed_value: int, sun_class: String, mild: float,
		settled: bool, home: bool, sol: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var by := {}
	for p: Dictionary in layout:
		by[p.name] = p
	for p: Dictionary in layout:
		if p.radius <= 0.0 or p.kind == "star":
			continue
		if sol:
			_sol(p)
			continue
		if home and HOME.has(p.name):
			p.look = HOME[p.name]
		else:
			# A moon is as warm as the world it circles.
			var round_sun: Dictionary = p
			while round_sun.parent != "sun":
				round_sun = by[round_sun.parent]
			var warmth: float = round_sun.distance / mild
			match p.kind:
				"moon":
					p.look = _moon(rng, warmth, p.distance / by[p.parent].radius)
				"giant":
					p.look = RINGED if rng.randf() < 0.3 else (ICE_GIANT if warmth > 3.5 and rng.randf() < 0.8 else GAS)
				_:
					p.look = _planet(rng, p.name, warmth, settled, sun_class)
		if p.look == RINGED:
			p.ring = RING
		# Two of a kind are not quite the same colour.
		if not home and p.look in [BARREN, DESERT, TOXIC, GAS, RINGED, CRATERED, SHATTERED]:
			p.hue = rng.randf_range(-0.05, 0.05)
		if p.look == EYE:
			p.locked = true
		if not home:
			_style(p, hash("%d style %s" % [seed_value, p.name]))


## What sets this world apart from others of its kind: where its features lie, how much
## sea or lava it has, how cloudy it is, the colour of what grows and how far its ice comes.
static func _style(p: Dictionary, number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var axis := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
	p.rot = Basis(axis, rng.randf() * TAU)
	# Most green worlds are near green; now and then one grows red, gold or violet.
	var colour := rng.randf_range(-0.07, 0.07)
	if rng.randf() < (0.4 if p.look in [EARTHLIKE, OCEAN, GAS, ICE_GIANT, RINGED] else 0.25):
		colour = rng.randf_range(0.18, 0.5) * (1.0 if rng.randf() < 0.5 else -1.0)
	p.style = Vector4(rng.randf_range(-0.055, 0.055), rng.randf_range(-0.85, 0.7), colour, rng.randf_range(-0.2, 0.15))
	if p.look == RINGED:
		p.ring = [RING, Color("#9fb4c8"), Color("#c89a7a"), Color("#e8e0d0"), FAINT_RING][rng.randi() % 5]


static func _sol(p: Dictionary) -> void:
	if p.label == "PHOBOS" or p.label == "DEIMOS":
		p.look = LUMP
		return
	p.look = SOL.get(p.label, CRATERED)
	if SOL.has(p.label):
		p.map = (p.label as String).to_lower()
	if p.label == "SATURN":
		p.ring = RING
	elif p.label == "URANUS":
		p.ring = FAINT_RING


static func _pick(rng: RandomNumberGenerator, from: Array) -> int:
	return from[rng.randi() % from.size()]


static func _planet(rng: RandomNumberGenerator, name: String, warmth: float, settled: bool,
		sun_class: String) -> int:
	# The one where people would build.
	if name == "planet":
		if settled:
			return _pick(rng, [EARTHLIKE, EARTHLIKE, EARTHLIKE, EARTHLIKE, OCEAN, OCEAN, DESERT, DESERT])
		if sun_class == "RED DWARF" and rng.randf() < 0.3:
			return EYE
		return _pick(rng, [EARTHLIKE, OCEAN, DESERT, DESERT, BARREN, ICE])
	if warmth < 0.4:
		return _pick(rng, [LAVA, LAVA, LAVA, BARREN])
	if warmth < 0.75:
		return _pick(rng, [LAVA, BARREN, DESERT, TOXIC])
	if warmth < 1.6:
		return _pick(rng, [DESERT, OCEAN, TOXIC, BARREN])
	# The strange ones only where nobody has settled.
	if not settled and rng.randf() < 0.18:
		return _pick(rng, [SHATTERED, NIGHTGLOW])
	return _pick(rng, [ICE, ICE, BARREN, TOXIC])


static func _moon(rng: RandomNumberGenerator, warmth: float, out: float) -> int:
	# Close in to a big world, the tides keep a moon molten.
	if out < 10.0 and rng.randf() < 0.3:
		return VOLCANIC
	if warmth < 1.6:
		return VOLCANIC if rng.randf() < 0.12 else CRATERED
	return ICE_MOON if rng.randf() < 0.55 else CRATERED


## The system's asteroid belt: how far from the sun its middle runs, or 0 for none.
## It lies between the last small world and the first giant, where there is room.
static func belt(layout: Array, seed_value: int, mild: float, sol: bool) -> float:
	if sol:
		return 2.7 * StarSystem.AU
	var giant := INF
	for p: Dictionary in layout:
		if p.kind == "giant":
			giant = minf(giant, p.distance)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	if giant == INF or rng.randf() > 0.6 or giant < mild * 1.4:
		return 0.0
	return lerpf(mild * 1.2, giant * 0.85, rng.randf())
