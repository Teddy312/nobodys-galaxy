## The Tharn: a swarm that sleeps at a nest far out in the Milky Way. Somebody takes
## something from it, a faction's salvage crew or the pilot, and they wake. First there
## is dread: ships and listening posts vanishing, closer each time, with wreckage the
## pilot can go and look at. Then, without warning, they fall on a settled system. A
## recording brought back from a wreck gets that system reinforced first. The Tharn
## themselves are never seen. Where they win they build a hive, and from their hives
## they come on, system by system, until the hives are burned out: slowly by a power's
## ships from outside, or at once by a pilot who gets to the core. It is over when no
## hive stands and the queen at the nest is dead. A relic, out of the nest or dug out
## of some old ruin, draws them to whoever holds it. No scene code here.
class_name Tharn
extends RefCounted

const CULTURE := 5            ## what their ships answer to, beside the five human cultures
const RELIC := "THARN RELIC"

const WAKE_AFTER := [21600.0, 43200.0]  ## seconds of play before a salvage crew finds them: 6 to 12 hours
const HINT_AFTER := 1200.0    ## when spacers first mention the old warnings
const NEST_OUT := 150.0       ## light years from home to the nest
const DREAD := 2700.0         ## from waking to the strike
const RUMOUR_AT := [0.04, 0.2, 0.4, 0.6, 0.8]   ## when in the dread each rumour goes out,
const RUMOUR_WAY := [0.15, 0.3, 0.45, 0.6, 0.75]  ## and how far along from the nest it happens
const SIEGE := 600.0          ## a strike nobody fights is over after this
const SWARM := 90             ## small pyramids in the first strike
const LOCKED := [1, 14, 30]   ## small pyramids in a ship of each size
const AT_ONCE := [0, 2, 0]    ## locked ships of each size they arrive as; more lock together as they come
const GUARD_GUNS := 3.0       ## what the stations' own guns are worth
const REINFORCE := 40         ## warships sent when the defenders have been warned
const REWARD := 1500          ## for the recording
const BOUNTY := 2000           ## for breaking the swarm alongside them
const WATCH := 30              ## ships a station under attack has at the least
const RELIC_PRICE := 12000

const GAP := [1800.0, 2700.0]   ## seconds of play from one strike to the next massing
const NOTICE := 900.0           ## and from massing to the strike
const REINFORCE_LATER := 20     ## warships sent unasked, now that they have seen them
const GROWN := 5400.0           ## a hive this old has grown
const CONSUMES := 14400.0       ## and this old has eaten the system: retaken, it stays dead
const CORE := 100.0             ## what a hive's heart can take
const GRIND_EVERY := 600.0      ## a neighbouring power's ships wear at it this often,
const GRIND := [6.0, 4.0, 2.0]  ## less the older it is,
const GRIND_COST := 2           ## and lose this many corvettes doing it
const GRIND_NAVY := 20          ## a navy smaller than this stays at home
const GUARD_CELLS := [40, 60, 80]  ## small pyramids about a hive, by age
const HIVE_HELP := [24, 2]      ## corvettes and frigates that hold them off while you go in
const SURVIVORS := 3            ## parties in hiding, waiting to be taken off
const SURVIVOR := "SURVIVORS"
const SURVIVOR_PAY := 1200      ## for each party brought to a station
const HIVE_BOUNTY := 8000       ## for burning out a hive from the inside
const NEST_GUARD := 100         ## small pyramids about the queen
const QUEEN_BOUNTY := 25000     ## for killing her
const VICTORY_PAY := 25000      ## more, to the pilot who was there at the end
const RUIN_RELIC := 0.2         ## share of old ruins with a relic in them

const RUMOURS := [
	"A SURVEY SHIP HAS VANISHED OUT BY %s.",
	"THE LISTENING POST AT %s HAS GONE SILENT.",
	"SALVAGERS FIND A HULL CUT INTO PERFECT TRIANGLES NEAR %s.",
	"THREE FREIGHTERS ARE OVERDUE FROM BEYOND %s.",
	"SPACERS SWEAR THEY SAW LIGHTS MOVING AS ONE OFF %s.",
]

