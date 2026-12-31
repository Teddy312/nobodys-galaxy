## The rest of the Milky Way, beyond the systems the simulation knows: some hundred
## thousand million stars, made a cube at a time as they are looked at, and the real
## catalogued ones in their real places. The same in every game. Light years from Sol,
## x towards the galaxy's centre, y out of its plane, z along galactic longitude 90.
## No scene code here.
class_name MilkyWay
extends RefCounted

const SECTOR := 20.0            ## light years along one side of a cube
const MADE := 1 << 45           ## ids of made-up stars start here
const REAL := 1 << 46           ## and of catalogued ones here
const CENTRE := Vector3(26600.0, 0, 0)
const EDGE := 50000.0           ## from the centre
const KPC := 3261.6
const AT_SOL := 0.004           ## stars to the cubic light year round here
const DISC_LENGTH := 8500.0     ## the disc thins by 1/e over this far out
const DISC_HEIGHT := 980.0      ## and up
const CROWDED := 160            ## most stars made in one cube, near the centre
const CATALOGUED := 25.0        ## inside this the real stars are all known: none are made up
const KEEP := 4000              ## cubes held before they are made afresh
## How common each class of Atlas.SUNS really is.
const SHARE := [0.76, 0.12, 0.08, 0.035, 0.005]
## Spiral arms after Reid et al. 2019 (arXiv 1910.03357): radius at the kink (kpc), its
## azimuth (degrees from the Sun towards rotation), pitch either side, stretch measured,
## and pitch carried on beyond it.
const ARMS := [
	[4.91, 23.0, 14.1, 12.1, 0.0, 104.0, 12.0, 12.0],    # Scutum-Centaurus
	[8.87, 40.0, 10.3, 8.7, -23.0, 115.0, 10.0, 9.0],    # Perseus
	[6.04, 24.0, 17.1, 1.0, 2.0, 97.0, 12.0, 12.0],      # Sagittarius
	[4.46, 18.0, -1.0, 19.5, 5.0, 60.0, 12.0, 12.0],     # Norma
	[12.24, 18.0, 3.0, 9.4, -16.0, 71.0, 9.0, 12.0],     # Outer
	[8.26, 9.0, 11.4, 11.4, -8.0, 34.0, 11.4, 11.4],     # Local
]

const ARM_NAMES := ["SCUTUM ARM", "PERSEUS ARM", "SAGITTARIUS ARM", "NORMA ARM", "OUTER ARM", "ORION ARM"]

var _cubes := {}                ## Vector3i -> Array[int] of ids
var _made := {}                 ## made-up id -> GalaxyMap.Star
var _catalogue := {}            ## id -> GalaxyMap.Star, for the real ones
var _shelved := {}              ## Vector3i -> Array[int] of real ids


func _init() -> void:
	for i in StarCatalogue.STARS.size():
		var row: Array = StarCatalogue.STARS[i]
		var s := _star(REAL + i, row[0], Vector3(row[1], row[2], row[3]), row[4])
		_catalogue[s.id] = s
		var key := cube_of(Vector3(row[1], row[2], row[3]))
		if not _shelved.has(key):
			_shelved[key] = []
		_shelved[key].append(s.id)
	for i in BlackHoles.ROWS.size():
		var at := BlackHoles.at(i)
		var s := _star(BlackHoles.ID + i, BlackHoles.ROWS[i][0], at, 0)
		_catalogue[s.id] = s
		var key := cube_of(at)
		if not _shelved.has(key):
			_shelved[key] = []
		_shelved[key].append(s.id)
	for i in StarKinds.EXTRA.size():
		var at := StarKinds.extra_at(i)
		var what: String = StarKinds.EXTRA[i][4]
		var s := _star(StarKinds.EXTRA_ID + i, StarKinds.EXTRA[i][0], at, {"WOLF_RAYET": 4, "YOUNG": 1}.get(what, 0))
		_catalogue[s.id] = s
		var key := cube_of(at)
		if not _shelved.has(key):
			_shelved[key] = []
		_shelved[key].append(s.id)


