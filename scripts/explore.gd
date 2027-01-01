## Charting the systems nobody has settled: what a world is called on the charts, which
## ones are worth a closer look, and what the data sells for. No scene code here.
class_name Explore
extends RefCounted

const SCAN_TIME := 3.0          ## seconds to scan a system
const LOOK_TIME := 6.0          ## seconds of holding your nose on a world up close
const PER_WORLD := 25           ## what knowing of one world is worth
const BEST := 3                 ## worlds in a system worth going to, at most
const WORTH_IT := 90            ## and what a close scan of one must fetch to be among them
const FIRST := 1.5              ## data nobody has sold before fetches this much more
const FAR := 100.0              ## light years from home that add the price over again
const FAR_MOST := 3.0           ## but no more than this many times

## In the order of Worlds' looks.
const NAMES := ["BARREN WORLD", "DESERT WORLD", "OCEAN WORLD", "EARTH-LIKE WORLD", "ICE WORLD", "LAVA WORLD",
	"TOXIC WORLD", "GAS GIANT", "ICE GIANT", "RINGED GIANT", "ICE MOON", "VOLCANIC WORLD", "CRATERED WORLD",
	"SHATTERED WORLD", "NIGHTGLOW WORLD", "EYE WORLD", "ROCK"]
## What a close scan of each is worth.
const WORTH := [40, 60, 280, 360, 60, 120, 90, 50, 100, 160, 40, 120, 30, 160, 220, 220, 20]


static func look_name(world: Dictionary) -> String:
	var look: int = world.get("look", Worlds.CRATERED)
	return NAMES[look] if look >= 0 and look < NAMES.size() else "WORLD"


static func worth(world: Dictionary) -> int:
	var look: int = world.get("look", Worlds.CRATERED)
	return WORTH[look] if look >= 0 and look < WORTH.size() else 40


## The planets and moons among the places of a system.
static func worlds(places: Dictionary) -> Array:
	return places.keys().filter(func(n: String) -> bool: return places[n].radius > 0.0 and places[n].kind != "star")


static func worlds_of(atlas: Atlas, id: int) -> int:
	return atlas.layout(id).filter(func(p: Dictionary) -> bool: return p.radius > 0.0 and p.kind != "star").size()


## The ones to go and look at: the dearest few, or failing any, the dearest.
static func best(places: Dictionary) -> Array:
	var all := worlds(places)
	all.sort_custom(func(a: String, b: String) -> bool:
		return worth(places[a]) > worth(places[b]) or (worth(places[a]) == worth(places[b]) and a < b))
	var out := all.filter(func(n: String) -> bool: return worth(places[n]) >= WORTH_IT).slice(0, BEST)
	return all.slice(0, 1) if out.is_empty() else out


## What data fetches: `base` for the sort of thing, more from further out.
static func pay(base: int, light_years: float, first: bool) -> int:
	return roundi(base * minf(1.0 + light_years / FAR, FAR_MOST) * (FIRST if first else 1.0))
