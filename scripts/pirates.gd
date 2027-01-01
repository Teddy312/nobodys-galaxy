## The pirates: real bands with a den, a name and a few ships each. They move between
## the systems near their den, and whoever ambushes you or a trader is one of them.
## Destroy their ships and they are gone until the den sends new ones. No scene code.
class_name Pirates
extends RefCounted

const BANDS_PER_DEN := 4
const ROAM := 2                  ## gates a band goes from its den
const MOVE_MIN := 300.0          ## seconds it works one system before moving on
const MOVE_MAX := 720.0
const REPLACE := 360.0           ## seconds until the den has a new ship flying
const NAMES := ["ASH BLADE", "RED HAND", "GRAVE DOG", "IRON TICK", "DUSK JACKAL", "SCRAP KING",
	"BLACK COIN", "VOID RAT", "BROKEN FANG", "SALT HOUND", "NIGHT OWL", "RUST CROW",
	"HOLLOW EYE", "BONE LANTERN", "COLD HOOK", "STRAY SHARK"]


class Band:
	var id := 0
	var name := ""
	var den := -1                ## system
	var at := -1                 ## the system it is working now
	var most := 3                ## ships when at full strength
	var ships: Array[int] = []   ## the numbers of those still flying
	var move_at := 0.0           ## by the market's clock
	var due: Array = []          ## [when, number] of ships the den is replacing

	## The bigger bands out of the dens have a gunship with them. The gang at home,
	## which a new pilot meets, does not.
	func has_gunship() -> bool:
		return den >= 0 and most >= 3 and ships.size() >= 2

	func ship(number: int) -> String:
		return "%s %d" % [name, number]


var bands := {}                  ## id -> Band
var wanted := {}                 ## ids with a price on them: those stay where they are
var _market: Market
var _rng := RandomNumberGenerator.new()


func _init(market: Market) -> void:
	_market = market
	_rng.seed = 11 if market.atlas == null else hash("%d pirates" % market.atlas.seed_value)
	var home := -1 if market.atlas == null else market.atlas.home()
	# A gang that never leaves home: the ones a new pilot meets.
	_raise(home, 3)
	bands[1].den = -2
	bands[1].at = home
	var dens: Array = market.systems.keys().filter(func(id: int) -> bool: return market.systems[id].den and id != home)
	dens.sort()
	for den: int in dens:
		for i in BANDS_PER_DEN:
			_raise(den, _rng.randi_range(2, 3))


func _raise(den: int, ships: int) -> void:
	var band := Band.new()
	band.id = bands.size() + 1
	band.name = NAMES[_rng.randi() % NAMES.size()]
	band.den = den
	band.at = den
	band.most = ships
	for n in ships:
		band.ships.append(n + 1)
	bands[band.id] = band
	if den >= 0:
		for i in _rng.randi() % 5:
			_move(band)
	band.move_at = _rng.randf_range(0.0, MOVE_MAX)


## Replacements arrive and bands move on. The one in the player's system waits for them
## to leave, so nobody vanishes under their nose.
func tick(clock: float, player_at: int) -> void:
	for band: Band in bands.values():
		while not band.due.is_empty() and band.due[0][0] <= clock:
			band.ships.append(band.due.pop_front()[1])
		if clock >= band.move_at:
			band.move_at = clock + _rng.randf_range(MOVE_MIN, MOVE_MAX)
			if band.den >= 0 and band.at != player_at and not wanted.has(band.id):
				_move(band)


func _move(band: Band) -> void:
	var sys: Market.Sys = _market.systems.get(band.at)
	if sys == null:
		return
	var near: Array = _market._within(band.den).filter(func(row: Array) -> bool: return row[1] <= ROAM).map(func(row: Array) -> int: return row[0])
	# A defence station holds its system: bands go round it.
	var next: Array = sys.links.filter(func(id: int) -> bool: return near.has(id) and _market.systems.has(id) and (id == band.den or _market.place(id, "kestrel_guard") == null))
	if not next.is_empty():
		band.at = next[_rng.randi() % next.size()]


## The bands with ships to fly that are working a system.
func here(system: int) -> Array:
	return bands.values().filter(func(b: Band) -> bool: return b.at == system and not b.ships.is_empty())


## The strongest of them, or null.
func strongest(system: int) -> Band:
	var best: Band = null
	for band: Band in here(system):
		if best == null or band.ships.size() > best.ships.size():
			best = band
	return best


## A ship of theirs is destroyed. The den has another out after a while.
func kill(id: int, number: int, clock: float) -> void:
	var band: Band = bands.get(id)
	if band != null and band.ships.has(number):
		band.ships.erase(number)
		band.due.append([clock + REPLACE, number])


func pack(clock: float) -> Array:
	return bands.values().map(func(b: Band) -> Array:
		return [b.id, b.name, b.den, b.at, b.most, b.ships.duplicate(), b.move_at - clock,
			b.due.map(func(d: Array) -> Array: return [d[0] - clock, d[1]])])


func unpack(rows: Array, clock: float) -> void:
	if rows.is_empty():
		return
	bands.clear()
	for row: Array in rows:
		var b := Band.new()
		b.id = row[0]
		b.name = row[1]
		b.den = row[2]
		b.at = row[3]
		b.most = row[4]
		b.ships.assign(row[5])
		b.move_at = clock + row[6]
		b.due = (row[7] as Array).map(func(d: Array) -> Array: return [clock + d[0], d[1]])
		bands[b.id] = b
