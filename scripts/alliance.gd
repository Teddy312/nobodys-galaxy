## The factions against the Tharn. It starts loosely, with shared news and convoys that
## take survivors off; as systems are lost it becomes a joint fleet, its members at
## peace with each other and sending ships to one another's fights. Old grudges can
## take a member out again, and a pilot who carries an appeal can bring one in. No
## scene code here.
class_name Alliance
extends RefCounted

enum { NONE, LOOSE, JOINT }

const JOINT_AT := 4            ## systems lost before fleets are joined
const ASK_EVERY := 900.0       ## seconds of play between appeals to those outside
const JOIN_CHANCE := 0.08      ## of one of them coming in, at each appeal,
const JOIN_PER_LOSS := 0.02    ## and this much more for each system lost
const GRUDGE_HOLDS := 0.4      ## one with an old grudge is this much as likely
const RESCUE_EVERY := 1200.0   ## a member's convoy takes a party of survivors off
const FEUD_EVERY := 1800.0     ## old grudges get their chance this often,
const FEUD_CHANCE := 0.18      ## with this much chance for each pair of members who have one
const WALK_OUT := 3600.0       ## one who leaves stays away at least this long
const BROKERED := 7200.0       ## one talked round by the pilot does not leave this long
const QUIET := 7200.0          ## with no hive for this long, they go their own ways
const SENT := [4, 0]          ## corvettes and frigates each other member sends to a fight
const APPEAL_PAY := 2500

var history: History
var stage := NONE
var members: Array = []        ## power numbers
var lost := 0                  ## systems the Tharn have taken, ever
var grudges: Array = []        ## [a, b] pairs that had fought when it began
var away := {}                 ## power -> not before this will it come back
var held := {}                 ## power -> the pilot's word keeps it in until this
var ask_due := 0.0
var rescue_due := 0.0
var feud_due := 0.0
var quiet_since := 0.0
var _rng := RandomNumberGenerator.new()


func _init(its_history: History) -> void:
	history = its_history
	_rng.randomize()


func begin() -> void:
	stage = NONE
	members = []
	lost = 0
	grudges = []
	away = {}
	held = {}
	ask_due = 0.0
	rescue_due = 0.0
	feud_due = 0.0
	quiet_since = 0.0
	_apply()


func grudge(a: int, b: int) -> bool:
	return grudges.has([mini(a, b), maxi(a, b)])


func _grudged(power: int) -> bool:
	return members.any(func(m: int) -> bool: return grudge(power, m))


## The founding powers still standing that are not in it.
func holdouts() -> Array:
	var out: Array = []
	for f: Faction in history.sim.factions.slice(0, 5):
		if f.alive and not members.has(f.id):
			out.append(f.id)
	return out


## A system has fallen, and `victim` held it.
func on_loss(clock: float, victim: int) -> Array:
	lost += 1
	quiet_since = 0.0
	var events: Array = []
	if stage == NONE:
		stage = LOOSE
		_remember_grudges()
		ask_due = clock + ASK_EVERY
		rescue_due = clock + RESCUE_EVERY
		feud_due = clock + FEUD_EVERY
		events.append_array(_say(clock, "NEWS OF THE THARN NOW TRAVELS FAST. RELIEF CONVOYS ARE OFFERED TO ANYONE IN THEIR PATH."))
	if victim >= 0 and victim < 5:
		events.append_array(join(clock, victim))
	# Whoever finds a hive next door needs no asking.
	for power: int in holdouts():
		if not away.has(power) and _next_to_a_hive(power) and (not _grudged(power) or _rng.randf() < GRUDGE_HOLDS):
			events.append_array(join(clock, power))
	events.append_array(_grow(clock))
	return events


func _remember_grudges() -> void:
	grudges = []
	for f: Faction in history.sim.factions.slice(0, 5):
		for other in range(f.id + 1, 5):
			if f.wars.has(other) or int(f.truce.get(other, 0)) > history.sim.month:
				grudges.append([f.id, other])


func _next_to_a_hive(power: int) -> bool:
	for at: int in history.tharn.hives:
		for other: int in history.sim.map.stars[at].links:
			if history.atlas.holder(other) == power:
				return true
	return false


func join(clock: float, power: int) -> Array:
	if stage == NONE or members.has(power) or power < 0 or power >= 5 or not history.sim.factions[power].alive:
		return []
	members.append(power)
	away.erase(power)
	var events := _say(clock, "%s JOIN THE STAND AGAINST THE THARN." % _name(power)) if members.size() > 1 else []
	_apply()
	return events


## The pilot's appeal has been heard.
func broker(clock: float, power: int) -> Array:
	var events := join(clock, power)
	if members.has(power):
		held[power] = clock + BROKERED
	events.append_array(_grow(clock))
	return events


func _grow(clock: float) -> Array:
	if stage != LOOSE or lost < JOINT_AT or members.size() < 2:
		return []
	stage = JOINT
	_apply()
	return _say(clock, "THE ALLIANCE IS SWORN: ITS MEMBERS END THEIR WARS AND WILL FIGHT THE THARN AS ONE.")