var history: History
var state := "asleep"         ## "asleep", "dread", "strike", "struck" or "won"
var nest := -1                ## the star they sleep at
var wake_due := 0.0
var hint_due := 0.0
var strike_at := 0.0          ## in dread: when they fall; in the strike: when they fell
var woke_at := 0.0
var target := -1              ## the settled system they make for
var cells := 0                ## small pyramids left in the strike
var rumours: Array = []       ## {t, star, text, out}
var recording := false        ## the pilot carries proof, not yet handed in
var warned := false           ## it has been, and the target reinforced
var shards_left := {}         ## star of a silent wreck -> shards still lurking there
var relic_taken := false
var relic_at := -1            ## the system the pilot sold the relic in
var held_off := false         ## the first strike was beaten
var next_due := 0.0           ## when the swarm next masses
var hives := {}               ## system -> {t, core, was, pop, saved, guard, dead}
var dead := {}                ## systems eaten to nothing, their hive since burned out
var lost := {}                ## system taken -> the culture that had built there
var grind_due := 0.0
var alliance: Alliance        ## the factions, drawn together against them
var aid := {}                 ## in a strike: power -> the ships it has sent to help
var queen_dead := false
var nest_guard := NEST_GUARD
var fallen := false           ## nothing but home is left: they have all but won
var pilot_at := -1            ## where the pilot is, and
var carried := false          ## whether a relic is in their hold; both told by the game
var _rng := RandomNumberGenerator.new()


func _init(its_history: History) -> void:
	history = its_history
	alliance = Alliance.new(its_history)
	_rng.randomize()


## A galaxy nobody has disturbed yet.
func begin(clock: float) -> void:
	state = "asleep"
	wake_due = clock + _rng.randf_range(WAKE_AFTER[0], WAKE_AFTER[1])
	hint_due = clock + HINT_AFTER
	target = -1
	cells = 0
	rumours = []
	recording = false
	warned = false
	shards_left = {}
	relic_taken = false
	relic_at = -1
	held_off = false
	nest = -1
	next_due = 0.0
	hives = {}
	dead = {}
	lost = {}
	history.atlas.lost = lost
	grind_due = 0.0
	aid = {}
	queen_dead = false
	nest_guard = NEST_GUARD
	fallen = false
	alliance.begin()


## Found the first time it is asked for; the same all game.
func nest_star() -> int:
	if nest >= 0:
		return nest
	var atlas := history.atlas
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("tharn nest %d" % atlas.seed_value)
	var home := atlas.at(atlas.home())
	for i in 20:
		var way := Vector2.from_angle(rng.randf() * TAU)
		var id := atlas.nearest(home + Vector3(way.x, 0, way.y) * NEST_OUT)
		if id >= atlas.sim.map.stars.size() and not BlackHoles.is_hole(id):
			nest = id
			break
	return nest


## The settled system they would fall on from their nest: the nearest that somebody holds.
func frontier() -> int:
	var atlas := history.atlas
	var best := -1
	var least := INF
	for s in history.sim.map.stars:
		if atlas.holder(s.id) < 0 or not atlas.settled(s.id) or ruined(s.id):
			continue
		var d := atlas.distance(nest_star(), s.id)
		if d < least:
			least = d
			best = s.id
	return best


