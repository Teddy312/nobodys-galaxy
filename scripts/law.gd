## Who owns what, what each faction thinks of you, and what you owe for breaking
## Kestrel's law. No scene code here, so it can be tested alone.
class_name Law
extends RefCounted

const SHORT := ["MANDATE", "COMBINE", "CLANS", "CHOIR", "ACCORD"]
const OWNERS := {"kestrel": Faction.Culture.COMBINE, "picket": Faction.Culture.CLANS}
const LAWGIVER := Faction.Culture.COMBINE  ## whose law holds around Kestrel

const WARNING := 12.0           ## damage a ship takes before it counts as an attack
const ASSAULT_FINE := 150
const KILL_FINE := 600
const PATROL_ASSAULT_FINE := 100
const PATROL_KILL_FINE := 500
const DISTRUST := -30.0         ## below this a place treats you coldly

var standing: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var fine := 0                   ## the bounty on your head at Kestrel


func wanted() -> bool:
	return fine > 0


func distrusted(port: String) -> bool:
	return standing[OWNERS[port]] <= DISTRUST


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
	like(OWNERS[port], 4.0)


func pirate_down() -> void:
	like(LAWGIVER, 1.0)


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("law", "standing", standing)
	cfg.set_value("law", "fine", fine)


func load_from(cfg: ConfigFile) -> void:
	standing = cfg.get_value("law", "standing", standing)
	fine = cfg.get_value("law", "fine", 0)
