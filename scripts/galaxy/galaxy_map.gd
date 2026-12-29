## The star systems of one galaxy, generated from a seed. Only the bubble and
## its frontier exist here; nothing is drawn.
class_name GalaxyMap
extends RefCounted

const SYSTEMS := 300
const RADIUS := 100.0
const LINKS := 5

## Real stars keep their names in every new game.
const REAL_STARS := [
	"Sol", "Alpha Centauri", "Barnard's Star", "Sirius", "Procyon", "Tau Ceti",
	"Epsilon Eridani", "Vega", "Altair", "Fomalhaut", "Arcturus", "Capella",
	"Pollux", "Castor", "Aldebaran", "Regulus", "Spica", "Deneb", "Rigel",
	"Antares", "Mira", "Polaris", "Luyten's Star", "Wolf 359",
]
const HEADS := ["Ar", "Bel", "Cor", "Dra", "Esk", "Fen", "Gal", "Hol", "Ith",
	"Jun", "Kes", "Lor", "Mar", "Nev", "Or", "Pra", "Quil", "Ren", "Sab",
	"Tor", "Ul", "Ves", "Wyn", "Yar", "Zel"]
const TAILS := ["a", "an", "ara", "den", "dor", "eth", "ia", "is", "mouth",
	"on", "os", "ric", "rin", "ova", "un", "ys"]


class Star:
	var id: int
	var name: String
	var pos: Vector2
	var links: Array[int] = []
	var food: float      ## how well things grow, 0 is a dead world
	var ore: float
	var owner: int = -1  ## faction id, or -1
	var pop: float = 0.0
	var loyalty: float = 1.0
	var explored := false
	## What the Tharn leave behind: nothing left to settle.
	var consumed := false


var stars: Array[Star] = []


func generate(rng: RandomNumberGenerator) -> void:
	stars.clear()
	var points: Array[Vector2] = [Vector2.ZERO]
	var spacing := 7.0
	var tries := 0
	while points.size() < SYSTEMS:
		var p := Vector2.from_angle(rng.randf() * TAU) * RADIUS * sqrt(rng.randf())
		var free := true
		for q in points:
			if p.distance_squared_to(q) < spacing * spacing:
				free = false
				break
		tries += 1
		if free:
			points.append(p)
		elif tries > 4000:
			spacing *= 0.95
			tries = 0
	points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.length_squared() < b.length_squared())

	var used := {}
	for i in points.size():
		var s := Star.new()
		s.id = i
		s.pos = points[i]
		s.name = REAL_STARS[i] if i < REAL_STARS.size() else _invent(rng, used)
		# Squared, so rich worlds are rare and worth fighting over.
		s.food = 3.0 * pow(rng.randf(), 1.5)
		s.ore = 3.0 * pow(rng.randf(), 1.5)
		stars.append(s)
	_link()


func _invent(rng: RandomNumberGenerator, used: Dictionary) -> String:
	while true:
		var n: String = HEADS[rng.randi() % HEADS.size()] + TAILS[rng.randi() % TAILS.size()]
		if used.size() >= 300:
			n += " " + str(used.size())
		if not used.has(n):
			used[n] = true
			return n
	return ""


func _link() -> void:
	for s in stars:
		var near: Array = []
		for t in stars:
			if t != s:
				near.append([s.pos.distance_squared_to(t.pos), t.id])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for k in LINKS:
			var other: int = near[k][1]
			if not s.links.has(other):
				s.links.append(other)
			if not stars[other].links.has(s.id):
				stars[other].links.append(s.id)


func owned_by(faction: int) -> Array[Star]:
	var out: Array[Star] = []
	for s in stars:
		if s.owner == faction:
			out.append(s)
	return out