## Time passes. `engaged` is set while the pilot is in the fight itself. Returns what
## has happened: [{"what", "star", "text"}].
func step(clock: float, engaged := false) -> Array:
	if state == "won":
		return []
	var events: Array = _tend(clock)
	events.append_array(alliance.step(clock))
	match state:
		"asleep":
			if hint_due > 0.0 and clock >= hint_due:
				hint_due = 0.0
				var text := "OLD CHARTS WARN SPACERS OFF %s. THE BEACONS THERE STILL SAY: DO NOT TAKE." % _name(nest_star())
				_tell(clock, history.atlas.home(), text, 1)
			if clock >= wake_due:
				var holders := history.sim.factions.filter(func(f: Faction) -> bool: return f.alive)
				var f: Faction = holders[_rng.randi() % holders.size()]
				events.append_array(wake(clock, "A SALVAGE CREW OF %s HAS CUT SOMETHING OPEN AT %s, PAST THE OLD WARNINGS." % [
					history.sim._mid(f).to_upper(), _name(nest_star())], f.capital))
		"dread":
			for row: Dictionary in rumours:
				if not row.out and clock >= float(row.t):
					row.out = true
					_tell(clock, target, row.text, 2)
					shards_left[row.star] = 5
					events.append({"what": "rumour", "star": row.star, "text": row.text})
			if clock >= strike_at:
				events.append_array(strike(clock))
		"struck":
			# Saves from before there were hives have no time set.
			if next_due <= 0.0:
				next_due = clock + _rng.randf_range(GAP[0], GAP[1])
			elif clock >= next_due:
				events.append_array(mass(clock))
		"strike":
			if not engaged and clock >= strike_at + SIEGE:
				events.append_array(resolve(clock))
	return events


func wake(clock: float, text: String, told_at: int) -> Array:
	if state != "asleep":
		return []
	state = "dread"
	hint_due = 0.0
	woke_at = clock
	strike_at = clock + DREAD
	target = frontier()
	_tell(clock, told_at, text, 2)
	# What goes missing, each time nearer home.
	var atlas := history.atlas
	var from := atlas.at(nest_star())
	var to := atlas.at(target)
	var used := {nest_star(): true}
	rumours = []
	for i in RUMOURS.size():
		var star := atlas.nearest(from.lerp(to, RUMOUR_WAY[i]))
		if star < history.sim.map.stars.size() or used.has(star) or BlackHoles.is_hole(star):
			continue
		used[star] = true
		rumours.append({"t": clock + DREAD * RUMOUR_AT[i], "star": star, "text": RUMOURS[i] % _name(star), "out": false})
	return [{"what": "woke", "star": nest_star(), "text": text}]


## Wreckage to be looked at in this system: a rumour told of it.
func silent_at(system: int) -> bool:
	return state != "asleep" and state != "won" and rumours.any(func(r: Dictionary) -> bool: return r.out and r.star == system)


## The relic is out of the nest, in the pilot's hold.
func take_relic(clock: float) -> Array:
	if relic_taken or state == "won":
		return []
	relic_taken = true
	return wake(clock, "SOMETHING WAS TAKEN FROM THE NEST AT %s." % _name(nest_star()), history.atlas.home())


## Whether this old ruin has a relic in it; the same every time it is asked.
func ruin_holds(system: int, site: String) -> bool:
	return state != "won" and absi(hash("relic %d %d %s" % [history.atlas.star_seed, system, site])) % 100 < roundi(RUIN_RELIC * 100)


## The pilot has dug one out of a ruin.
func found_relic(clock: float) -> Array:
	carried = true
	return wake(clock, "SOMETHING OLD HAS BEEN CARRIED OUT OF A RUIN.", history.atlas.home())


## Where a relic draws them: where it was sold, or wherever the pilot carries it.
## -1 if nothing does.
func drawn_to() -> int:
	var at := relic_at if relic_at >= 0 else (pilot_at if carried else -1)
	return -1 if at < 0 else nearest_held(at)


func nearest_held(star: int) -> int:
	var atlas := history.atlas
	var best := -1
	var least := INF
	for s in history.sim.map.stars:
		if atlas.holder(s.id) < 0 or not atlas.settled(s.id) or ruined(s.id):
			continue
		var d := atlas.distance(star, s.id)
		if d < least:
			least = d
			best = s.id
	return best


## The pilot hands in a recording at a station: the system in the Tharn's path is
## reinforced. Returns the news, or "".
func warn(clock: float) -> String:
	if not recording:
		return ""
	recording = false
	if warned or state != "dread":
		return "THE RECORDING IS FILED. IT IS TOO LATE TO HELP."
	warned = true
	var holder := history.atlas.holder(target)
	if holder < 0:
		return ""
	var f: Faction = history.sim.factions[holder]
	_send(f, REINFORCE)
	var text := "YOUR RECORDING CONVINCES %s. WARSHIPS ARE SENT TO %s." % [history.sim._mid(f).to_upper(), _name(target)]
	_tell(clock, target, text, 2)
	return text


