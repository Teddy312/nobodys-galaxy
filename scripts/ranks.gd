## Titles in the four careers, and the gear they open. A rank gives no skill of its
## own: it opens better jobs and lets you buy what others cannot. No scene code here.
class_name Ranks
extends RefCounted

const TRACKS := ["FIGHT", "TRADE", "MINE", "EXPLORE"]
const NAMES := {"FIGHT": "FIGHTING", "TRADE": "TRADING", "MINE": "MINING", "EXPLORE": "EXPLORING"}
const TITLES := {
	"FIGHT": ["RECRUIT", "GUNNER", "ACE", "WARDEN", "LEGEND"],
	"TRADE": ["PEDLAR", "TRADER", "MERCHANT", "BROKER", "MAGNATE"],
	"MINE": ["PICKER", "MINER", "PROSPECTOR", "VEINMASTER", "DEEPLORD"],
	"EXPLORE": ["DRIFTER", "SCOUT", "SURVEYOR", "PATHFINDER", "PIONEER"],
}
## What it takes to reach each title: fighters shot down (a frigate counts five and a
## capital twenty), credits made on trade, the worth of what you mined by hand, and
## credits paid for what you discovered.
const NEEDS := {
	"FIGHT": [0, 10, 40, 120, 350],
	"TRADE": [0, 2000, 12000, 60000, 250000],
	"MINE": [0, 600, 4000, 20000, 80000],
	"EXPLORE": [0, 1500, 8000, 35000, 120000],
}
const KILL := [1, 5, 20]           ## points for a fighter, a frigate, a capital ship
## The kind of job each career's rank opens.
const JOBS := {"HUNT": "FIGHT", "HAUL": "TRADE", "MINE": "MINE", "CHART": "EXPLORE"}
const GEAR_RANK := 2               ## the title that may buy a career's own gear
const GEAR := {
	"FIGHT": {"name": "WARDEN CANNON", "price": 8000, "says": "GUNS HIT A QUARTER HARDER"},
	"TRADE": {"name": "HIDDEN HOLD", "price": 8000, "says": "8 MORE ROOM, STIMS NEVER FOUND"},
	"MINE": {"name": "DEEP CORE LASER", "price": 6000, "says": "REACHES FURTHER, RUNS COOLER"},
	"EXPLORE": {"name": "LONG SCANNER", "price": 6000, "says": "SCANS WORLDS FAR OFF AND FASTER"},
}
const CANNON := 1.25
const HOLD_EXTRA := 8
const LASER_REACH := 600.0
const LASER_COOL := 0.38
const SCANNER_REACH := 3.0         ## times as far off a world
const SCANNER_SPEED := 2.0


static func level(track: String, points: int) -> int:
	var at := 0
	for i in NEEDS[track].size():
		if points >= NEEDS[track][i]:
			at = i
	return at


static func title(track: String, points: int) -> String:
	return TITLES[track][level(track, points)]