static func cube_of(at: Vector3) -> Vector3i:
	return Vector3i((at / SECTOR).floor())


static func _star(id: int, name: String, at: Vector3, sun: int) -> GalaxyMap.Star:
	var s := GalaxyMap.Star.new()
	s.id = id
	s.name = name
	s.pos = Vector2(at.x, at.z)
	s.height = at.y
	s.sun = sun
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("mw ground %d" % id)
	s.food = 3.0 * pow(rng.randf(), 1.5)
	s.ore = 3.0 * pow(rng.randf(), 1.5)
	return s


## How far along an arm's curve the radius is, at an azimuth.
static func _arm_radius(arm: Array, beta: float) -> float:
	var held := clampf(beta, arm[4], arm[5])
	var r: float = arm[0] * exp(-deg_to_rad(held - arm[1]) * tan(deg_to_rad(arm[2] if held < arm[1] else arm[3])))
	if beta < arm[4]:
		r *= exp(deg_to_rad(arm[4] - beta) * tan(deg_to_rad(arm[6])))
	elif beta > arm[5]:
		r *= exp(-deg_to_rad(beta - arm[5]) * tan(deg_to_rad(arm[7])))
	return r


## 1 in the middle of a spiral arm, 0 well between two.
static func arm(at: Vector3) -> float:
	var out := Vector2(at.x - CENTRE.x, at.z - CENTRE.z)
	var r := out.length() / KPC
	if r < 3.0 or r > EDGE / KPC:
		return 0.0
	var beta := rad_to_deg(atan2(out.y, -out.x))
	var width := 0.2 + 0.035 * maxf(r - 4.0, 0.0)
	var best := 0.0
	for a: Array in ARMS:
		for turn in [-360.0, 0.0, 360.0]:
			if beta + turn < a[4] - 200.0 or beta + turn > a[5] + 160.0:
				continue
			var off := (r - _arm_radius(a, beta + turn)) / width
			best = maxf(best, exp(-off * off))
	return best


## Stars to the cubic light year: the disc, a tenth thicker in the arms, the bulge and
## the bar through the middle.
static func density(at: Vector3) -> float:
	var out := Vector2(at.x - CENTRE.x, at.z - CENTRE.z)
	var r := out.length()
	var disc := AT_SOL * exp((CENTRE.x - r) / DISC_LENGTH - absf(at.y) / DISC_HEIGHT) \
		* clampf((EDGE - r) / 8000.0, 0.0, 1.0)
	if disc > 0.0:
		disc *= 1.0 + 0.1 * arm(at)
	var bulge := 0.13 * exp(-0.5 * (pow(r / 2600.0, 2) + pow(at.y / 1500.0, 2)))
	# The bar lies 30 degrees off the line to the Sun, some 16,000 light years either side.
	var along := out.x * -0.866 + out.y * 0.5
	var across := out.x * 0.5 + out.y * 0.866
	var bar := 0.02 * exp(-0.5 * (pow(across / 1500.0, 2) + pow(at.y / 700.0, 2))) * clampf((16300.0 - absf(along)) / 4000.0, 0.0, 1.0)
	return disc + bulge + bar


## The ids of the stars in one cube.
func cube(key: Vector3i) -> Array:
	if _cubes.has(key):
		return _cubes[key]
	if _cubes.size() >= KEEP:
		_cubes.clear()
		_made.clear()
	var out: Array = _shelved.get(key, []).duplicate()
	var middle := (Vector3(key) + Vector3.ONE * 0.5) * SECTOR
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("mw %d %d %d" % [key.x, key.y, key.z])
	var count := mini(floori(density(middle) * SECTOR * SECTOR * SECTOR + rng.randf()), CROWDED)
	var share := SHARE.duplicate()
	# Young hot stars are born in the arms, which is why those shine.
	var young := arm(middle)
	share[3] += 0.015 * young
	share[4] += 0.01 * young
	for i in count:
		var at := (Vector3(key) + Vector3(rng.randf(), rng.randf(), rng.randf())) * SECTOR
		var roll := rng.randf() * (1.0 + 0.025 * young)
		var sun := 0
		while sun < share.size() - 1 and roll > share[sun]:
			roll -= share[sun]
			sun += 1
		if at.length() < CATALOGUED:
			continue
		var id := _id(key, i)
		_made[id] = _star(id, _name(key, i), at, sun)
		out.append(id)
	_cubes[key] = out
	return out