func _send(f: Faction, number: int) -> void:
	history.sim.post_ships(f)
	var coming: Array = f.navy.filter(func(s: Warship) -> bool: return s.post != target)
	# Every fifth a frigate or better, so that it is a fleet and not a crowd.
	var big: Array = coming.filter(func(s: Warship) -> bool: return s.kind > 0)
	var small: Array = coming.filter(func(s: Warship) -> bool: return s.kind == 0)
	var sent: Array = big.slice(0, number / 9)
	sent.append_array(small.slice(0, number - sent.size()))
	for ship: Warship in sent:
		ship.post = target


## They arrive. With the relic in the pilot's hold they follow it.
func strike(clock: float, at := -1) -> Array:
	if state == "won" or (state != "dread" and state != "struck" and at < 0):
		return []
	var aim := at if at >= 0 else target
	if at < 0 and drawn_to() >= 0:
		aim = drawn_to()
	if aim < 0 or history.atlas.holder(aim) < 0 or ruined(aim):
		aim = frontier()
	if aim < 0:
		return []
	state = "strike"
	relic_at = -1
	target = aim
	cells = SWARM
	strike_at = clock
	_stand_to()
	aid = alliance.aid(history.atlas.holder(target))
	var text := "THE THARN ARE AT %s!" % _name(target)
	_tell(clock, target, text, 2)
	return [{"what": "strike", "star": target, "text": text}]


## However thin the posting, a station has a watch to meet them: real ships,
## brought in from the rest of the navy.
func _stand_to() -> void:
	var f: Faction = history.sim.factions[history.atlas.holder(target)]
	var extra := REINFORCE if warned else 0
	var short := WATCH + extra - history.sim.posted(f, target).size()
	for ship: Warship in f.navy:
		if short <= 0:
			return
		if ship.kind == 0 and ship.post != target:
			ship.post = target
			short -= 1


## What they field in a battle: [small, locked frigates, locked capitals].
func force() -> Array:
	return fielded(cells)


static func fielded(count: int) -> Array:
	var out := [count, 0, 0]
	for size: int in [2, 1]:
		while out[size] < AT_ONCE[size] and out[0] >= LOCKED[size] + 12:
			out[size] += 1
			out[0] -= LOCKED[size]
	return out


## The warships of the holder that are in the target: [corvettes, frigates, capitals].
func defenders() -> Array:
	var holder := history.atlas.holder(target)
	var out: Array = [0, 0, 0] if holder < 0 else Warship.count(history.sim.posted(history.sim.factions[holder], target))
	for sent: Array in aid.values():
		for kind in 3:
			out[kind] += sent[kind]
	return out


## Ships lost defending: the allies' come out of what they sent, in turn, and the
## rest out of the holder's own.
func bury(down: Array) -> void:
	var holder := history.atlas.holder(target)
	var own := allies_lose(down, aid)
	if holder >= 0:
		history.losses(holder, own, target)


## Takes what it can of the losses out of the ships the allies sent. Returns the rest.
func allies_lose(down: Array, sent: Dictionary) -> Array:
	var own := [down[0], down[1], down[2]]
	for kind in 3:
		var turn := true
		while own[kind] > 0 and turn:
			turn = false
			for power: int in sent:
				if own[kind] > 0 and sent[power][kind] > 0:
					var one := [0, 0, 0]
					one[kind] = 1
					sent[power][kind] -= 1
					own[kind] -= 1
					history.losses(power, one)
					turn = true
	return own


## Nobody was there to see it: the numbers decide.
func resolve(clock: float) -> Array:
	var def := defenders()
	var d: float = def[0] + 3.0 * def[1] + 9.0 * def[2] + GUARD_GUNS
	var a := float(cells)
	var odds := a * a / maxf(a * a + d * d, 0.001)
	var swarm_wins := _rng.randf() < odds
	var share := 1.0 if swarm_wins else _rng.randf_range(0.3, 0.6)
	var down := [0, 0, 0]
	for kind in 3:
		down[kind] = mini(def[kind], int(def[kind] * share + _rng.randf()))
	bury(down)
	return finish(clock, swarm_wins)


