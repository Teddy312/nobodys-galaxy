## The star systems of one galaxy, generated from a seed. Only the bubble and
## its frontier exist here; nothing is drawn.
class_name GalaxyMap
extends RefCounted

const SYSTEMS := 600
const RADIUS := 141.0         ## the same crowding as 300 stars in 100 light years
const LINKS := 5

## Real stars keep their names and places in every new game: light years from Sol,
## then galactic longitude and latitude. Stars further than the map reaches are not on it.
const REAL_STARS := [
	["Sol", 0.0, 0.0, 0.0], ["Alpha Centauri", 4.4, 315.7, -0.7], ["Barnard's Star", 6.0, 31.0, 14.1],
	["Wolf 359", 7.9, 244.1, 56.1], ["Sirius", 8.6, 227.2, -8.9], ["Epsilon Eridani", 10.5, 195.8, -48.1],
	["Procyon", 11.5, 213.7, 13.0], ["Tau Ceti", 11.9, 173.1, -73.4], ["Luyten's Star", 12.4, 212.3, 10.4],
	["Altair", 16.7, 47.7, -8.9], ["Vega", 25.0, 67.4, 19.2], ["Fomalhaut", 25.1, 20.5, -64.9],
	["Pollux", 33.8, 192.2, 23.4], ["Arcturus", 36.7, 15.1, 69.1], ["Capella", 43.0, 162.6, 4.6],
	["Castor", 51.0, 187.4, 22.5], ["Aldebaran", 65.0, 181.0, -20.3], ["Regulus", 79.0, 226.4, 48.9],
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
	var height := 0.0    ## light years above the plane, for the star map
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
	var points: Array[Vector2] = []
	var real := {}       ## index in points -> [name, height]
	for row in REAL_STARS:
		var flat: float = row[1] * cos(deg_to_rad(row[3]))
		real[points.size()] = [row[0], row[1] * sin(deg_to_rad(row[3]))]
		points.append(Vector2.from_angle(deg_to_rad(row[2])) * flat)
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
	var order := range(points.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return points[a].length_squared() < points[b].length_squared())

	var used := {}
	for i in points.size():
		var s := Star.new()
		var k: int = order[i]
		s.id = i
		s.pos = points[k]
		if real.has(k):
			s.name = real[k][0]
			s.height = real[k][1]
		else:
			s.name = _invent(rng, used)
			# The galaxy is a thin disc. Drawn from the place, not the shared dice.
			var high := RandomNumberGenerator.new()
			high.seed = hash(s.pos)
			s.height = high.randfn(0.0, 7.0)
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
