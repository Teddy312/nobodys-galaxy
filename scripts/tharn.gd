## The Tharn: a swarm that sleeps at a nest far out in the Milky Way. Somebody takes
## something from it, a faction's salvage crew or the pilot, and they wake. First there
## is dread: ships and listening posts vanishing, closer each time, with wreckage the
## pilot can go and look at. Then, without warning, they fall on a settled system. A
## recording brought back from a wreck gets that system reinforced first. The Tharn
## themselves are never seen. No scene code here.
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

const RUMOURS := [
	"A SURVEY SHIP HAS VANISHED OUT BY %s.",
	"THE LISTENING POST AT %s HAS GONE SILENT.",
	"SALVAGERS FIND A HULL CUT INTO PERFECT TRIANGLES NEAR %s.",
	"THREE FREIGHTERS ARE OVERDUE FROM BEYOND %s.",
	"SPACERS SWEAR THEY SAW LIGHTS MOVING AS ONE OFF %s.",
]

var history: History
var state := "asleep"         ## "asleep", "dread", "strike" or "struck"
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
var _rng := RandomNumberGenerator.new()


func _init(its_history: History) -> void:
	history = its_history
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
		if atlas.holder(s.id) < 0 or not atlas.settled(s.id):
			continue
		var d := atlas.distance(nest_star(), s.id)
		if d < least:
			least = d
			best = s.id
	return best


## Time passes. `engaged` is set while the pilot is in the fight itself. Returns what
## has happened: [{"what", "star", "text"}].
func step(clock: float, engaged := false) -> Array:
	var events: Array = []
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
	return state != "asleep" and rumours.any(func(r: Dictionary) -> bool: return r.out and r.star == system)


## The relic is out of the nest, in the pilot's hold.
func take_relic(clock: float) -> Array:
	if relic_taken:
		return []
	relic_taken = true
	return wake(clock, "SOMETHING WAS TAKEN FROM THE NEST AT %s." % _name(nest_star()), history.atlas.home())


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
	history.sim.post_ships(f)
	var coming: Array = f.navy.filter(func(s: Warship) -> bool: return s.post != target)
	# Every fifth a frigate or better, so that it is a fleet and not a crowd.
	var big: Array = coming.filter(func(s: Warship) -> bool: return s.kind > 0)
	var small: Array = coming.filter(func(s: Warship) -> bool: return s.kind == 0)
	var sent: Array = big.slice(0, REINFORCE / 9)
	sent.append_array(small.slice(0, REINFORCE - sent.size()))
	for ship: Warship in sent:
		ship.post = target
	var text := "YOUR RECORDING CONVINCES %s. WARSHIPS ARE SENT TO %s." % [history.sim._mid(f).to_upper(), _name(target)]
	_tell(clock, target, text, 2)
	return text


## They arrive. With the relic in the pilot's hold they follow it.
func strike(clock: float, at := -1) -> Array:
	if state != "dread" and state != "struck" and at < 0:
		return []
	var aim := at if at >= 0 else target
	if at < 0 and relic_at >= 0:
		aim = relic_at
	if aim < 0 or history.atlas.holder(aim) < 0:
		aim = frontier()
	if aim < 0:
		return []
	state = "strike"
	target = aim
	cells = SWARM
	strike_at = clock
	_stand_to()
	var text := "THE THARN ARE AT %s!" % _name(target)
	_tell(clock, target, text, 2)
	return [{"what": "strike", "star": target, "text": text}]


## However thin the posting, a station has a watch to meet them: real ships,
## brought in from the rest of the navy.
func _stand_to() -> void:
	var f: Faction = history.sim.factions[history.atlas.holder(target)]
	var short := WATCH + (REINFORCE if warned else 0) - history.sim.posted(f, target).size()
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
	return [0, 0, 0] if holder < 0 else Warship.count(history.sim.posted(history.sim.factions[holder], target))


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
	var holder := history.atlas.holder(target)
	if holder >= 0:
		history.losses(holder, down, target)
	return finish(clock, swarm_wins)


## The strike is over.
func finish(clock: float, swarm_wins: bool) -> Array:
	if state != "strike":
		return []
	state = "struck"
	cells = 0
	var star: GalaxyMap.Star = history.sim.map.stars[target]
	var text := ""
	if swarm_wins:
		var holder := history.atlas.holder(target)
		if holder >= 0:
			history.losses(holder, defenders(), target)
		star.pop *= 0.6
		text = "%s IS SILENT. THE SWARM CAME AND WENT, AND LEFT THE STATIONS IN RUINS." % _name(target)
	else:
		held_off = true
		text = "%s HOLDS. THE SWARM IS BROKEN, BUT NOBODY HAS SEEN WHAT FLEW IT." % _name(target)
	_tell(clock, target, text, 2)
	return [{"what": "fell" if swarm_wins else "held", "star": target, "text": text}]


func _name(star: int) -> String:
	return history.atlas.star(star).title().to_upper()


## News, which goes out from a settled system like any other.
func _tell(clock: float, at: int, text: String, weight: int) -> void:
	history.pending.append({"t": clock, "at": at, "date": history.now(clock), "text": text, "weight": weight})


const KEPT := ["state", "nest", "wake_due", "hint_due", "strike_at", "woke_at", "target", "cells",
	"rumours", "recording", "warned", "shards_left", "relic_taken", "relic_at", "held_off"]


func pack() -> Dictionary:
	var out := {}
	for key: String in KEPT:
		var value: Variant = get(key)
		out[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	return out


## `moved` is how far the game's clock has gone from where it was when this was packed.
func unpack(data: Dictionary, moved: float) -> void:
	for key: String in KEPT:
		if data.has(key):
			var value: Variant = data[key]
			set(key, value.duplicate(true) if value is Array or value is Dictionary else value)
	for key: String in ["wake_due", "hint_due", "strike_at", "woke_at"]:
		if float(get(key)) > 0.0:
			set(key, float(get(key)) + moved)
	for row: Dictionary in rumours:
		row.t = float(row.t) + moved