## The strike is over.
func finish(clock: float, swarm_wins: bool) -> Array:
	if state != "strike":
		return []
	state = "struck"
	cells = 0
	next_due = clock + _rng.randf_range(GAP[0], GAP[1])
	var star: GalaxyMap.Star = history.sim.map.stars[target]
	var text := ""
	var fell := -1
	if swarm_wins:
		bury(defenders())
		if target == history.atlas.home():
			# Home holds on, whatever happens: a new pilot has to start somewhere.
			star.pop *= 0.6
			text = "%s IS SILENT. THE SWARM CAME AND WENT, AND LEFT THE STATIONS IN RUINS." % _name(target)
		else:
			fell = history.atlas.holder(target)
			_take(clock, target)
			text = "%s IS LOST. THE THARN ARE BUILDING A HIVE THERE." % _name(target)
	else:
		held_off = true
		text = "%s HOLDS. THE SWARM IS BROKEN, BUT NOBODY HAS SEEN WHAT FLEW IT." % _name(target)
	aid = {}
	_tell(clock, target, text, 2)
	var events: Array = [{"what": "fell" if swarm_wins else "held", "star": target, "text": text}]
	if not swarm_wins and queen_dead:
		events.append_array(_last_one(clock))
	if swarm_wins and hives.has(target):
		events.append_array(alliance.on_loss(clock, fell))
	return events


## --- hives ---------------------------------------------------------------------

## Nothing answers there: a hive holds it, or one ate it.
func ruined(star: int) -> bool:
	return hives.has(star) or dead.has(star)


## 0 young, 1 grown, 2 it has eaten the system.
func age(star: int, clock: float) -> int:
	var old := clock - float(hives[star].t)
	return 2 if old >= CONSUMES else (1 if old >= GROWN else 0)


func _take(clock: float, at: int) -> void:
	var star: GalaxyMap.Star = history.sim.map.stars[at]
	var was := history.atlas.holder(at)
	hives[at] = {"t": clock, "core": CORE, "was": was, "pop": star.pop, "saved": SURVIVORS,
		"guard": GUARD_CELLS[0], "dead": false}
	star.pop = 0.0
	if was >= 0:
		lost[at] = int(history.sim.factions[was].culture)
	# Nobody settles it while they are there.
	star.consumed = true
	_hand(clock, at, -1)
	if was >= 0:
		var f: Faction = history.sim.factions[was]
		if f.capital == at:
			history.sim._new_capital(f)
	if grind_due <= clock:
		grind_due = clock + GRIND_EVERY


## Who really holds a system, as of now. Word of it goes out like any other.
func _hand(clock: float, at: int, owner: int) -> void:
	history.sim.map.stars[at].owner = owner
	if at < history.held.size():
		history.held[at] = owner
		history.atlas.held = history.held
	history.pending.append({"t": clock, "at": at, "date": history.now(clock), "star": at, "owner": owner})


## What hives do as time passes: grow, eat, and be ground down by the neighbours.
func _tend(clock: float) -> Array:
	var events: Array = []
	for at: int in hives:
		var hive: Dictionary = hives[at]
		if not hive.dead and age(at, clock) == 2:
			hive.dead = true
			hive.saved = 0
			var text := "THE HIVE AT %s HAS CONSUMED THE SYSTEM. NOBODY IS LEFT TO SAVE." % _name(at)
			_tell(clock, at, text, 2)
			events.append({"what": "consumed", "star": at, "text": text})
	if clock >= grind_due and not queen_dead:
		nest_guard = mini(nest_guard + 10, NEST_GUARD)
	if hives.is_empty() or clock < grind_due:
		if clock >= grind_due:
			grind_due = clock + GRIND_EVERY
		return events
	grind_due = clock + GRIND_EVERY
	for at: int in hives.keys():
		var hive: Dictionary = hives[at]
		var old := age(at, clock)
		hive.guard = mini(int(hive.guard) + 10, GUARD_CELLS[old])
		var power := helper(at)
		if power < 0 or history.sim.factions[power].navy.size() < GRIND_NAVY:
			continue
		history.losses(power, [GRIND_COST, 0, 0])
		# A joint fleet wears it down faster, each further member adding a tenth again.
		var others := maxi(alliance.members.size() - 1, 0) if alliance.stage == Alliance.JOINT else 0
		hive.core = float(hive.core) - GRIND[old] * (1.0 + 0.1 * others)
		if hive.core <= 0.0:
			events.append_array(destroy(clock, at, false))
	return events


