## Who owns what, what each faction thinks of you, and what you owe for breaking
## Kestrel's law. No scene code here, so it can be tested alone.
class_name Law
extends RefCounted

const SHORT := ["MANDATE", "COMBINE", "CLANS", "CHOIR", "ACCORD"]
## A culture's name, and the one that belongs to no human.
static func short(culture: int) -> String:
	return "THARN" if culture >= SHORT.size() else SHORT[culture]


## Who runs the station and the outpost of the system you are in, and whose law holds.
static var OWNERS := {"kestrel": Faction.Culture.COMBINE, "picket": Faction.Culture.CLANS}
static var LAWGIVER: int = Faction.Culture.COMBINE

const WARNING := 12.0           ## damage a ship takes before it counts as an attack
const ASSAULT_FINE := 150
const KILL_FINE := 600
const PATROL_ASSAULT_FINE := 100
const PATROL_KILL_FINE := 500
const DISTRUST := -30.0         ## below this a place treats you coldly

var standing: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var fines := {}                 ## lawgiver -> the bounty on your head with them
var fine: int:                  ## the bounty that counts where you are
	get:
		return fines.get(LAWGIVER, 0)
	set(value):
		fines[LAWGIVER] = value


func wanted() -> bool:
	return fine > 0


func distrusted(port: String) -> bool:
	return standing[OWNERS.get(port, LAWGIVER)] <= DISTRUST


func like(faction: int, amount: float) -> void:
	standing[faction] = clampf(standing[faction] + amount, -100.0, 100.0)


## A faction's ship was attacked, and Kestrel saw it.
func assault(faction: int) -> void:
	fine += ASSAULT_FINE
	like(faction, -10.0)
	if faction != LAWGIVER:
		like(LAWGIVER, -5.0)


func destroyed(faction: int) -> void:
	fine += KILL_FINE
	like(faction, -25.0)
	if faction != LAWGIVER:
		like(LAWGIVER, -10.0)


func patrol_assault() -> void:
	fine += PATROL_ASSAULT_FINE
	like(LAWGIVER, -5.0)


func patrol_destroyed() -> void:
	fine += PATROL_KILL_FINE
	like(LAWGIVER, -15.0)


func delivered(port: String) -> void:
	like(OWNERS.get(port, LAWGIVER), 4.0)


func pirate_down() -> void:
	like(LAWGIVER, 1.0)


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("law", "standing", standing)
	cfg.set_value("law", "fines", fines)


func load_from(cfg: ConfigFile) -> void:
	standing = cfg.get_value("law", "standing", standing)
	fines = cfg.get_value("law", "fines", {})
	# Older saves had one bounty, the Combine's.
	if cfg.has_section_key("law", "fine"):
		fines[Faction.Culture.COMBINE] = cfg.get_value("law", "fine")