## What follows from who is in it: no wars between members of a joint fleet.
func _apply() -> void:
	history.sim.allied = members.duplicate() if stage == JOINT else []
	for a: int in history.sim.allied:
		var f: Faction = history.sim.factions[a]
		for other: int in f.wars.keys():
			if history.sim.allied.has(other):
				history.sim._end_war(f.wars[other], true)


func step(clock: float) -> Array:
	var events: Array = []
	if stage == NONE:
		# A save from before there was an alliance, with hives already standing.
		var hives := history.tharn.hives
		return [] if hives.is_empty() else on_loss(clock, hives.values()[0].was)
	# A power that has fallen is in nothing.
	var standing := members.filter(func(m: int) -> bool: return history.sim.factions[m].alive)
	if standing.size() != members.size():
		members = standing
		_apply()
	if history.tharn.hives.is_empty():
		if quiet_since <= 0.0:
			quiet_since = clock
		elif clock - quiet_since >= QUIET:
			events = _say(clock, "NO HIVE HAS BEEN HEARD OF IN A LONG WHILE. THE ALLIANCE IS STOOD DOWN.")
			begin()
			return events
	else:
		quiet_since = 0.0
	if clock >= rescue_due:
		rescue_due = clock + RESCUE_EVERY
		events.append_array(_rescue(clock))
	if clock >= ask_due:
		ask_due = clock + ASK_EVERY
		for power: int in holdouts():
			if away.has(power) and clock < float(away[power]):
				continue
			var chance := (JOIN_CHANCE + JOIN_PER_LOSS * lost) * (GRUDGE_HOLDS if _grudged(power) else 1.0)
			if _rng.randf() < chance:
				events.append_array(join(clock, power))
				break
		events.append_array(_grow(clock))
	if clock >= feud_due:
		feud_due = clock + FEUD_EVERY
		events.append_array(_feud(clock))
	return events


func _rescue(clock: float) -> Array:
	var waiting: Array = history.tharn.hives.keys().filter(func(at: int) -> bool: return int(history.tharn.hives[at].saved) > 0)
	if waiting.is_empty() or members.is_empty():
		return []
	var at: int = waiting[_rng.randi() % waiting.size()]
	history.tharn.rescue(at)
	var power: int = members[_rng.randi() % members.size()]
	return _say(clock, "A CONVOY OF %s TAKES SURVIVORS OFF %s." % [_name(power), history.tharn._name(at)])


## One walks out over something old.
func _feud(clock: float) -> Array:
	for pair: Array in grudges:
		if not members.has(pair[0]) or not members.has(pair[1]) or _rng.randf() >= FEUD_CHANCE:
			continue
		var leaver: int = pair[_rng.randi() % 2]
		if clock < float(held.get(leaver, 0.0)):
			continue
		var other: int = pair[0] if leaver == pair[1] else pair[1]
		return leave(clock, leaver, other)
	return []


func leave(clock: float, power: int, over: int) -> Array:
	if not members.has(power):
		return []
	members.erase(power)
	away[power] = clock + WALK_OUT
	var events := _say(clock, "%s WALK OUT OF THE ALLIANCE. THEY HAVE NOT FORGIVEN %s." % [_name(power), _name(over)])
	if stage == JOINT and members.size() < 2:
		stage = LOOSE
	_apply()
	return events


## What the other members send to a fight of `holder`'s, if fleets are joined:
## power -> [corvettes, frigates, capitals].
func aid(holder: int) -> Dictionary:
	var out := {}
	if stage != JOINT:
		return out
	for power: int in members:
		if power == holder:
			continue
		var have := Warship.count(history.sim.factions[power].navy)
		out[power] = [mini(have[0], SENT[0]), mini(have[1], SENT[1]), 0]
	return out


func _name(power: int) -> String:
	return history.sim._mid(history.sim.factions[power]).to_upper()


func _say(clock: float, text: String) -> Array:
	history.tharn._tell(clock, history.atlas.home(), text, 2)
	return [{"what": "alliance", "star": -1, "text": text}]


const KEPT := ["stage", "members", "lost", "grudges", "away", "held", "ask_due", "rescue_due", "feud_due", "quiet_since"]


func pack() -> Dictionary:
	var out := {}
	for key: String in KEPT:
		var value: Variant = get(key)
		out[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	return out


func unpack(data: Dictionary, moved: float) -> void:
	for key: String in KEPT:
		if data.has(key):
			var value: Variant = data[key]
			set(key, value.duplicate(true) if value is Array or value is Dictionary else value)
	for key: String in ["ask_due", "rescue_due", "feud_due", "quiet_since"]:
		if float(get(key)) > 0.0:
			set(key, float(get(key)) + moved)
	for table: Dictionary in [away, held]:
		for power: int in table:
			table[power] = float(table[power]) + moved
	_apply()