## The power next door, whose ships go against this hive. -1 if there is none.
func helper(at: int) -> int:
	var best := -1
	var most := 0
	for other: int in history.sim.map.stars[at].links:
		var power := history.atlas.holder(other)
		if power >= 0 and history.sim.factions[power].navy.size() > most:
			most = history.sim.factions[power].navy.size()
			best = power
	return best


## The ships that go in with the pilot: [corvettes, frigates, capitals].
func help_at(at: int) -> Array:
	var power := helper(at)
	if power < 0:
		return [0, 0, 0]
	var have := Warship.count(history.sim.factions[power].navy)
	var out := [mini(have[0], HIVE_HELP[0]), mini(have[1], HIVE_HELP[1]), 0]
	for sent: Array in alliance.aid(power).values():
		for kind in 3:
			out[kind] += sent[kind]
	return out


## Only a joined fleet goes all the way out to the nest: the power that leads it, or -1.
func nest_helper() -> int:
	return alliance.members[0] if alliance.stage == Alliance.JOINT else -1


func nest_help() -> Array:
	var power := nest_helper()
	if power < 0:
		return [0, 0, 0]
	var have := Warship.count(history.sim.factions[power].navy)
	var out := [mini(have[0], HIVE_HELP[0]), mini(have[1], HIVE_HELP[1]), 0]
	for sent: Array in alliance.aid(power).values():
		for kind in 3:
			out[kind] += sent[kind]
	return out


## The heart of a hive is burned out, by the pilot or by attrition.
func destroy(clock: float, at: int, by_pilot: bool) -> Array:
	if not hives.has(at):
		return []
	var hive: Dictionary = hives[at]
	var was: int = hive.was
	hives.erase(at)
	var who := "A PILOT BURNS OUT" if by_pilot else "AFTER A LONG FIGHT THE FLEETS BREAK"
	var text := "%s THE HIVE AT %s." % [who, _name(at)]
	if hive.dead:
		dead[at] = true
		text += " NOTHING LIVES THERE."
	else:
		var star: GalaxyMap.Star = history.sim.map.stars[at]
		star.consumed = false
		star.pop = maxf(0.5, float(hive.pop) * 0.5)
		if was < 0 or not history.sim.factions[was].alive:
			was = helper(at)
		if was >= 0:
			_hand(clock, at, was)
			text += " %s RETURN." % history.sim._mid(history.sim.factions[was]).to_upper()
	_tell(clock, at, text, 2)
	var events: Array = [{"what": "burned", "star": at, "text": text, "pilot": by_pilot}]
	events.append_array(_last_one(clock))
	return events


## The queen is dead at her nest.
func kill_queen(clock: float) -> Array:
	if queen_dead or state == "asleep" or state == "won":
		return []
	queen_dead = true
	nest_guard = 0
	var text := "THE QUEEN AT %s IS DEAD." % _name(nest_star())
	if not hives.is_empty():
		text += " HER HIVES STILL STAND: %d." % hives.size()
	_tell(clock, history.atlas.home(), text, 2)
	var events: Array = [{"what": "queen", "star": nest_star(), "text": text}]
	events.append_array(_last_one(clock))
	return events