static func _id(key: Vector3i, number: int) -> int:
	return MADE | ((key.x + 4096) << 31) | ((key.z + 4096) << 18) | ((key.y + 512) << 8) | number


static func _key(id: int) -> Vector3i:
	return Vector3i(((id >> 31) & 8191) - 4096, ((id >> 8) & 1023) - 512, ((id >> 18) & 8191) - 4096)


static func _base36(number: int, places: int) -> String:
	var out := ""
	for i in places:
		out = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"[number % 36] + out
		number /= 36
	return out


## A catalogue number that says where the star is: "NG 3KF-E8-35S-4".
static func _name(key: Vector3i, number: int) -> String:
	return "NG %s-%s-%s-%d" % [_base36(key.x + 4096, 3), _base36(key.y + 512, 2), _base36(key.z + 4096, 3), number]


## The id a made-up star's catalogue number says, or -1 if there is no such star.
func find(name: String) -> int:
	var parts := name.to_upper().trim_prefix("NG ").split("-")
	if not name.to_upper().begins_with("NG ") or parts.size() != 4 or not parts[3].is_valid_int():
		return -1
	var numbers: Array = []
	for part: String in [parts[0], parts[1], parts[2]]:
		var n := 0
		for c in part:
			var digit := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(c)
			if digit < 0:
				return -1
			n = n * 36 + digit
		numbers.append(n)
	var key := Vector3i(numbers[0] - 4096, numbers[1] - 512, numbers[2] - 4096)
	var id := _id(key, parts[3].to_int())
	return id if parts[3].to_int() < CROWDED and cube(key).has(id) else -1


## Which spiral arm a place is in, or "".
static func arm_name(at: Vector3) -> String:
	var out := Vector2(at.x - CENTRE.x, at.z - CENTRE.z)
	var r := out.length() / KPC
	var beta := rad_to_deg(atan2(out.y, -out.x))
	var width := 0.2 + 0.035 * maxf(r - 4.0, 0.0)
	var best := ""
	var close := 1.3
	for i in ARMS.size():
		var a: Array = ARMS[i]
		for turn in [-360.0, 0.0, 360.0]:
			if beta + turn < a[4] - 200.0 or beta + turn > a[5] + 160.0:
				continue
			var off := absf(r - _arm_radius(a, beta + turn)) / width
			if off < close and r > 3.0 and r < EDGE / KPC:
				close = off
				best = ARM_NAMES[i]
	return best


## A star by its id, or null if there is none with it.
func star(id: int) -> GalaxyMap.Star:
	if id >= REAL:
		return _catalogue.get(id)
	if not _made.has(id):
		var key := _key(id)
		# A cube made before may have been cleared away.
		_cubes.erase(key)
		cube(key)
	return _made.get(id)


## The ids of every star within `reach` light years of a place.
func near(at: Vector3, reach: float) -> Array:
	var out: Array = []
	var low := cube_of(at - Vector3.ONE * reach)
	var high := cube_of(at + Vector3.ONE * reach)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				for id: int in cube(Vector3i(x, y, z)):
					var s: GalaxyMap.Star = _catalogue[id] if id >= REAL else _made[id]
					var dx := s.pos.x - at.x
					var dy := s.height - at.y
					var dz := s.pos.y - at.z
					if dx * dx + dy * dy + dz * dz <= reach * reach:
						out.append(id)
	return out
