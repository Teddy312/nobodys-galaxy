## The star systems of one galaxy, generated from a seed. Only the bubble and
## its frontier exist here; nothing is drawn.
class_name GalaxyMap
extends RefCounted

const SYSTEMS := 600
const RADIUS := 141.0         ## the same crowding as 300 stars in 100 light years
const LINKS := 5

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
	## Class of its sun, as in Atlas.SUNS, where it is fixed; -1 to have it drawn.
	var sun := -1
	## What settlers have called it since the game began, or "".
	var given := ""

	## What people call it now.
	func title() -> String:
		return name if given == "" else given


var stars: Array[Star] = []


## The stars are real ones in their real places (StarCatalogue.BUBBLE); only how rich
## their worlds are is drawn from the dice.
func generate(rng: RandomNumberGenerator) -> void:
	stars.clear()
	var rows: Array = StarCatalogue.BUBBLE.duplicate()
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		return Vector2(a[1], a[3]).length_squared() < Vector2(b[1], b[3]).length_squared())
	for i in rows.size():
		var row: Array = rows[i]
		var s := Star.new()
		s.id = i
		s.name = row[0]
		s.pos = Vector2(row[1], row[3])
		s.height = row[2]
		s.sun = row[4]
		# Squared, so rich worlds are rare and worth fighting over.
		s.food = 3.0 * pow(rng.randf(), 1.5)
		s.ore = 3.0 * pow(rng.randf(), 1.5)
		stars.append(s)
	_link()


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