## No hive and no queen: nothing of them is left to come back.
func _last_one(clock: float) -> Array:
	if not hives.is_empty() or state == "strike":
		return []
	if not queen_dead:
		var warning := "NO HIVE STANDS, BUT THE NEST AT %s STILL DOES. THEY WILL BE BACK." % _name(nest_star())
		_tell(clock, history.atlas.home(), warning, 2)
		return [{"what": "alliance", "star": -1, "text": warning}]
	state = "won"
	rumours = []
	shards_left = {}
	target = -1
	cells = 0
	var text := "IT IS OVER. THE LAST OF THE THARN ARE GONE."
	_tell(clock, history.atlas.home(), text, 3)
	alliance.begin()
	return [{"what": "won", "star": -1, "text": text}]


## A party of survivors taken aboard. True if there was one.
func rescue(at: int) -> bool:
	if not hives.has(at) or int(hives[at].saved) <= 0:
		return false
	hives[at].saved = int(hives[at].saved) - 1
	return true


## Where the swarm goes next: out of a hive through one of its gates, or with no hive
## left, out of the nest again.
func next_target() -> int:
	var home := history.atlas.home()
	var near: Array = []
	for at: int in hives:
		for other: int in history.sim.map.stars[at].links:
			if other != home and history.atlas.holder(other) >= 0 and not ruined(other) and not near.has(other):
				near.append(other)
	if not near.is_empty():
		return near[_rng.randi() % near.size()]
	return frontier()


## They gather for another system, and this time they are seen doing it.
func mass(clock: float) -> Array:
	if not fallen and not history.sim.map.stars.any(func(s: GalaxyMap.Star) -> bool:
			return s.id != history.atlas.home() and history.atlas.settled(s.id) and history.atlas.holder(s.id) >= 0):
		fallen = true
		_tell(clock, history.atlas.home(), "THE LAST LIGHTS HAVE GONE OUT. ONLY HOME IS LEFT.", 3)
	var aim := drawn_to() if drawn_to() >= 0 else next_target()
	if aim < 0:
		next_due = clock + GAP[0]
		return []
	state = "dread"
	target = aim
	strike_at = clock + NOTICE
	rumours = []
	recording = false
	warned = false
	var f: Faction = history.sim.factions[history.atlas.holder(aim)]
	_send(f, REINFORCE_LATER)
	var text := "THE SWARM IS MASSING FOR %s. %s SEND WHAT SHIPS THEY CAN." % [_name(aim), history.sim._mid(f).to_upper()]
	_tell(clock, aim, text, 2)
	return [{"what": "massing", "star": aim, "text": text}]


func _name(star: int) -> String:
	return history.atlas.star(star).title().to_upper()


## News, which goes out from a settled system like any other.
func _tell(clock: float, at: int, text: String, weight: int) -> void:
	history.pending.append({"t": clock, "at": at, "date": history.now(clock), "text": text, "weight": weight,
		"shared": alliance.stage != Alliance.NONE})


const KEPT := ["state", "nest", "wake_due", "hint_due", "strike_at", "woke_at", "target", "cells",
	"rumours", "recording", "warned", "shards_left", "relic_taken", "relic_at", "held_off",
	"next_due", "hives", "dead", "lost", "grind_due", "aid",
	"queen_dead", "nest_guard", "fallen"]


func pack() -> Dictionary:
	var out := {}
	for key: String in KEPT:
		var value: Variant = get(key)
		out[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	out["alliance"] = alliance.pack()
	return out


## `moved` is how far the game's clock has gone from where it was when this was packed.
func unpack(data: Dictionary, moved: float) -> void:
	for key: String in KEPT:
		if data.has(key):
			var value: Variant = data[key]
			set(key, value.duplicate(true) if value is Array or value is Dictionary else value)
	for key: String in ["wake_due", "hint_due", "strike_at", "woke_at", "next_due", "grind_due"]:
		if float(get(key)) > 0.0:
			set(key, float(get(key)) + moved)
	for row: Dictionary in rumours:
		row.t = float(row.t) + moved
	for hive: Dictionary in hives.values():
		hive.t = float(hive.t) + moved
	history.atlas.lost = lost
	alliance.unpack(data.get("alliance", {}), moved)
	# The map does not save this of itself.
	for at: int in hives.keys() + dead.keys():
		history.sim.map.stars[at].consumed = true
